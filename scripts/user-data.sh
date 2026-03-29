#!/bin/bash
# EC2 User Data — runs once on first boot
# Installs Docker, pulls kobbl images from ECR, starts app with Docker Compose

set -euo pipefail
exec > /var/log/user-data.log 2>&1

echo "=== Kobbl EC2 Bootstrap starting at $(date) ==="

# ── System updates ────────────────────────────────────────────────────────────
dnf update -y
dnf install -y docker git curl jq aws-cli

# ── Docker ────────────────────────────────────────────────────────────────────
systemctl enable docker
systemctl start docker
usermod -aG docker ec2-user

# Docker Compose v2 (plugin)
mkdir -p /usr/local/lib/docker/cli-plugins
curl -SL "https://github.com/docker/compose/releases/latest/download/docker-compose-linux-aarch64" \
  -o /usr/local/lib/docker/cli-plugins/docker-compose
chmod +x /usr/local/lib/docker/cli-plugins/docker-compose
docker compose version

# ── App directory ─────────────────────────────────────────────────────────────
APP_DIR="/opt/kobbl"
mkdir -p "$APP_DIR"
chown ec2-user:ec2-user "$APP_DIR"

# ── ECR login ─────────────────────────────────────────────────────────────────
AWS_ACCOUNT_ID="${aws_account_id}"
AWS_REGION="${aws_region}"
ECR_REGISTRY="$${AWS_ACCOUNT_ID}.dkr.ecr.$${AWS_REGION}.amazonaws.com"

aws ecr get-login-password --region "$AWS_REGION" \
  | docker login --username AWS --password-stdin "$ECR_REGISTRY"

# ── Fetch app secrets from Secrets Manager ────────────────────────────────────
# Secrets are stored as JSON under the key "${project_name}/app"
# You must create this secret manually in AWS Secrets Manager before first deploy:
#   aws secretsmanager create-secret \
#     --name "${project_name}/app" \
#     --secret-string '{"OPENAI_API_KEY":"...","JWT_SECRET_KEY":"...",...}'

SECRET_JSON=$(aws secretsmanager get-secret-value \
  --secret-id "${project_name}/app" \
  --region "$AWS_REGION" \
  --query SecretString \
  --output text 2>/dev/null || echo "{}")

# ── Write docker-compose.yml ──────────────────────────────────────────────────
cat > "$APP_DIR/docker-compose.yml" <<'COMPOSE'
version: "3.9"

services:
  # Redis — runs locally in Docker (no ElastiCache needed for testing)
  redis:
    image: redis:7-alpine
    restart: unless-stopped
    volumes:
      - redis_data:/data
    command: redis-server --appendonly yes
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 10s
      timeout: 5s
      retries: 3

  backend:
    image: ${ECR_REGISTRY}/${ecr_backend_repo}:latest
    restart: unless-stopped
    env_file: .env
    environment:
      - DATABASE_URL=postgresql://${db_username}:$${DB_PASSWORD}@${db_host}:5432/${db_name}
      - REDIS_URL=redis://redis:6379/0
      - CELERY_BROKER_URL=redis://redis:6379/0
      - CELERY_RESULT_BACKEND=redis://redis:6379/0
    depends_on:
      redis:
        condition: service_healthy
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8000/health"]
      interval: 30s
      timeout: 10s
      retries: 3
    ports:
      - "8000:8000"

  celery-worker:
    image: ${ECR_REGISTRY}/${ecr_backend_repo}:latest
    restart: unless-stopped
    env_file: .env
    environment:
      - DATABASE_URL=postgresql://${db_username}:$${DB_PASSWORD}@${db_host}:5432/${db_name}
      - REDIS_URL=redis://redis:6379/0
      - CELERY_BROKER_URL=redis://redis:6379/0
      - CELERY_RESULT_BACKEND=redis://redis:6379/0
    command: celery -A backend.celery_app worker --loglevel=info --concurrency=2
    depends_on:
      redis:
        condition: service_healthy

  celery-beat:
    image: ${ECR_REGISTRY}/${ecr_backend_repo}:latest
    restart: unless-stopped
    env_file: .env
    environment:
      - DATABASE_URL=postgresql://${db_username}:$${DB_PASSWORD}@${db_host}:5432/${db_name}
      - REDIS_URL=redis://redis:6379/0
      - CELERY_BROKER_URL=redis://redis:6379/0
      - CELERY_RESULT_BACKEND=redis://redis:6379/0
    command: celery -A backend.celery_app beat --loglevel=info
    depends_on:
      redis:
        condition: service_healthy

  frontend:
    image: ${ECR_REGISTRY}/${ecr_frontend_repo}:latest
    restart: unless-stopped
    ports:
      - "80:80"
    depends_on:
      - backend

volumes:
  redis_data:
COMPOSE

# ── Write .env from Secrets Manager ──────────────────────────────────────────
# Extract each key from the JSON secret and write to .env
if [ "$SECRET_JSON" != "{}" ]; then
  echo "$SECRET_JSON" | jq -r 'to_entries[] | "\(.key)=\(.value)"' > "$APP_DIR/.env"
  echo "DB_PASSWORD=$(echo "$SECRET_JSON" | jq -r '.DB_PASSWORD // empty')" >> "$APP_DIR/.env"
  chown ec2-user:ec2-user "$APP_DIR/.env"
  chmod 600 "$APP_DIR/.env"
  echo "Environment loaded from Secrets Manager"
else
  echo "WARNING: No secrets found in Secrets Manager. Create ${project_name}/app secret."
  touch "$APP_DIR/.env"
fi

# ── Systemd service for auto-restart ─────────────────────────────────────────
cat > /etc/systemd/system/kobbl.service <<'SERVICE'
[Unit]
Description=Kobbl Application
After=docker.service
Requires=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
WorkingDirectory=/opt/kobbl
ExecStart=/usr/bin/docker compose up -d --pull always
ExecStop=/usr/bin/docker compose down
TimeoutStartSec=300
User=ec2-user

[Install]
WantedBy=multi-user.target
SERVICE

systemctl daemon-reload
systemctl enable kobbl

# ── Pull latest images and start ──────────────────────────────────────────────
cd "$APP_DIR"

# Pull all images
docker pull "$ECR_REGISTRY/${ecr_backend_repo}:latest"  || true
docker pull "$ECR_REGISTRY/${ecr_frontend_repo}:latest" || true
docker pull "$ECR_REGISTRY/${ecr_runner_repo}:latest"   || true

# Start services (will skip if images aren't pushed yet — deploy pipeline handles this)
if docker images "$ECR_REGISTRY/${ecr_backend_repo}:latest" --format "{{.Repository}}" | grep -q "${ecr_backend_repo}"; then
  docker compose up -d
  echo "=== Services started ==="
  docker compose ps
else
  echo "=== Images not yet in ECR — run the kobbl deploy pipeline first ==="
fi

echo "=== Bootstrap complete at $(date) ==="

## OPTION 2: Minimal Managed Services ($80/month infrastructure)

**Best for**: Small teams, low-traffic production, acceptable downtime risk

### Architecture

```
AWS Managed Infrastructure (Minimal)
├── RDS PostgreSQL (db.t4g.micro, Single-AZ, 20GB)
├── ElastiCache Redis (cache.t4g.micro, Single-AZ)
├── EC2 Instance (t4g.medium, 2 vCPU, 4GB RAM)
│   ├── Backend API (Docker)
│   └── Celery Worker (Docker)
├── S3 (frontend static files)
└── CloudFront (CDN)
```

### Cost Breakdown

| Component | Specification | Monthly Cost |
|-----------|--------------|--------------|
| **EC2 Compute** | 1x t4g.medium (2 vCPU, 4GB RAM) | $25.18 |
| **RDS PostgreSQL** | db.t4g.micro Single-AZ (1 vCPU, 1GB, 20GB GP3) | $13.87 |
| **ElastiCache Redis** | cache.t4g.micro Single-AZ (2 vCPU, 555MB) | $12.31 |
| **EBS Storage** | 30GB GP3 for EC2 | $2.40 |
| **Data Transfer** | ~100GB/month | $9.00 |
| **S3** | Frontend storage (5GB) | $0.12 |
| **CloudFront** | CDN (100GB/month) | $8.50 |
| **NAT Instance** | t4g.nano (replaces NAT Gateway) | $3.07 |
| **Route53** | Hosted zone + queries | $0.50 |
| **Secrets Manager** | 2 secrets | $0.80 |
| **CloudWatch** | Logs + basic metrics | $5.00 |
| **RDS Backups** | Automated (7-day retention) | FREE |
| **TOTAL INFRASTRUCTURE** | | **$80.75/month** |
| **+ LLM costs** | Claude Sonnet + GPT-4o-mini | **$60.00/month** |
| **TOTAL** | | **$140.75/month** |

### What You Get vs Option 1

**Automatic features from AWS:**
- ✅ **Automated RDS backups** with 7-day retention + point-in-time recovery
- ✅ **Automated PostgreSQL patching** (no manual work)
- ✅ **Automated Redis updates** (minor version patches)
- ✅ **CloudWatch monitoring** for DB and Redis metrics
- ✅ **Performance Insights** for database query optimization (7-day retention)
- ✅ **Managed failover** - can upgrade to Multi-AZ with one click
- ✅ **Encryption at rest** for both RDS and ElastiCache
- ✅ **IAM authentication** option for PostgreSQL
- ✅ **Query logging** and slow query analysis

**What you lose vs Option 3 (Balanced):**
- ⚠️ **Single-AZ only** - no automatic failover (~15 min manual recovery if AZ fails)
- ⚠️ **Limited resources** - 1GB RAM for PostgreSQL, 555MB for Redis
- ⚠️ **No load balancer** - can't easily scale horizontally
- ⚠️ **No ECS** - manual Docker management on EC2

### Terraform Configuration

Create `terraform/minimal-managed/main.tf`:

```hcl
terraform {
  required_version = ">= 1.6"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = {
      Environment = "production"
      Project     = "Kobbl"
      Tier        = "minimal-managed"
      ManagedBy   = "Terraform"
    }
  }
}

# VPC
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags = { Name = "kobbl-vpc" }
}

# Public subnet (for NAT instance and bastion)
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${var.aws_region}a"
  map_public_ip_on_launch = true
  tags = { Name = "kobbl-public-subnet" }
}

# Private subnet (for RDS and Redis)
resource "aws_subnet" "private_a" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.10.0/24"
  availability_zone = "${var.aws_region}a"
  tags = { Name = "kobbl-private-subnet-a" }
}

resource "aws_subnet" "private_b" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = "10.0.11.0/24"
  availability_zone = "${var.aws_region}b"
  tags = { Name = "kobbl-private-subnet-b" }
}

# Internet Gateway
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "kobbl-igw" }
}

# NAT Instance (cost-optimized alternative to NAT Gateway)
resource "aws_instance" "nat" {
  ami                    = data.aws_ami.nat_instance.id
  instance_type          = "t4g.nano"  # $3/month vs $35/month for NAT Gateway
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.nat.id]
  source_dest_check      = false

  tags = { Name = "kobbl-nat-instance" }
}

resource "aws_eip" "nat" {
  domain = "vpc"
  instance = aws_instance.nat.id
  tags     = { Name = "kobbl-nat-eip" }
}

data "aws_ami" "nat_instance" {
  most_recent = true
  owners      = ["amazon"]
  filter {
    name   = "name"
    values = ["amzn-ami-vpc-nat-*"]
  }
}

# Route tables
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  tags = { Name = "kobbl-public-rt" }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block  = "0.0.0.0/0"
    instance_id = aws_instance.nat.id
  }
  tags = { Name = "kobbl-private-rt" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private_a" {
  subnet_id      = aws_subnet.private_a.id
  route_table_id = aws_route_table.private.id
}

resource "aws_route_table_association" "private_b" {
  subnet_id      = aws_subnet.private_b.id
  route_table_id = aws_route_table.private.id
}

# Security Groups
resource "aws_security_group" "app" {
  name        = "kobbl-app"
  description = "Security group for Kobbl application EC2"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # Restrict to your IP in production
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "rds" {
  name        = "kobbl-rds"
  description = "Security group for RDS PostgreSQL"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "redis" {
  name        = "kobbl-redis"
  description = "Security group for ElastiCache Redis"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port       = 6379
    to_port         = 6379
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "nat" {
  name        = "kobbl-nat"
  description = "Security group for NAT instance"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [aws_vpc.main.cidr_block]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# RDS PostgreSQL (Single-AZ for cost optimization)
resource "aws_db_subnet_group" "main" {
  name       = "kobbl-db-subnet"
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_b.id]
}

resource "aws_db_instance" "main" {
  identifier        = "kobbl-production"
  engine            = "postgres"
  engine_version    = "15.4"
  instance_class    = "db.t4g.micro"  # 1 vCPU, 1GB RAM
  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  # COST OPTIMIZATION: Single-AZ (no Multi-AZ failover)
  multi_az = false
  availability_zone = "${var.aws_region}a"

  db_name  = "kobbl_production"
  username = "kobbl_admin"
  password = var.db_password

  vpc_security_group_ids = [aws_security_group.rds.id]
  db_subnet_group_name   = aws_db_subnet_group.main.name

  # Automated backups (FREE)
  backup_retention_period      = 7
  backup_window                = "03:00-04:00"
  maintenance_window           = "mon:04:00-mon:05:00"
  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]

  # Performance Insights (7-day retention is FREE)
  performance_insights_enabled          = true
  performance_insights_retention_period = 7

  # Deletion protection
  skip_final_snapshot       = false
  final_snapshot_identifier = "kobbl-final-${formatdate("YYYY-MM-DD-hhmm", timestamp())}"
  deletion_protection       = true

  tags = { Name = "kobbl-postgres" }
}

# ElastiCache Redis (Single node for cost optimization)
resource "aws_elasticache_subnet_group" "main" {
  name       = "kobbl-redis-subnet"
  subnet_ids = [aws_subnet.private_a.id, aws_subnet.private_b.id]
}

resource "aws_elasticache_cluster" "main" {
  cluster_id           = "kobbl-production"
  engine               = "redis"
  engine_version       = "7.1"
  node_type            = "cache.t4g.micro"  # 2 vCPU, 555MB RAM
  num_cache_nodes      = 1  # Single node (no replication)
  parameter_group_name = "default.redis7"
  port                 = 6379

  subnet_group_name  = aws_elasticache_subnet_group.main.name
  security_group_ids = [aws_security_group.redis.id]

  # Encryption
  at_rest_encryption_enabled = true
  transit_encryption_enabled = false  # Disable for better performance (same VPC)

  # Snapshots
  snapshot_retention_limit = 5
  snapshot_window          = "03:00-05:00"

  tags = { Name = "kobbl-redis" }
}

# EC2 Instance for application
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-kernel-6.1-arm64"]
  }
}

resource "aws_instance" "app" {
  ami           = data.aws_ami.amazon_linux.id
  instance_type = "t4g.medium"  # 2 vCPU, 4GB RAM (Graviton2)

  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.app.id]
  associate_public_ip_address = true

  iam_instance_profile = aws_iam_instance_profile.app.name

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }

  user_data = base64encode(templatefile("${path.module}/user-data.sh", {
    db_endpoint         = aws_db_instance.main.endpoint
    redis_endpoint      = aws_elasticache_cluster.main.cache_nodes[0].address
    aws_region          = var.aws_region
    ecr_repository_url  = "${var.aws_account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/kobbl-backend"
  }))

  tags = { Name = "kobbl-app" }
}

# IAM Role for EC2
resource "aws_iam_role" "app" {
  name = "kobbl-app-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_instance_profile" "app" {
  name = "kobbl-app-profile"
  role = aws_iam_role.app.name
}

resource "aws_iam_role_policy_attachment" "app_ecr" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

resource "aws_iam_role_policy_attachment" "app_secrets" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/SecretsManagerReadWrite"
}

resource "aws_iam_role_policy_attachment" "app_bedrock" {
  role       = aws_iam_role.app.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonBedrockFullAccess"
}

# Elastic IP for EC2 (static IP for domain)
resource "aws_eip" "app" {
  domain   = "vpc"
  instance = aws_instance.app.id
  tags     = { Name = "kobbl-app-eip" }
}

# S3 bucket for frontend
resource "aws_s3_bucket" "frontend" {
  bucket = "kobbl-frontend-${var.aws_account_id}"
  tags   = { Name = "kobbl-frontend" }
}

resource "aws_s3_bucket_public_access_block" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_policy" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "PublicReadGetObject"
      Effect = "Allow"
      Principal = "*"
      Action   = "s3:GetObject"
      Resource = "${aws_s3_bucket.frontend.arn}/*"
    }]
  })
}

resource "aws_s3_bucket_website_configuration" "frontend" {
  bucket = aws_s3_bucket.frontend.id

  index_document {
    suffix = "index.html"
  }

  error_document {
    key = "index.html"
  }
}

# CloudFront distribution
resource "aws_cloudfront_distribution" "frontend" {
  enabled             = true
  default_root_object = "index.html"
  price_class         = "PriceClass_100"  # Only US, Canada, Europe

  origin {
    domain_name = aws_s3_bucket.frontend.bucket_regional_domain_name
    origin_id   = "S3-kobbl-frontend"
  }

  default_cache_behavior {
    allowed_methods        = ["GET", "HEAD", "OPTIONS"]
    cached_methods         = ["GET", "HEAD"]
    target_origin_id       = "S3-kobbl-frontend"
    viewer_protocol_policy = "redirect-to-https"

    forwarded_values {
      query_string = false
      cookies {
        forward = "none"
      }
    }

    min_ttl     = 0
    default_ttl = 3600
    max_ttl     = 86400
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }

  tags = { Name = "kobbl-frontend-cdn" }
}

# Outputs
output "ec2_public_ip" {
  value = aws_eip.app.public_ip
}

output "rds_endpoint" {
  value = aws_db_instance.main.endpoint
}

output "redis_endpoint" {
  value = aws_elasticache_cluster.main.cache_nodes[0].address
}

output "cloudfront_domain" {
  value = aws_cloudfront_distribution.frontend.domain_name
}
```

Create `terraform/minimal-managed/variables.tf`:

```hcl
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "aws_account_id" {
  description = "AWS account ID"
  type        = string
}

variable "db_password" {
  description = "RDS database password"
  type        = string
  sensitive   = true
}
```

### Pros & Cons

**Pros:**
- ✅ **Automated backups** with point-in-time recovery (7 days)
- ✅ **Automated patching** for PostgreSQL and Redis
- ✅ **CloudWatch monitoring** - DB metrics, slow queries, memory usage
- ✅ **Performance Insights** - query analysis (7-day retention FREE)
- ✅ **Encryption at rest** for both database and cache
- ✅ **Lower operational burden** than Option 1
- ✅ **Still very affordable** (~$81/month infrastructure + $60 LLM = **$141/month**)

**Cons:**
- ⚠️ **Single-AZ** - no automatic failover (15 min manual recovery if AZ fails)
- ⚠️ **Limited resources** - 1GB RAM for PostgreSQL, 555MB for Redis
- ⚠️ **Single EC2 instance** - no horizontal scaling
- ⚠️ **No load balancer** - manual scaling required
- ⚠️ **NAT instance** (less reliable than NAT Gateway, but $32/month cheaper)

**When to use:**
- Small production application
- Traffic < 1000 requests/hour
- Can tolerate 15-30 min downtime during AZ failures (rare)
- Want automated backups and patching
- Budget-conscious but want managed services

---
# Kobbl Workflow Executor Infrastructure

Terraform configuration for AWS ECS Fargate infrastructure that executes Kobbl workflows with cached Docker images.

## 🏗️ Architecture Overview

This infrastructure supports the **cached Docker image architecture** for workflow execution:

```
┌─────────────────────────────────────────────────────────────┐
│                     AWS Infrastructure                       │
│                                                              │
│  ┌──────────┐    ┌─────────────┐    ┌──────────────┐       │
│  │   ECR    │───▶│  CodeBuild  │───▶│ ECS Fargate  │       │
│  │          │    │             │    │              │       │
│  │ - base   │    │ Builds      │    │ Runs         │       │
│  │ - deps-* │    │ images      │    │ workflows    │       │
│  └──────────┘    └─────────────┘    └──────────────┘       │
│                                                              │
│  ┌───────────────────────────────────────────────────┐      │
│  │         CloudWatch Logs                           │      │
│  │  - ECS task logs                                  │      │
│  │  - CodeBuild logs                                 │      │
│  └───────────────────────────────────────────────────┘      │
└─────────────────────────────────────────────────────────────┘
```

### Components

- **ECR (Elastic Container Registry)**: Stores Docker images
  - Base image: `kobbl-executor:base`
  - Cached images: `kobbl-executor:deps-{hash}`

- **ECS Fargate**: Serverless container execution
  - Runs workflow executor containers
  - Auto-scales based on demand
  - Uses FARGATE_SPOT by default (70% cost savings)

- **CodeBuild**: Dynamic image building
  - Builds workflow-specific images
  - Caches images by dependency hash
  - Triggered programmatically from backend

- **IAM Roles**: Security and permissions
  - ECS Task Execution Role: Pull images, write logs
  - ECS Task Role: Access AWS services during execution
  - CodeBuild Role: Build and push images

- **CloudWatch Logs**: Monitoring and debugging
  - ECS task execution logs
  - CodeBuild build logs

---

## 🚀 Quick Start

### Prerequisites

1. **AWS CLI** installed and configured
   ```bash
   aws --version
   aws configure
   ```

2. **Terraform** installed (v1.0+)
   ```bash
   terraform --version
   ```

3. **AWS Credentials** with permissions for:
   - ECR (create repositories, push/pull images)
   - ECS (create clusters, task definitions, run tasks)
   - IAM (create roles and policies)
   - CodeBuild (create projects)
   - CloudWatch (create log groups)
   - VPC (if creating new VPC)

### Setup Steps

#### 1. Configure Variables

```bash
# Copy example variables
cp terraform.tfvars.example terraform.tfvars

# Edit terraform.tfvars
nano terraform.tfvars
```

Minimum required configuration:
```hcl
aws_region   = "us-east-1"
environment  = "dev"
project_name = "kobbl"
```

#### 2. Initialize Terraform

```bash
terraform init
```

This downloads required providers and sets up the backend.

#### 3. Preview Changes

```bash
terraform plan
```

Review the resources that will be created.

#### 4. Create Infrastructure

```bash
terraform apply
```

Type `yes` when prompted. This typically takes 2-3 minutes.

#### 5. Save Outputs

```bash
# Save environment variables for Railway
terraform output -json environment_variables > env_vars.json

# Or view directly
terraform output
```

---

## 📦 What Gets Created

### Resources Created

| Resource | Purpose | Cost (approx) |
|----------|---------|---------------|
| ECR Repository | Store Docker images | ~$0.10/GB/month |
| ECS Cluster | Container orchestration | Free (pay for tasks) |
| ECS Task Definition | Container configuration | Free |
| IAM Roles (3) | Security and permissions | Free |
| Security Group | Network security | Free |
| CloudWatch Log Groups (2) | Logging | ~$0.50/GB |
| CodeBuild Project | Image building | ~$0.005/build minute |

### Cost Estimates

**Testing (spin up/down as needed)**:
- Infrastructure: ~$0 (no always-on resources)
- Per workflow execution: ~$0.01-0.02
- Per image build: ~$0.01-0.05
- **Total monthly (100 executions)**: ~$2-5

**Production (24/7)**:
- No always-on costs with Fargate Spot
- Pay only when workflows run
- **Estimated monthly (1000 executions)**: ~$20-50

---

## 🔧 Common Operations

### Spin Up Infrastructure

```bash
# From kobbl-infra directory
terraform apply
```

### Spin Down Infrastructure

```bash
# Destroy all resources (saves costs when not testing)
terraform destroy
```

⚠️ **Warning**: This deletes everything including Docker images in ECR!

### Update Infrastructure

```bash
# After modifying .tf files
terraform plan
terraform apply
```

### View Current State

```bash
# List all resources
terraform state list

# Show specific resource
terraform show aws_ecs_cluster.main
```

### Get Output Values

```bash
# All outputs
terraform output

# Specific output
terraform output ecr_repository_url

# JSON format
terraform output -json
```

---

## 🔑 Post-Deployment Setup

### 1. Build Base Docker Image

```bash
# Navigate to Kobbl project
cd ../kobbl

# Get AWS account ID
export AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

# Build and push base image
./build-and-push-executor.sh
```

This creates the base image: `{account-id}.dkr.ecr.us-east-1.amazonaws.com/kobbl/workflow-executor:base`

### 2. Configure Railway Environment Variables

Set these in Railway dashboard:

```bash
# Get values from Terraform
terraform output -json environment_variables

# Set in Railway:
AWS_REGION=us-east-1
AWS_ACCOUNT_ID=123456789012
AWS_ACCESS_KEY_ID=your_key
AWS_SECRET_ACCESS_KEY=your_secret
ECR_REPOSITORY=kobbl/workflow-executor
ECS_CLUSTER=kobbl-workflow-executor
ECS_TASK_DEFINITION=kobbl-executor-task
ECS_SUBNETS=subnet-abc123,subnet-def456
ECS_SECURITY_GROUPS=sg-abc123
CODEBUILD_PROJECT_NAME=kobbl-executor-image-builder
```

### 3. Apply Database Migrations

```bash
# Connect to Railway PostgreSQL
psql $DATABASE_URL -f ../kobbl/migrations/001_add_ecs_fields_to_workflow_sessions.sql
psql $DATABASE_URL -f ../kobbl/migrations/002_create_workflow_docker_images.sql
```

### 4. Test Execution

```bash
# Via API
curl -X POST https://your-app.railway.app/workflows/{id}/execute-ecs \
  -H "Authorization: Bearer $TOKEN"

# Check logs
aws logs tail /ecs/kobbl-workflow-executor --follow
```

---

## 🐛 Troubleshooting

### ECR Push Fails

```bash
# Re-authenticate to ECR
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin \
  $(aws sts get-caller-identity --query Account --output text).dkr.ecr.us-east-1.amazonaws.com
```

### ECS Task Won't Start

Check:
1. Task definition has valid image URI
2. Security group allows outbound internet
3. Subnets are in correct VPC
4. IAM roles have correct permissions

```bash
# View task failures
aws ecs describe-tasks --cluster kobbl-workflow-executor --tasks {task-arn}
```

### CodeBuild Fails

```bash
# View build logs
aws codebuild batch-get-builds --ids {build-id}

# Or in CloudWatch
aws logs tail /aws/codebuild/kobbl-executor-image-builder --follow
```

### Terraform State Issues

```bash
# Refresh state
terraform refresh

# If corrupted, download from S3 (if using remote backend)
# Or restore from backup

# Import existing resource
terraform import aws_ecs_cluster.main kobbl-workflow-executor
```

---

## 🔐 Security Best Practices

### 1. Use AWS Secrets Manager

Store sensitive values in Secrets Manager instead of environment variables:

```bash
# Create secret
aws secretsmanager create-secret \
  --name kobbl/database-url \
  --secret-string "postgresql://user:pass@host:5432/db"

# Reference in ECS task definition (see ecs.tf)
```

### 2. Least Privilege IAM

The IAM roles follow least privilege:
- ECS tasks can only read secrets
- CodeBuild can only push to ECR
- No admin permissions

### 3. Enable Container Insights

Already enabled in ECS cluster for monitoring.

### 4. Network Security

- ECS tasks run in private subnets with NAT gateway (if using custom VPC)
- Security groups only allow outbound traffic
- No inbound traffic allowed

---

## 📊 Monitoring

### CloudWatch Logs

```bash
# ECS task logs
aws logs tail /ecs/kobbl-workflow-executor --follow

# CodeBuild logs
aws logs tail /aws/codebuild/kobbl-executor-image-builder --follow

# Filter for errors
aws logs tail /ecs/kobbl-workflow-executor --filter-pattern "ERROR"
```

### ECS Metrics

View in CloudWatch Console:
- Task count
- CPU utilization
- Memory utilization
- Task failures

### Cost Monitoring

```bash
# View current month costs
aws ce get-cost-and-usage \
  --time-period Start=2026-03-01,End=2026-03-31 \
  --granularity MONTHLY \
  --metrics "UnblendedCost" \
  --filter file://filter.json
```

---

## 🗑️ Cleanup

### Delete Everything

```bash
# Destroy all infrastructure
terraform destroy
```

This removes:
- ECR repository (and all images)
- ECS cluster and task definitions
- IAM roles
- Security groups
- CloudWatch log groups

### Selective Cleanup

```bash
# Delete specific resource
terraform destroy -target=aws_ecs_cluster.main

# Delete old ECR images (manually)
aws ecr list-images --repository-name kobbl/workflow-executor --query 'imageIds[*]' --output json | \
  jq -r '.[] | select(.imageTag | startswith("deps-")) | .imageTag' | \
  while read tag; do
    aws ecr batch-delete-image --repository-name kobbl/workflow-executor --image-ids imageTag=$tag
  done
```

---

## 📝 Customization

### Use Custom VPC

Edit `terraform.tfvars`:
```hcl
use_default_vpc = false
vpc_cidr        = "10.0.0.0/16"
```

### Increase Task Resources

Edit `terraform.tfvars`:
```hcl
ecs_task_cpu    = 1024  # 1 vCPU
ecs_task_memory = 2048  # 2 GB
```

### Use Regular Fargate Instead of Spot

Edit `ecs.tf`:
```hcl
default_capacity_provider_strategy {
  capacity_provider = "FARGATE"  # Change from FARGATE_SPOT
  weight            = 100
  base              = 0
}
```

### Add GitHub Webhook

Uncomment webhook resource in `codebuild.tf` for automatic builds on git push.

---

## 🤝 Support

- **Terraform Issues**: Check [Terraform AWS Provider Docs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- **AWS Issues**: Check [AWS ECS Documentation](https://docs.aws.amazon.com/ecs/)
- **Kobbl Issues**: See main Kobbl repository

---

## 📚 Additional Resources

- [Kobbl Architecture Documentation](../kobbl/CACHED_IMAGE_ARCHITECTURE.md)
- [Phase 3 Backend Integration](../kobbl/PHASE3_COMPLETE_BACKEND_INTEGRATION.md)
- [AWS ECS Best Practices](https://docs.aws.amazon.com/AmazonECS/latest/bestpracticesguide/intro.html)
- [Terraform AWS Examples](https://github.com/hashicorp/terraform-provider-aws/tree/main/examples)

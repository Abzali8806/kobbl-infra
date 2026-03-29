# Terraform Variables Reference

Complete list of configurable variables for Kobbl ECS infrastructure.

## 📋 How to Use

1. Copy example file:
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

2. Edit `terraform.tfvars` with your values

3. Apply:
   ```bash
   terraform init
   terraform apply
   ```

---

## 🌍 General Configuration

### `aws_region`
- **Description**: AWS region for all resources
- **Type**: string
- **Default**: `"us-east-1"`
- **Example**: `"us-west-2"`, `"eu-west-1"`, `"ap-southeast-1"`

**Change this to deploy in a different region!**

### `environment`
- **Description**: Environment name
- **Type**: string
- **Default**: `"dev"`
- **Options**: `"dev"`, `"staging"`, `"prod"`

### `project_name`
- **Description**: Project name for resource naming
- **Type**: string
- **Default**: `"kobbl"`

---

## 📦 ECR Configuration

### `ecr_repository_name`
- **Description**: ECR repository name for Docker images
- **Type**: string
- **Default**: `"kobbl/workflow-executor"`

### `ecr_image_tag_mutability`
- **Description**: Image tag mutability
- **Type**: string
- **Default**: `"MUTABLE"`
- **Options**: `"MUTABLE"`, `"IMMUTABLE"`

### `ecr_scan_on_push`
- **Description**: Enable image scanning on push
- **Type**: bool
- **Default**: `true`

---

## 🚀 ECS Configuration

### `ecs_cluster_name`
- **Description**: Name of ECS cluster
- **Type**: string
- **Default**: `"kobbl-workflow-executor"`

### `ecs_task_family`
- **Description**: Task definition family name
- **Type**: string
- **Default**: `"kobbl-executor-task"`

### `ecs_task_cpu`
- **Description**: CPU units for task
- **Type**: number
- **Default**: `512` (0.5 vCPU)
- **Options**: `256`, `512`, `1024`, `2048`, `4096`

**Adjust based on workflow requirements!**

### `ecs_task_memory`
- **Description**: Memory in MB
- **Type**: number
- **Default**: `1024` (1 GB)
- **Options**: `512`, `1024`, `2048`, `3072`, `4096`, `5120`, `6144`, `7168`, `8192`

**Must be compatible with CPU value!**

### `ecs_container_name`
- **Description**: Container name in task definition
- **Type**: string
- **Default**: `"kobbl-executor"`

---

## 🔨 CodeBuild Configuration

### `codebuild_project_name`
- **Description**: CodeBuild project name
- **Type**: string
- **Default**: `"kobbl-executor-image-builder"`

### `codebuild_compute_type`
- **Description**: Compute type for builds
- **Type**: string
- **Default**: `"BUILD_GENERAL1_MEDIUM"`
- **Options**:
  - `"BUILD_GENERAL1_SMALL"` - 3 GB RAM, 2 vCPU
  - `"BUILD_GENERAL1_MEDIUM"` - 7 GB RAM, 4 vCPU (default)
  - `"BUILD_GENERAL1_LARGE"` - 15 GB RAM, 8 vCPU

**Use LARGE if builds timeout!**

### `codebuild_image`
- **Description**: Docker image for CodeBuild
- **Type**: string
- **Default**: `"aws/codebuild/standard:7.0"`

**Change if you need a different runtime version!**

### `codebuild_timeout`
- **Description**: Build timeout in minutes
- **Type**: number
- **Default**: `20`

### `github_repo_url`
- **Description**: GitHub repository URL
- **Type**: string
- **Default**: `""` (empty)
- **Example**: `"https://github.com/your-org/kobbl.git"`

**Leave empty if providing buildspec via API!**

### `github_branch`
- **Description**: GitHub branch to build from
- **Type**: string
- **Default**: `"main"`

---

## 🌐 Networking Configuration

### `use_default_vpc`
- **Description**: Use default VPC or create new
- **Type**: bool
- **Default**: `true`

**Set to `false` to create a custom VPC!**

### `vpc_cidr`
- **Description**: CIDR block for custom VPC
- **Type**: string
- **Default**: `"10.0.0.0/16"`

**Only used if `use_default_vpc = false`**

---

## 📊 CloudWatch Configuration

### `log_retention_days`
- **Description**: Log retention period
- **Type**: number
- **Default**: `7`
- **Options**: `1`, `3`, `5`, `7`, `14`, `30`, `60`, `90`, `120`, `150`, `180`, `365`, `400`, `545`, `731`, `1827`, `3653`

**Longer retention = higher cost!**

---

## 💰 Cost Optimization

### `use_fargate_spot`
- **Description**: Use FARGATE_SPOT for 70% savings
- **Type**: bool
- **Default**: `true`

**Set to `false` for guaranteed availability (higher cost)**

| Mode | Cost | Reliability |
|------|------|-------------|
| FARGATE_SPOT | ~$0.012/hr | May be interrupted |
| FARGATE | ~$0.04/hr | Always available |

### `enable_container_insights`
- **Description**: Enable CloudWatch Container Insights
- **Type**: bool
- **Default**: `true`

**Set to `false` to reduce monitoring costs**

Additional cost: ~$0.30/month per task

---

## 🔐 Sensitive Variables

These variables are marked as `sensitive` and should be set via environment variables or AWS Secrets Manager.

### `database_url`
- **Description**: PostgreSQL connection string
- **Type**: string (sensitive)
- **Default**: `""`
- **Example**: `"postgresql://user:pass@host:5432/kobbl"`

### `redis_url`
- **Description**: Redis connection string
- **Type**: string (sensitive)
- **Default**: `""`
- **Example**: `"redis://host:6379/0"`

---

## 📝 Example Configuration

### Minimal (Development)

```hcl
# terraform.tfvars
aws_region   = "us-east-1"
environment  = "dev"
project_name = "kobbl"
```

### Production (Cost-Optimized)

```hcl
# terraform.tfvars
aws_region   = "us-east-1"
environment  = "prod"
project_name = "kobbl"

# Increase resources for production
ecs_task_cpu    = 1024
ecs_task_memory = 2048

# Use FARGATE_SPOT for cost savings
use_fargate_spot = true

# Keep logs for 30 days
log_retention_days = 30

# Enable monitoring
enable_container_insights = true
```

### Production (High Availability)

```hcl
# terraform.tfvars
aws_region   = "us-east-1"
environment  = "prod"
project_name = "kobbl"

# High resources
ecs_task_cpu    = 2048
ecs_task_memory = 4096

# Use regular FARGATE (no interruptions)
use_fargate_spot = false

# Keep logs for 90 days
log_retention_days = 90

# Enable monitoring
enable_container_insights = true

# Larger CodeBuild for faster builds
codebuild_compute_type = "BUILD_GENERAL1_LARGE"
```

### Multi-Region Setup

```hcl
# terraform.tfvars (us-east-1)
aws_region   = "us-east-1"
environment  = "prod-us"
project_name = "kobbl"
```

```hcl
# terraform.tfvars (eu-west-1)
aws_region   = "eu-west-1"
environment  = "prod-eu"
project_name = "kobbl"
```

**Deploy same infrastructure in multiple regions!**

---

## 🔄 Changing Variables After Deployment

### Non-Destructive Changes

These can be changed without downtime:

- ✅ `log_retention_days` - Updates log groups
- ✅ `ecs_task_cpu` / `ecs_task_memory` - Updates task definition
- ✅ `codebuild_timeout` - Updates CodeBuild project
- ✅ `use_fargate_spot` - Updates capacity provider
- ✅ `enable_container_insights` - Updates cluster setting

### Destructive Changes

These may cause downtime or data loss:

- ⚠️ `aws_region` - Recreates ALL resources
- ⚠️ `ecr_repository_name` - Recreates ECR (loses images)
- ⚠️ `ecs_cluster_name` - Recreates cluster (stops tasks)

**Always run `terraform plan` before applying changes!**

---

## 🎯 Variable Precedence

Terraform loads variables in this order (later overrides earlier):

1. **Default values** in `variables.tf`
2. **`terraform.tfvars`** file (if exists)
3. **Environment variables** (`TF_VAR_aws_region=us-west-2`)
4. **Command line** (`-var="aws_region=us-west-2"`)

---

## 📊 Cost Impact by Variable

| Variable | Setting | Monthly Cost Impact |
|----------|---------|---------------------|
| `use_fargate_spot` | `true` | -70% |
| `use_fargate_spot` | `false` | Base cost |
| `enable_container_insights` | `true` | +$0.30/task |
| `enable_container_insights` | `false` | $0 |
| `log_retention_days` | `7` | ~$0.10 |
| `log_retention_days` | `90` | ~$0.50 |
| `ecs_task_cpu` | `512` | ~$0.012/hr (SPOT) |
| `ecs_task_cpu` | `2048` | ~$0.048/hr (SPOT) |

---

## ✅ Best Practices

1. **Always use variables** for region-specific values
2. **Store secrets** in AWS Secrets Manager, not in `.tfvars`
3. **Test changes** with `terraform plan` first
4. **Use FARGATE_SPOT** for testing environments
5. **Enable Container Insights** in production
6. **Keep logs** for compliance requirements
7. **Version control** `terraform.tfvars.example`
8. **Never commit** `terraform.tfvars` to git

---

## 🔍 See Also

- [Main README](README.md) - Complete infrastructure guide
- [GitHub Actions Workflows](.github/WORKFLOWS.md) - CI/CD documentation
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

# ============================================================================
# Terraform Outputs
# ============================================================================
# These values are displayed after terraform apply and can be used by other systems

# ============================================================================
# ECR Outputs
# ============================================================================

output "ecr_repository_url" {
  description = "URL of the ECR repository"
  value       = aws_ecr_repository.workflow_executor.repository_url
}

output "ecr_repository_arn" {
  description = "ARN of the ECR repository"
  value       = aws_ecr_repository.workflow_executor.arn
}

output "ecr_repository_name" {
  description = "Name of the ECR repository"
  value       = aws_ecr_repository.workflow_executor.name
}

# ============================================================================
# ECS Outputs
# ============================================================================

output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = aws_ecs_cluster.main.name
}

output "ecs_cluster_arn" {
  description = "ARN of the ECS cluster"
  value       = aws_ecs_cluster.main.arn
}

output "ecs_task_definition_family" {
  description = "Family of the ECS task definition"
  value       = aws_ecs_task_definition.workflow_executor.family
}

output "ecs_task_definition_arn" {
  description = "ARN of the ECS task definition"
  value       = aws_ecs_task_definition.workflow_executor.arn
}

output "ecs_task_execution_role_arn" {
  description = "ARN of the ECS task execution role"
  value       = aws_iam_role.ecs_task_execution_role.arn
}

output "ecs_task_role_arn" {
  description = "ARN of the ECS task role"
  value       = aws_iam_role.ecs_task_role.arn
}

# ============================================================================
# CodeBuild Outputs
# ============================================================================

output "codebuild_project_name" {
  description = "Name of the CodeBuild project"
  value       = aws_codebuild_project.image_builder.name
}

output "codebuild_project_arn" {
  description = "ARN of the CodeBuild project"
  value       = aws_codebuild_project.image_builder.arn
}

output "codebuild_role_arn" {
  description = "ARN of the CodeBuild IAM role"
  value       = aws_iam_role.codebuild_role.arn
}

# ============================================================================
# Networking Outputs
# ============================================================================

output "vpc_id" {
  description = "ID of the VPC being used"
  value       = local.vpc_id
}

output "subnet_ids" {
  description = "IDs of the subnets for ECS tasks"
  value       = local.subnet_ids
}

output "security_group_id" {
  description = "ID of the security group for ECS tasks"
  value       = aws_security_group.ecs_tasks.id
}

# ============================================================================
# CloudWatch Outputs
# ============================================================================

output "ecs_log_group_name" {
  description = "Name of the CloudWatch log group for ECS tasks"
  value       = aws_cloudwatch_log_group.ecs_tasks.name
}

output "codebuild_log_group_name" {
  description = "Name of the CloudWatch log group for CodeBuild"
  value       = aws_cloudwatch_log_group.codebuild.name
}

# ============================================================================
# Environment Variables for Railway/Backend
# ============================================================================

output "environment_variables" {
  description = "Environment variables to set in Railway or backend .env"
  value = {
    AWS_REGION                 = var.aws_region
    AWS_ACCOUNT_ID             = data.aws_caller_identity.current.account_id
    ECR_REPOSITORY             = var.ecr_repository_name
    ECS_CLUSTER                = aws_ecs_cluster.main.name
    ECS_TASK_DEFINITION        = aws_ecs_task_definition.workflow_executor.family
    ECS_SUBNETS                = join(",", local.subnet_ids)
    ECS_SECURITY_GROUPS        = aws_security_group.ecs_tasks.id
    CODEBUILD_PROJECT_NAME     = aws_codebuild_project.image_builder.name
  }
}

# ============================================================================
# Base Image URI
# ============================================================================

output "base_image_uri" {
  description = "URI for the base executor image"
  value       = "${aws_ecr_repository.workflow_executor.repository_url}:base"
}

# ============================================================================
# Quick Start Commands
# ============================================================================

output "next_steps" {
  description = "Next steps to complete setup"
  value = <<-EOT
    ✅ Infrastructure Created Successfully!

    📋 Next Steps:

    1. Build and push base Docker image:
       cd ../kobbl
       export AWS_ACCOUNT_ID=${data.aws_caller_identity.current.account_id}
       ./build-and-push-executor.sh

    2. Set these environment variables in Railway:
       AWS_REGION=${var.aws_region}
       AWS_ACCOUNT_ID=${data.aws_caller_identity.current.account_id}
       ECR_REPOSITORY=${var.ecr_repository_name}
       ECS_CLUSTER=${aws_ecs_cluster.main.name}
       ECS_TASK_DEFINITION=${aws_ecs_task_definition.workflow_executor.family}
       ECS_SUBNETS=${join(",", local.subnet_ids)}
       ECS_SECURITY_GROUPS=${aws_security_group.ecs_tasks.id}
       CODEBUILD_PROJECT_NAME=${aws_codebuild_project.image_builder.name}

    3. Also set AWS credentials in Railway:
       AWS_ACCESS_KEY_ID=<your-access-key>
       AWS_SECRET_ACCESS_KEY=<your-secret-key>

    4. Apply database migrations:
       psql $DATABASE_URL -f migrations/001_add_ecs_fields_to_workflow_sessions.sql
       psql $DATABASE_URL -f migrations/002_create_workflow_docker_images.sql

    5. Test workflow execution!

    📊 View Logs:
       - ECS Tasks: https://console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#logsV2:log-groups/log-group/${urlencode(aws_cloudwatch_log_group.ecs_tasks.name)}
       - CodeBuild: https://console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#logsV2:log-groups/log-group/${urlencode(aws_cloudwatch_log_group.codebuild.name)}
  EOT
}

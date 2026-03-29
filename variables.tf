# ============================================================================
# General Configuration
# ============================================================================

variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "kobbl"
}

# ============================================================================
# ECR Configuration
# ============================================================================

variable "ecr_repository_name" {
  description = "Name of the ECR repository"
  type        = string
  default     = "kobbl/workflow-executor"
}

variable "ecr_image_tag_mutability" {
  description = "Image tag mutability setting for ECR"
  type        = string
  default     = "MUTABLE"
}

variable "ecr_scan_on_push" {
  description = "Enable image scanning on push"
  type        = bool
  default     = true
}

# ============================================================================
# ECS Configuration
# ============================================================================

variable "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  type        = string
  default     = "kobbl-workflow-executor"
}

variable "ecs_task_family" {
  description = "Family name for ECS task definition"
  type        = string
  default     = "kobbl-executor-task"
}

variable "ecs_task_cpu" {
  description = "CPU units for ECS task (256, 512, 1024, 2048, 4096)"
  type        = number
  default     = 512
}

variable "ecs_task_memory" {
  description = "Memory for ECS task in MB (512, 1024, 2048, 4096, 8192)"
  type        = number
  default     = 1024
}

variable "ecs_container_name" {
  description = "Name of the container in task definition"
  type        = string
  default     = "kobbl-executor"
}

# ============================================================================
# CodeBuild Configuration
# ============================================================================

variable "codebuild_project_name" {
  description = "Name of the CodeBuild project"
  type        = string
  default     = "kobbl-executor-image-builder"
}

variable "codebuild_compute_type" {
  description = "Compute type for CodeBuild (BUILD_GENERAL1_SMALL, BUILD_GENERAL1_MEDIUM, BUILD_GENERAL1_LARGE)"
  type        = string
  default     = "BUILD_GENERAL1_MEDIUM"
}

variable "codebuild_image" {
  description = "Docker image for CodeBuild environment"
  type        = string
  default     = "aws/codebuild/standard:7.0"
}

variable "codebuild_timeout" {
  description = "Build timeout in minutes"
  type        = number
  default     = 20
}

variable "github_repo_url" {
  description = "GitHub repository URL (https://github.com/org/repo.git)"
  type        = string
  default     = ""
}

variable "github_branch" {
  description = "GitHub branch for CodeBuild"
  type        = string
  default     = "main"
}

# ============================================================================
# Networking Configuration
# ============================================================================

variable "use_default_vpc" {
  description = "Use default VPC (true) or create new VPC (false)"
  type        = bool
  default     = true
}

variable "vpc_cidr" {
  description = "CIDR block for VPC (only used if use_default_vpc is false)"
  type        = string
  default     = "10.0.0.0/16"
}

# ============================================================================
# CloudWatch Configuration
# ============================================================================

variable "log_retention_days" {
  description = "CloudWatch log retention in days (1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, etc.)"
  type        = number
  default     = 7
}

# ============================================================================
# Cost Optimization
# ============================================================================

variable "use_fargate_spot" {
  description = "Use FARGATE_SPOT for 70% cost savings (may have occasional interruptions)"
  type        = bool
  default     = true
}

variable "enable_container_insights" {
  description = "Enable CloudWatch Container Insights for ECS cluster (additional cost)"
  type        = bool
  default     = true
}

# ============================================================================
# Database Configuration (for ECS tasks)
# ============================================================================

variable "database_url" {
  description = "PostgreSQL database URL (can be set via environment variable)"
  type        = string
  sensitive   = true
  default     = ""
}

variable "redis_url" {
  description = "Redis URL (optional, can be set via environment variable)"
  type        = string
  sensitive   = true
  default     = ""
}

# ============================================================================
# Amazon ECS (Elastic Container Service)
# ============================================================================

# ECS Cluster
resource "aws_ecs_cluster" "main" {
  name = var.ecs_cluster_name

  setting {
    name  = "containerInsights"
    value = var.enable_container_insights ? "enabled" : "disabled"
  }

  tags = {
    Name = "${var.project_name}-ecs-cluster"
  }
}

# ECS Task Definition
resource "aws_ecs_task_definition" "workflow_executor" {
  family                   = var.ecs_task_family
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = var.ecs_task_cpu
  memory                   = var.ecs_task_memory
  execution_role_arn       = aws_iam_role.ecs_task_execution_role.arn
  task_role_arn            = aws_iam_role.ecs_task_role.arn

  container_definitions = jsonencode([
    {
      name  = var.ecs_container_name
      image = "${aws_ecr_repository.workflow_executor.repository_url}:base"

      essential = true

      # Environment variables (non-sensitive)
      environment = [
        {
          name  = "AWS_REGION"
          value = var.aws_region
        },
        {
          name  = "PYTHONUNBUFFERED"
          value = "1"
        }
      ]

      # Secrets (sensitive values from Secrets Manager or Parameter Store)
      # Note: You'll need to create these secrets manually or via Terraform
      # secrets = [
      #   {
      #     name      = "DATABASE_URL"
      #     valueFrom = "arn:aws:secretsmanager:${var.aws_region}:${data.aws_caller_identity.current.account_id}:secret:kobbl/database-url"
      #   }
      # ]

      # CloudWatch Logs configuration
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.ecs_tasks.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "executor"
        }
      }

      # Resource limits
      # Note: cpu and memory at task level take precedence
      # These are for individual container limits (optional)
    }
  ])

  tags = {
    Name = "${var.project_name}-task-definition"
  }
}

# Data source for AWS account ID
data "aws_caller_identity" "current" {}

# ECS Capacity Provider (for cost optimization)
resource "aws_ecs_cluster_capacity_providers" "main" {
  cluster_name = aws_ecs_cluster.main.name

  capacity_providers = ["FARGATE", "FARGATE_SPOT"]

  default_capacity_provider_strategy {
    capacity_provider = var.use_fargate_spot ? "FARGATE_SPOT" : "FARGATE"
    weight            = 100
    base              = 0
  }
}

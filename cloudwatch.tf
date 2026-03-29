# ============================================================================
# CloudWatch Logs
# ============================================================================

# Log group for ECS tasks
resource "aws_cloudwatch_log_group" "ecs_tasks" {
  name              = "/ecs/${var.project_name}-workflow-executor"
  retention_in_days = var.log_retention_days

  tags = {
    Name = "${var.project_name}-ecs-logs"
  }
}

# Log group for CodeBuild
resource "aws_cloudwatch_log_group" "codebuild" {
  name              = "/aws/codebuild/${var.codebuild_project_name}"
  retention_in_days = var.log_retention_days

  tags = {
    Name = "${var.project_name}-codebuild-logs"
  }
}

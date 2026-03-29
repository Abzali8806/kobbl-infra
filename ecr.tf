# ============================================================================
# Amazon ECR (Elastic Container Registry)
# ============================================================================
# Stores Docker images for workflow executor:
# - Base image: kobbl-executor:base
# - Cached images: kobbl-executor:deps-{hash}

resource "aws_ecr_repository" "workflow_executor" {
  name                 = var.ecr_repository_name
  image_tag_mutability = var.ecr_image_tag_mutability

  image_scanning_configuration {
    scan_on_push = var.ecr_scan_on_push
  }

  # Enable encryption at rest
  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name = "${var.project_name}-executor-images"
  }
}

# Lifecycle policy to clean up old untagged images
resource "aws_ecr_lifecycle_policy" "workflow_executor_policy" {
  repository = aws_ecr_repository.workflow_executor.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep last 10 base images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["base"]
          countType     = "imageCountMoreThan"
          countNumber   = 10
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 2
        description  = "Keep dependency images for 30 days"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = ["deps-"]
          countType     = "sinceImagePushed"
          countUnit     = "days"
          countNumber   = 30
        }
        action = {
          type = "expire"
        }
      },
      {
        rulePriority = 3
        description  = "Remove untagged images after 1 day"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 1
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}

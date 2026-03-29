# ============================================================================
# AWS CodeBuild
# ============================================================================
# Builds workflow-specific Docker images dynamically

resource "aws_codebuild_project" "image_builder" {
  name          = var.codebuild_project_name
  description   = "Builds workflow-specific Docker images with dependencies"
  service_role  = aws_iam_role.codebuild_role.arn
  build_timeout = var.codebuild_timeout

  artifacts {
    type = "NO_ARTIFACTS"
  }

  environment {
    compute_type                = var.codebuild_compute_type
    image                       = var.codebuild_image
    type                        = "LINUX_CONTAINER"
    privileged_mode             = true # Required for Docker builds
    image_pull_credentials_type = "CODEBUILD"

    # Default environment variables
    # These can be overridden when starting a build
    environment_variable {
      name  = "AWS_ACCOUNT_ID"
      value = data.aws_caller_identity.current.account_id
    }

    environment_variable {
      name  = "AWS_REGION"
      value = var.aws_region
    }

    environment_variable {
      name  = "ECR_REPOSITORY"
      value = var.ecr_repository_name
    }

    environment_variable {
      name  = "IMAGE_TAG"
      value = "base"
    }

    environment_variable {
      name  = "DEPENDENCIES"
      value = ""
    }

    environment_variable {
      name  = "BASE_IMAGE_URI"
      value = "${aws_ecr_repository.workflow_executor.repository_url}:base"
    }
  }

  # Source configuration for GitHub
  dynamic "source" {
    for_each = var.github_repo_url != "" ? [1] : []
    content {
      type            = "GITHUB"
      location        = var.github_repo_url
      buildspec       = "buildspec.yml"
      git_clone_depth = 1

      git_submodules_config {
        fetch_submodules = false
      }
    }
  }

  # Source configuration for NO_SOURCE (buildspec provided via API)
  dynamic "source" {
    for_each = var.github_repo_url == "" ? [1] : []
    content {
      type      = "NO_SOURCE"
      buildspec = <<-EOT
        version: 0.2
        phases:
          pre_build:
            commands:
              - echo "Note: Using NO_SOURCE mode. Provide buildspec via API when starting build."
          build:
            commands:
              - echo "Build configuration should be provided when starting the build"
      EOT
    }
  }

  logs_config {
    cloudwatch_logs {
      group_name = aws_cloudwatch_log_group.codebuild.name
      status     = "ENABLED"
    }
  }

  cache {
    type  = "LOCAL"
    modes = ["LOCAL_DOCKER_LAYER_CACHE"]
  }

  tags = {
    Name = "${var.project_name}-image-builder"
  }
}

# Optional: GitHub webhook for automatic builds on push
# Uncomment if you want automatic builds on git push
# resource "aws_codebuild_webhook" "image_builder" {
#   project_name = aws_codebuild_project.image_builder.name
#   build_type   = "BUILD"
#
#   filter_group {
#     filter {
#       type    = "EVENT"
#       pattern = "PUSH"
#     }
#
#     filter {
#       type    = "HEAD_REF"
#       pattern = var.github_branch
#     }
#   }
# }

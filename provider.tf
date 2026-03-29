terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Optional: Configure S3 backend for remote state storage
  # To enable:
  # 1. First run: terraform apply in ../kobbl-terraform-state-backend/
  # 2. Uncomment the backend block below and update bucket name
  # 3. Run: terraform init -migrate-state
  
  backend "s3" {
    bucket         = "kobbl-terraform-state-YOUR-ACCOUNT-ID"  # Change this!
    key            = "workflow-executor/terraform.tfstate"
    region         = "us-east-1"  # Change to match your aws_region variable
    dynamodb_table = "kobbl-terraform-locks"
    encrypt        = true
  }
  
  # Note: Backend config doesn't support variables. If you change aws_region,
  # remember to update the region here too, or use partial configuration:
  # terraform init -backend-config="region=us-west-2"
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "Kobbl"
      Component   = "WorkflowExecutor"
      ManagedBy   = "Terraform"
      Environment = var.environment
    }
  }
}

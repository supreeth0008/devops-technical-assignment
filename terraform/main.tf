# -----------------------------------------------------------------------------
# AWS DevOps Free-Tier Technical Assignment - Provider Configuration
# -----------------------------------------------------------------------------

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.50"
    }
  }

  # For state management in a team environment, uncomment the S3 backend below.
  # For local evaluation and testing of this assignment, local state is used.
  # backend "s3" {
  #   bucket         = "devops-assignment-terraform-state"
  #   key            = "prod/terraform.tfstate"
  #   region         = "us-east-1"
  #   encrypt        = true
  #   dynamodb_table = "terraform-state-lock"
  # }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Assignment  = "DevOps Technical Evaluation"
    }
  }
}

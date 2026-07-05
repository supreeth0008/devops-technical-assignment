# -----------------------------------------------------------------------------
# AWS DevOps Free-Tier Technical Assignment - Terraform Variables
# Written by: DevOps Engineering Team
# -----------------------------------------------------------------------------

variable "aws_region" {
  description = "AWS Region to deploy resources. Defaulting to us-east-1 for widest Free Tier availability."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefix used for tagging and naming AWS resources"
  type        = string
  default     = "devops-freetier-prod"
}

variable "environment" {
  description = "Deployment environment (e.g., prod, staging)"
  type        = string
  default     = "production"
}

variable "vpc_cidr" {
  description = "CIDR block for the dedicated application VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "List of public subnet CIDR blocks across Availability Zones"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "instance_type" {
  description = "EC2 instance type. t3.micro is AWS Free Tier eligible in most regions (750 hours/month)."
  type        = string
  default     = "t3.micro"
}

variable "allowed_ssh_cidr" {
  description = "CIDR block allowed to SSH into the EC2 instance. For security best practice, restrict this to your specific administrator IP (e.g., '203.0.113.5/32') instead of 0.0.0.0/0."
  type        = string
  default     = "0.0.0.0/0" # Change to "YOUR_IP/32" in production
}

variable "app_port" {
  description = "Port on which the Node.js Express application listens"
  type        = number
  default     = 3000
}

variable "s3_bucket_name" {
  description = "Globally unique name for the S3 bucket storing assets and backups. If blank, Terraform generates a unique prefixed name."
  type        = string
  default     = ""
}

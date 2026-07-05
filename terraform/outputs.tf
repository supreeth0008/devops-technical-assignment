# -----------------------------------------------------------------------------
# Terraform Outputs
# Displays key connection details and resource endpoints after deployment.
# -----------------------------------------------------------------------------

output "vpc_id" {
  description = "ID of the dedicated application VPC"
  value       = aws_vpc.main.id
}

output "ec2_public_ip" {
  description = "Public IP address of the EC2 application server"
  value       = aws_instance.app_server.public_ip
}

output "ec2_public_dns" {
  description = "Public DNS domain of the EC2 application server"
  value       = aws_instance.app_server.public_dns
}

output "app_url_direct" {
  description = "Direct HTTP URL to Nginx reverse proxy on EC2"
  value       = "http://${aws_instance.app_server.public_ip}/"
}

output "api_gateway_url" {
  description = "URL of the Amazon API Gateway endpoint routing to EC2"
  value       = aws_apigatewayv2_stage.default_stage.invoke_url
}

output "s3_bucket_name" {
  description = "Name of the S3 bucket created for assets and backups"
  value       = aws_s3_bucket.app_storage.bucket
}

output "ssh_connection_command" {
  description = "SSH command to connect to the EC2 instance"
  value       = "ssh -i /path/to/your-key.pem ubuntu@${aws_instance.app_server.public_ip}"
}

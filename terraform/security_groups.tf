# -----------------------------------------------------------------------------
# Security Groups & Firewall Rules
# Adheres to the principle of Least Privilege at the network layer.
# -----------------------------------------------------------------------------

resource "aws_security_group" "ec2_app_sg" {
  name        = "${var.project_name}-ec2-app-sg"
  description = "Firewall rules for application EC2 instance"
  vpc_id      = aws_vpc.main.id

  # SSH Access - Restricted by variable (default warning to restrict to admin IP)
  ingress {
    description = "SSH administrative access"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ssh_cidr]
  }

  # HTTP Access - For Nginx / Certbot validation / standard web requests
  ingress {
    description = "HTTP web traffic"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # HTTPS Access - For encrypted web traffic
  ingress {
    description = "HTTPS secure web traffic"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Direct Node.js App Port (Optional / API Gateway routing)
  ingress {
    description = "Direct Node Express API port"
    from_port   = var.app_port
    to_port     = var.app_port
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Outbound Rules - Full egress for OS updates, NPM installs, and AWS API calls (S3/CloudWatch)
  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-security-group"
  }
}

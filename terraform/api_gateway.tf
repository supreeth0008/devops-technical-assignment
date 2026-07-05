# -----------------------------------------------------------------------------
# Amazon API Gateway (HTTP API v2)
# Configured as a highly scalable ingress endpoint routing traffic to EC2.
# Why HTTP API instead of REST API? HTTP APIs are up to 71% cheaper and offer 
# lower latency than REST APIs, making them ideal for Free Tier and microservices.
# -----------------------------------------------------------------------------

resource "aws_apigatewayv2_api" "http_api" {
  name          = "${var.project_name}-gateway"
  protocol_type = "HTTP"
  description   = "HTTP API Gateway routing ingress traffic to EC2 application server"

  cors_configuration {
    allow_origins = ["*"]
    allow_methods = ["GET", "POST", "PUT", "DELETE", "OPTIONS"]
    allow_headers = ["Content-Type", "Authorization", "X-Requested-With"]
    max_age       = 300
  }

  tags = {
    Name = "${var.project_name}-http-api"
  }
}

# Integration routing traffic directly to EC2 Public DNS/IP over Port 80 (Nginx)
resource "aws_apigatewayv2_integration" "ec2_integration" {
  api_id             = aws_apigatewayv2_api.http_api.id
  integration_type   = "HTTP_PROXY"
  integration_uri    = "http://${aws_instance.app_server.public_ip}:80/{proxy}"
  integration_method = "ANY"
  connection_type    = "INTERNET"
  description        = "Proxy integration to Nginx reverse proxy on EC2"
}

# Root integration without {proxy} variable for root path /
resource "aws_apigatewayv2_integration" "ec2_root_integration" {
  api_id             = aws_apigatewayv2_api.http_api.id
  integration_type   = "HTTP_PROXY"
  integration_uri    = "http://${aws_instance.app_server.public_ip}:80"
  integration_method = "ANY"
  connection_type    = "INTERNET"
  description        = "Root path integration to Nginx reverse proxy on EC2"
}

# Default route catching all subpaths and sending to EC2
resource "aws_apigatewayv2_route" "default_route" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "ANY /{proxy+}"
  target    = "integrations/${aws_apigatewayv2_integration.ec2_integration.id}"
}

resource "aws_apigatewayv2_route" "root_route" {
  api_id    = aws_apigatewayv2_api.http_api.id
  route_key = "ANY /"
  target    = "integrations/${aws_apigatewayv2_integration.ec2_root_integration.id}"
}

# Auto-deploy stage with detailed access logging (if CloudWatch logs enabled)
resource "aws_apigatewayv2_stage" "default_stage" {
  api_id      = aws_apigatewayv2_api.http_api.id
  name        = "$default"
  auto_deploy = true

  default_route_settings {
    throttling_burst_limit = 100
    throttling_rate_limit  = 50
  }

  tags = {
    Environment = var.environment
  }
}

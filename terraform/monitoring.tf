# -----------------------------------------------------------------------------
# Amazon CloudWatch Monitoring, Alarms & Automated Dashboards
# Provides observability across Infrastructure (CPU, Memory, Disk) and 
# Application Performance (Latency, HTTP Request Counts, Error Rates).
# -----------------------------------------------------------------------------

# 1. CloudWatch Log Group for Application JSON Logs
resource "aws_cloudwatch_log_group" "app_logs" {
  name              = "/aws/ec2/${var.project_name}/app-logs"
  retention_in_days = 14 # Keep retention to 14 days to minimize Free Tier storage costs

  tags = {
    Name = "${var.project_name}-app-logs"
  }
}

resource "aws_cloudwatch_log_group" "nginx_logs" {
  name              = "/aws/ec2/${var.project_name}/nginx-access"
  retention_in_days = 14

  tags = {
    Name = "${var.project_name}-nginx-logs"
  }
}

# 2. Metric Filter: Extract 5xx Server Errors from JSON Log stream
resource "aws_cloudwatch_log_metric_filter" "error_5xx_filter" {
  name           = "${var.project_name}-5xx-errors"
  pattern        = "{ $.statusCode >= 500 }"
  log_group_name = aws_cloudwatch_log_group.app_logs.name

  metric_transformation {
    name          = "HTTP5xxErrorCount"
    namespace     = "DevOps/Application"
    value         = "1"
    default_value = "0"
  }
}

# 3. Metric Filter: Extract Request Latency from JSON Log stream
resource "aws_cloudwatch_log_metric_filter" "latency_filter" {
  name           = "${var.project_name}-request-latency"
  pattern        = "{ $.duration = * }"
  log_group_name = aws_cloudwatch_log_group.app_logs.name

  metric_transformation {
    name      = "HttpRequestLatencyMs"
    namespace = "DevOps/Application"
    value     = "$.duration"
  }
}

# 4. CloudWatch Alarm: High CPU Utilization (> 80%)
resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  alarm_name          = "${var.project_name}-high-cpu-alarm"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "Triggered when EC2 CPU utilization exceeds 80% for 2 consecutive minutes."
  treat_missing_data  = "notBreaching"

  dimensions = {
    InstanceId = aws_instance.app_server.id
  }

  tags = {
    Severity = "Critical"
  }
}

# 5. CloudWatch Alarm: High Application 5xx Error Rate
resource "aws_cloudwatch_metric_alarm" "high_error_rate" {
  alarm_name          = "${var.project_name}-high-5xx-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "HTTP5xxErrorCount"
  namespace           = "DevOps/Application"
  period              = 300
  statistic           = "Sum"
  threshold           = 5
  alarm_description   = "Triggered when application logs report more than 5 server errors in 5 minutes."
  treat_missing_data  = "notBreaching"

  tags = {
    Severity = "High"
  }
}

# 6. CloudWatch Alarm: High API Gateway 5xx Errors
resource "aws_cloudwatch_metric_alarm" "api_gateway_5xx" {
  alarm_name          = "${var.project_name}-api-gateway-5xx"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "5xx"
  namespace           = "AWS/ApiGateway"
  period              = 300
  statistic           = "Sum"
  threshold           = 10
  alarm_description   = "Triggered when HTTP API Gateway observes high 5xx error rates."
  treat_missing_data  = "notBreaching"

  dimensions = {
    ApiId = aws_apigatewayv2_api.http_api.id
  }
}

# 7. CloudWatch Automated Dashboard
resource "aws_cloudwatch_dashboard" "main_dashboard" {
  dashboard_name = "${var.project_name}-observability-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          metrics = [
            ["AWS/EC2", "CPUUtilization", "InstanceId", aws_instance.app_server.id],
            ["CWAgent", "mem_used_percent", "InstanceId", aws_instance.app_server.id]
          ]
          view    = "timeSeries"
          stacked = false
          region  = var.aws_region
          title   = "EC2 System Metrics: CPU & Memory (%)"
          period  = 60
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          metrics = [
            ["AWS/ApiGateway", "Count", "ApiId", aws_apigatewayv2_api.http_api.id],
            [".", "4xx", ".", "."],
            [".", "5xx", ".", "."]
          ]
          view    = "timeSeries"
          stacked = false
          region  = var.aws_region
          title   = "API Gateway Traffic & Error Count"
          period  = 60
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          metrics = [
            ["DevOps/Application", "HTTP5xxErrorCount"]
          ]
          view    = "timeSeries"
          stacked = false
          region  = var.aws_region
          title   = "Application Log 5xx Error Spike Rate"
          period  = 60
        }
      },
      {
        type   = "log"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        properties = {
          query  = "SOURCE '${aws_cloudwatch_log_group.app_logs.name}' | fields @timestamp, method, url, statusCode, duration | filter statusCode >= 400 | sort @timestamp desc | limit 20"
          region = var.aws_region
          title  = "Live Application Error Log Feed (CloudWatch Insights)"
          view   = "table"
        }
      }
    ]
  })
}

# -----------------------------------------------------------------------------
# IAM Roles, Profiles, and Least Privilege Policies
# Evaluates cloud security: EC2 uses IAM Roles instead of hardcoded AWS keys.
# Permissions are tightly scoped to only the required S3 bucket and CloudWatch logs/metrics.
# -----------------------------------------------------------------------------

# 1. Trust policy allowing EC2 instances to assume this role
data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "ec2_app_role" {
  name               = "${var.project_name}-ec2-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json

  tags = {
    Name = "${var.project_name}-ec2-iam-role"
  }
}

# 2. Least Privilege Policy Document for S3 & CloudWatch
data "aws_iam_policy_document" "ec2_least_privilege" {
  # S3 Least Privilege: Strictly scoped to the specific bucket created in Terraform
  statement {
    sid    = "S3BucketAccess"
    effect = "Allow"
    actions = [
      "s3:ListBucket",
      "s3:GetBucketLocation"
    ]
    resources = [aws_s3_bucket.app_storage.arn]
  }

  statement {
    sid    = "S3ObjectAccess"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]
    resources = ["${aws_s3_bucket.app_storage.arn}/*"]
  }

  # CloudWatch Least Privilege: Enable logging and custom metric publishing
  statement {
    sid    = "CloudWatchMetricsAndLogs"
    effect = "Allow"
    actions = [
      "cloudwatch:PutMetricData",
      "ec2:DescribeTags",
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams"
    ]
    resources = ["*"] # CloudWatch agent requires wildcard on logs/metrics creation
  }

  # SSM Session Manager access for secure shell without opening port 22 to public
  statement {
    sid    = "SSMSessionManager"
    effect = "Allow"
    actions = [
      "ssm:UpdateInstanceInformation",
      "ssmmessages:CreateControlChannel",
      "ssmmessages:CreateDataChannel",
      "ssmmessages:OpenControlChannel",
      "ssmmessages:OpenDataChannel"
    ]
    resources = ["*"]
  }
}

# 3. Attach Policy to Role
resource "aws_iam_role_policy" "ec2_policy" {
  name   = "${var.project_name}-least-privilege-policy"
  role   = aws_iam_role.ec2_app_role.id
  policy = data.aws_iam_policy_document.ec2_least_privilege.json
}

# 4. Instance Profile for EC2 attachment
resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.project_name}-instance-profile"
  role = aws_iam_role.ec2_app_role.name
}

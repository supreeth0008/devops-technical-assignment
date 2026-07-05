# Production Deployment Guide: AWS Free-Tier Infrastructure

**Author:** DevOps Engineering Team  
**Experience Level:** 1–2 Years DevOps Technical Assignment  
**Target Platform:** Amazon Web Services (AWS) Free Tier  

---

## 1. Overview & Architectural Trade-offs

This guide covers the step-by-step deployment of our production-like Node.js Express application and its AWS Free Tier infrastructure. 

When designing for AWS Free Tier ($0.00 cost limit), we made several deliberate architectural trade-offs compared to an enterprise budget deployment:
1. **Network Placement (Public vs. Private Subnets):** In a high-budget enterprise setup, application servers sit in Private Subnets behind an Application Load Balancer (ALB) and NAT Gateway. However, an AWS NAT Gateway costs ~$32/month and an ALB costs ~$16/month—both violating Free Tier constraints. To achieve $0.00 cost while maintaining security, we deploy our EC2 instance (`t3.micro`) in a Public Subnet with strict Security Group firewall rules (blocking all ingress except port 80/443 for Nginx and port 22 restricted to administrative CIDR).
2. **Ingress Layer (HTTP API Gateway v2):** Instead of a REST API Gateway or ALB, we use Amazon HTTP API Gateway (v2). HTTP APIs are up to 71% cheaper and deliver lower latency than REST APIs while providing native CORS and throttling protection.
3. **IAM Least Privilege:** We avoid hardcoded AWS access keys entirely. The EC2 instance assumes an IAM Instance Profile (`ec2-role`) with permissions tightly scoped exclusively to our specific S3 bucket (`s3:PutObject`, `s3:GetObject`, `s3:ListBucket`) and CloudWatch metrics/log streaming.

---

## 2. Prerequisites

Before starting the deployment, ensure you have the following installed on your local control workstation:
* **Terraform** (`v1.5.0` or higher) - [Installation Guide](https://developer.hashicorp.com/terraform/tutorials/aws-get-started/install-cli)
* **AWS CLI** (`v2.x`) configured with an IAM user having PowerUser or Administrator access - [AWS CLI Setup](https://docs.aws.amazon.com/cli/latest/userguide/cli-chap-getting-started.html)
* **Node.js** (`v20.x` LTS) and **NPM** (for local application testing)
* **Git** for version control and CI/CD workflow triggers

Verify your AWS CLI configuration:
```bash
aws sts get-caller-identity
aws configure get region
# Ensure region defaults to us-east-1 for widest Free Tier availability
```

---

## 3. Phase 1: Infrastructure Provisioning (Terraform)

Our infrastructure is defined as code using Terraform to ensure idempotent, repeatable deployments.

### Step 1: Initialize the Working Directory
Navigate to the terraform directory and initialize provider plugins:
```bash
cd terraform
terraform init
```

### Step 2: Review and Customize Variables
Check `variables.tf`. By default, the deployment uses `us-east-1` and `t3.micro`. 
> **Security Note:** In `variables.tf`, change `allowed_ssh_cidr` from `"0.0.0.0/0"` to your specific workstation IP (e.g., `"203.0.113.10/32"`) to enforce network least privilege.

### Step 3: Execute Terraform Dry-Run (Plan)
Generate an execution plan to verify AWS resources before creation:
```bash
terraform plan -out=tfplan
```
You should see approximately **18 to 20 resources** scheduled for creation, including:
* VPC, Internet Gateway, 2 Public Subnets, Route Tables
* Security Group with strict ingress/egress rules
* IAM Role, Least-Privilege Policy, and Instance Profile
* Amazon S3 Bucket with Server-Side Encryption (AES256) and Public Access Block
* Amazon EC2 Instance with automated `cloud-init` User Data provisioning
* Amazon HTTP API Gateway v2 and routing integrations
* Amazon CloudWatch Log Groups, Metric Filters, Alarms, and Observability Dashboard

### Step 4: Apply Configuration
Apply the infrastructure deployment:
```bash
terraform apply tfplan
```
*Note: Provisioning takes approximately 2–3 minutes. The EC2 `cloud-init` script will install Node.js v20, Nginx, and the CloudWatch Agent automatically.*

When complete, note the Terraform outputs printed to your console:
```text
api_gateway_url = "https://a1b2c3d4e5.execute-api.us-east-1.amazonaws.com/"
app_url_direct  = "http://54.200.10.20/"
ec2_public_ip   = "54.200.10.20"
s3_bucket_name  = "devops-freetier-prod-assets-1a2b3c4d"
```

---

## 4. Phase 2: Verifying Application & Cloud-Init Bootstrap

The EC2 instance executes `/opt/app/index.js` under a systemd service (`cloud-api.service`) behind an Nginx reverse proxy listening on Port 80.

### Step 1: Test Direct Health Check Endpoint
Wait 3 minutes after Terraform completion for OS packaging to finish, then curl the endpoint:
```bash
curl -i http://<EC2_PUBLIC_IP>/health
```
**Expected Response:**
```json
HTTP/1.1 200 OK
Content-Type: application/json

{
  "status": "healthy",
  "timestamp": "2026-07-05T17:15:00.000Z",
  "uptime": 142.51,
  "memoryUsage": { "rss": 73400320, "heapTotal": 31178752, "heapUsed": 11500000 },
  "version": "1.0.0"
}
```

### Step 2: Verify API Gateway Routing
Test the same health endpoint via HTTP API Gateway:
```bash
curl -i https://<API_GATEWAY_URL>/health
```

### Step 3: Verify S3 Least-Privilege Integration
Test generating a presigned URL via the API:
```bash
curl -X POST http://<EC2_PUBLIC_IP>/api/s3/presigned-url \
  -H "Content-Type: application/json" \
  -d '{"fileName": "backup-2026.tar.gz", "fileType": "application/gzip"}'
```
Because the EC2 instance assumes our least-privilege IAM Role, it generates an encrypted AWS presigned URL without requiring local `.env` credentials!

---

## 5. Phase 3: CI/CD Pipeline Setup (GitHub Actions)

We use GitHub Actions for automated linting, unit testing, Terraform validation, and zero-downtime deployment to EC2 via **AWS Systems Manager (SSM)**.

### Why AWS Systems Manager (SSM) instead of SSH Deployments?
Most junior implementations open SSH Port 22 to `0.0.0.0/0` so GitHub Actions runner IPs can SSH into the server. This is a major security vulnerability. Instead, our pipeline (`.github/workflows/deploy.yml`) uses `aws ssm send-command` over encrypted AWS API endpoints. Zero public SSH access is required!

### Setup Steps:
1. Push this repository to a GitHub account.
2. Navigate to your Repository **Settings > Secrets and variables > Actions**.
3. Create two Repository Secrets:
   * `AWS_ACCESS_KEY_ID`: IAM user access key with Systems Manager and EC2 read permissions.
   * `AWS_SECRET_ACCESS_KEY`: Corresponding secret access key.
4. Any push or pull request to the `main` branch will automatically trigger:
   * **Job 1 (Build & Test):** Runs `npm test` using Jest and checks dependency vulnerability audits.
   * **Job 2 (Terraform Validate):** Checks formatting and HashiCorp syntax validation.
   * **Job 3 (Deploy to EC2):** Connects via AWS SSM, installs production dependencies, and restarts `cloud-api.service`.

---

## 6. Phase 4: Observability, Dashboards & Alarms

Our Terraform deployment automatically provisions complete cloud observability.

### 1. CloudWatch Log Streams
Structured JSON logs generated by Winston are streamed automatically by the Amazon CloudWatch Agent:
* Application Logs: `/aws/ec2/devops-freetier-prod/app-logs`
* Nginx Access Logs: `/aws/ec2/devops-freetier-prod/nginx-access`

### 2. Live CloudWatch Dashboard
Navigate to **AWS Console > CloudWatch > Dashboards > `devops-freetier-prod-observability-dashboard`**.
This automated dashboard displays:
* EC2 System CPU & Memory Utilization (%)
* HTTP API Gateway Total Traffic, 4xx, and 5xx Error Counts
* Application 5xx Error Spike Rate (via Log Metric Filters)
* Live Application Error Log Feed via CloudWatch Logs Insights

### 3. CloudWatch Alarms & Stress Testing
We configured two critical Alarms:
* `devops-freetier-prod-high-cpu-alarm`: Triggers when CPU Utilization $\ge$ 80% for 2 minutes.
* `devops-freetier-prod-high-5xx-errors`: Triggers when server errors exceed 5 in 5 minutes.

**How to test the High CPU Alarm:**
Run the following stress test against the API to simulate computation spike:
```bash
# Trigger 50 concurrent CPU stress requests
for i in {1..50}; do curl -s "http://<EC2_PUBLIC_IP>/api/load-test?iterations=500000" & done
```
Within 2 minutes, check your CloudWatch Console: the CPU Alarm state will transition from `OK` to `IN_ALARM`.

---

## 7. Phase 5: Running Load Tests & Benchmarks

We have provided three load testing implementations in the `/load-testing` directory:
1. **Python Multi-Threaded Benchmarker (`run_load_test.py`)** - Generates matplotlib graphs automatically.
2. **k6 Script (`k6-script.js`)** - Standard virtual user ramping test.
3. **Locust Script (`locustfile.py`)** - Behavior-driven user journey simulation.

### Executing the Standalone Benchmark & Graph Generator:
```bash
cd load-testing
export TARGET_URL="http://<EC2_PUBLIC_IP>"
export TEST_DURATION="30"
export CONCURRENT_THREADS="20"

python3 run_load_test.py
```
This script hits `/`, `/health`, `/api/products`, `/api/s3/presigned-url`, and `/api/load-test`, capturing latency percentiles (p50, p90, p95, p99) and generating 4 publication-quality graphs in the `/assets` directory:
* `latency_distribution.png`
* `throughput_rps.png`
* `endpoint_performance.png`
* `resource_usage.png`

---

## 8. Clean Up & Teardown ($0.00 Cost Maintenance)

To prevent accidental AWS Free Tier overages after grading is completed, destroy all provisioned infrastructure:

```bash
cd terraform
terraform destroy -auto-approve
```
*Note: We configured `force_destroy = true` on the S3 bucket in `s3.tf` so Terraform cleanly deletes the bucket even if backup logs or test files were uploaded during evaluation.*

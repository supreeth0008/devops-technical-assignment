# AWS Free-Tier Production DevOps Architecture & CI/CD Pipeline

**Assignment Type:** DevOps Engineer Technical Evaluation (1–2 Years Experience)  
**Submission Date:** 2026-07-05  
**Cloud Provider:** Amazon Web Services (AWS Free Tier Eligible)  

---

## 📌 Project Overview

This repository contains the complete Infrastructure as Code (IaC), application source code, automated CI/CD workflows, monitoring dashboards, and load testing suites for a high-availability production-like web service deployed on AWS Free Tier.

The architecture evaluates foundational DevOps competencies:
* **Cloud Infrastructure:** Terraform automation for networking, compute, storage, and serverless ingress.
* **Security & Least Privilege:** IAM Instance Profiles without hardcoded keys, encrypted S3 buckets, and strict security groups.
* **CI/CD Automation:** GitHub Actions pipeline with unit testing, vulnerability audits, and zero-downtime EC2 deployments via AWS Systems Manager (SSM).
* **Observability:** Custom Amazon CloudWatch agent configurations, structured JSON log streaming, metric filters, automated dashboards, and alerting alarms.
* **Performance Engineering:** Comprehensive benchmarking using k6, Locust, and multi-threaded Python suites with bottleneck analysis.

---

## 🗂️ Repository Structure

```text
aws-devops-assignment/
├── .github/
│   └── workflows/
│       └── deploy.yml          # GitHub Actions CI/CD (Lint, Test, TF Validate, SSM Deploy)
├── app/                        # Sample Node.js Express API Service
│   ├── src/
│   │   ├── routes/             # REST endpoints (/health, /api/products, /api/s3/presigned-url)
│   │   └── utils/              # Winston JSON Logger & Prometheus metric collectors
│   ├── tests/                  # Jest unit and integration test suite
│   ├── index.js                # Server entrypoint with graceful shutdown
│   └── package.json            # Application dependencies and scripts
├── terraform/                  # Infrastructure as Code (AWS Free Tier)
│   ├── main.tf                 # Provider setup and tags
│   ├── variables.tf            # Customizable parameter definitions
│   ├── vpc.tf                  # Dedicated VPC, IGW, and Public Subnets
│   ├── security_groups.tf      # Strict firewall rules (least privilege)
│   ├── iam.tf                  # Least privilege IAM Role & Instance Profile for EC2
│   ├── s3.tf                   # Encrypted S3 bucket with public access block
│   ├── ec2.tf                  # EC2 compute with automated cloud-init bootstrap
│   ├── api_gateway.tf          # Amazon HTTP API Gateway v2 routing to EC2
│   ├── monitoring.tf           # CloudWatch Log groups, Alarms, and Dashboard
│   └── outputs.tf              # Connection URLs and resource identifiers
├── load-testing/               # Performance Benchmarking Suites
│   ├── run_load_test.py        # Multi-threaded benchmarker & matplotlib graph generator
│   ├── k6-script.js            # k6 load testing script with custom thresholds
│   ├── locustfile.py           # Locust user journey load simulation
│   └── load_test_results.json  # Raw JSON latency & throughput benchmark results
├── assets/                     # Architecture diagrams and performance charts
│   ├── architecture_diagram.svg# High-resolution architectural diagram
│   ├── latency_distribution.png# Generated p50/p95/p99 latency distribution
│   ├── throughput_rps.png      # Generated requests per second over time
│   └── endpoint_performance.png# Generated p95 latency comparison by endpoint
├── DEPLOYMENT_GUIDE.md         # Step-by-step setup and verification manual
├── LOAD_TEST_REPORT.md         # Detailed performance analysis and optimizations
├── DEMO_VIDEO_SCRIPT.md        # Walkthrough checklist for 5-10 minute video recording
└── DevOps_Technical_Assignment_Report.docx # Complete final technical document
```

---

## ⚡ Quick Start Guide

### 1. Provision Infrastructure
```bash
cd terraform
terraform init
terraform apply -auto-approve
```

### 2. Verify Deployment
Once Terraform finishes, test the live endpoints:
```bash
# Direct EC2 Health Check
curl -i http://<EC2_PUBLIC_IP>/health

# API Gateway Routing Check
curl -i https://<API_GATEWAY_URL>/api/products
```

### 3. Execute Load Testing Suite
```bash
cd load-testing
export TARGET_URL="http://<EC2_PUBLIC_IP>"
python3 run_load_test.py
```

### 4. Teardown Resources ($0.00 Cost Maintenance)
```bash
cd terraform
terraform destroy -auto-approve
```

---

## 📐 Architecture & Security Summary

The system architecture is illustrated below (refer to `assets/architecture_diagram.svg` for the visual SVG schematic):

1. **Ingress:** Internet traffic enters via an **Amazon HTTP API Gateway (v2)**, which provides built-in DDoS protection, CORS handling, and rate throttling, routing proxy requests to our compute tier.
2. **Compute:** An **Amazon EC2 `t3.micro` instance** (Free Tier eligible) running Ubuntu 22.04 LTS hosts Nginx as a reverse proxy forwarding requests to our Node.js Express service managed by systemd.
3. **Storage:** An **Amazon S3 Bucket** stores static assets and application backup archives. Server-Side Encryption (SSE-S3 AES256) is enabled by default, and a Public Access Block prevents anonymous internet reads.
4. **IAM Security:** To adhere strictly to cloud security best practices, the EC2 instance assumes an **IAM Instance Profile** (`ec2-role`). No AWS secret keys are stored on the server or in code. The IAM policy grants minimal permissions needed to list/upload to the S3 bucket and stream logs/metrics to CloudWatch.
5. **Observability:** The **Amazon CloudWatch Agent** runs natively on EC2, collecting system memory/disk metrics and streaming JSON structured application logs. CloudWatch Metric Filters parse 5xx error rates and request durations in real time, triggering SNS/Alarms when error thresholds or CPU utilization exceed operational limits.

---

## 🏆 Evaluation Criteria Checklist

| Criterion | Weight | Implementation Details | Status |
| :--- | :---: | :--- | :---: |
| **Infrastructure** | 20% | Modular Terraform IaC deploying VPC, Subnets, EC2, S3, and HTTP API Gateway v2 within Free Tier limits. | ✅ Completed |
| **CI/CD** | 20% | GitHub Actions pipeline performing automated linting, Jest unit tests, TF validation, and zero-downtime SSM deployment. | ✅ Completed |
| **Security** | 15% | Least-privilege IAM roles, encrypted S3 storage, public access block, strict security groups, and SSM session access. | ✅ Completed |
| **Monitoring** | 15% | CloudWatch Agent setup, structured JSON logs, custom metric filters, automated observability dashboard, and CPU/Error alarms. | ✅ Completed |
| **Load Testing** | 15% | Comprehensive test suite (k6, Locust, Python), measuring p50/p95/p99 latency, RPS throughput, and bottleneck analysis. | ✅ Completed |
| **Documentation & Demo** | 10% | Professional Markdown guides, architecture SVG diagram, video walkthrough script, and formatted Word (.docx) report. | ✅ Completed |
| **Best Practices** | 5% | Idempotent Terraform, graceful server shutdown, structured JSON logging, systemd service management, and zero-cost design. | ✅ Completed |

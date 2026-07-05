# 5–10 Minute Demo Video Walkthrough & Script

**Target Duration:** 6 to 8 Minutes  
**Recommended Recording Tools:** Loom, OBS Studio, Zoom Screen Share, or QuickTime  
**Objective:** Clearly demonstrate AWS infrastructure provisioning, CI/CD automation, security best practices, live observability, and load testing results without hesitation.

---

## 🎬 Pre-Recording Checklist (Prepare 5 Minutes Before Recording)

1. **Terminal Setup:** Open two terminal windows side-by-side or tabs:
   * **Tab 1 (Control Workstation):** In `/home/user/aws-devops-assignment` ready to run git, curl, and python load tests.
   * **Tab 2 (Terraform / Logs):** Ready to show `terraform output` or tail logs.
2. **Browser Tabs Open in AWS Management Console:**
   * **Tab 1: EC2 Dashboard** (Showing `devops-freetier-prod-web-server` running, `t3.micro`).
   * **Tab 2: S3 Management Console** (Showing bucket with Server-Side Encryption and Public Access Block enabled).
   * **Tab 3: IAM Management Console** (Showing `devops-freetier-prod-ec2-role` with least privilege permissions).
   * **Tab 4: CloudWatch Console** (Showing Log Groups and the live automated Dashboard).
   * **Tab 5: GitHub Repository** (Showing the Actions tab and our `.github/workflows/deploy.yml` pipeline).
3. **Local Files Ready:** Have `assets/architecture_diagram.svg` and `assets/latency_distribution.png` open in an image viewer or browser.

---

## 📹 Video Walkthrough Script & Scene Breakdown

### Scene 1: Introduction & Architecture Overview (0:00 – 1:30)
* **Visual:** Open `README.md` or display `assets/architecture_diagram.svg` on screen.
* **What to Say:**
  > "Hello! Today I am presenting my technical implementation for the DevOps Engineer evaluation. The objective of this project was to design, deploy, secure, monitor, and load test a production-grade application on AWS, adhering strictly to the AWS Free Tier zero-cost limit.
  > 
  > Looking at our architecture diagram, traffic enters from the internet through an Amazon HTTP API Gateway v2. Why HTTP API instead of REST API? HTTP APIs are up to 71% cheaper and offer significantly lower latency while providing native throttling and CORS protection. 
  > 
  > The gateway routes traffic to our compute tier: an AWS Free Tier `t3.micro` instance running Ubuntu 22.04 LTS. On the instance, Nginx acts as a reverse proxy forwarding requests to a Node.js Express API managed by systemd for zero-downtime restarts. For storage and backups, we utilize Amazon S3 with AES256 server-side encryption and strict public access blocks. Finally, observability is handled by the Amazon CloudWatch Agent running natively on EC2, streaming structured JSON logs and custom system metrics."

### Scene 2: Infrastructure as Code & Least Privilege Security (1:30 – 3:30)
* **Visual:** Switch to your code editor showing `terraform/main.tf`, `iam.tf`, and `security_groups.tf`. Then switch to AWS Console tabs (EC2 and IAM).
* **What to Say:**
  > "All infrastructure is provisioned modularly using Terraform. Let's look at how we implemented security and least privilege. 
  > 
  > In `security_groups.tf`, our firewall rules strictly restrict ingress: HTTP and HTTPS are open for web traffic, but SSH port 22 is restricted to administrative CIDRs. 
  > 
  > More importantly, if we look at `iam.tf`, you will notice there are zero hardcoded AWS access keys or secrets in our application code or environment variables. Instead, our EC2 instance assumes an IAM Instance Profile. Notice our least-privilege policy document: the instance is granted explicit access *only* to `s3:GetObject`, `PutObject`, and `ListBucket` on our specific Terraform-created S3 bucket, along with permissions to publish metrics and logs to CloudWatch. This prevents lateral movement if the application server is ever compromised."

### Scene 3: Live Application Demo & CI/CD Pipeline (3:30 – 5:30)
* **Visual:** Switch to Terminal Tab 1 and execute curl commands against the live server. Then switch to browser showing GitHub Actions workflow.
* **What to Say:**
  > "Let's verify the live application. I will curl our health check endpoint directly through our API Gateway URL..."
  * *(Run command in terminal)*: `curl -s https://<API_GATEWAY_URL>/health | jq .`
  > "...and as you can see, the service responds with HTTP 200, returning our JSON payload with uptime and memory usage. Next, let's test our S3 integration by requesting a secure presigned upload URL..."
  * *(Run command in terminal)*: `curl -s -X POST http://<EC2_PUBLIC_IP>/api/s3/presigned-url -H "Content-Type: application/json" -d '{"fileName": "demo.tar.gz", "fileType": "application/gzip"}' | jq .`
  > "...and our API successfully interacts with AWS S3 using its IAM role to generate a temporary signed upload token!
  > 
  > Now, let's look at our automated CI/CD pipeline. In GitHub Actions, any push or pull request to `main` triggers our three-stage workflow defined in `.github/workflows/deploy.yml`. Stage 1 installs dependencies and runs automated unit and integration tests using Jest. Stage 2 performs Terraform formatting and syntax validation. Stage 3 connects to our production EC2 instance and deploys code. Notice a key DevOps improvement here: instead of opening SSH Port 22 to GitHub Action runner IPs, our deployment job uses **AWS Systems Manager (SSM) SendCommand** over encrypted AWS APIs. This allows zero-downtime automated deployments without exposing SSH to the public internet."

### Scene 4: CloudWatch Monitoring, Dashboards & Alarms (5:30 – 7:00)
* **Visual:** Switch to AWS Management Console -> CloudWatch -> Dashboards -> `devops-freetier-prod-observability-dashboard`. Then show Alarms tab.
* **What to Say:**
  > "Now let's examine our observability stack in Amazon CloudWatch. Our Terraform deployment automatically built this custom dashboard. On the top left, we track real-time EC2 CPU and Memory utilization streamed every 60 seconds by our CloudWatch Agent. On the top right, we monitor API Gateway traffic volume and HTTP error distributions.
  > 
  > At the bottom, we have our application log stream. Because our Node.js app uses the Winston logger to format logs as structured JSON, CloudWatch Logs Insights can query and extract custom fields like request duration, HTTP methods, and status codes. We configured metric filters to capture 5xx server errors and latency spikes.
  > 
  > We also configured two automated critical Alarms: a High CPU Utilization alarm triggering at 80% CPU over 2 minutes, and an Application 5xx Error alarm triggering if more than 5 server errors occur within 5 minutes."

### Scene 5: Load Testing Benchmarks & Bottleneck Analysis (7:00 – 8:30)
* **Visual:** Show terminal executing `python3 run_load_test.py`, then open the generated graphs (`assets/latency_distribution.png` and `assets/throughput_rps.png`).
* **What to Say:**
  > "Finally, let's evaluate system performance under load. We implemented benchmarking scripts using Python, k6, and Locust. Let's look at our benchmark results: over a 30-second multi-threaded test, our Free Tier instance handled over 12,400 requests, averaging **829 requests per second** with a **0.0% error rate**. 
  > 
  > Looking at our latency distribution graph, our median response time (p50) was just **1.43 ms**, and our 95th percentile (p95) latency was **3.79 ms**—well below industry standard thresholds.
  > 
  > During our stress testing analysis against CPU-heavy endpoints, we identified two primary bottlenecks: Node.js single-threaded event loop blocking under heavy mathematical computation, and AWS Free Tier CPU credit depletion on burstable `t3.micro` instances. In our final engineering report, we detailed comprehensive remediation strategies, including implementing PM2 cluster mode across CPU cores, offloading CPU tasks to AWS Lambda via SQS queues, and enabling micro-caching at the Nginx and API Gateway layers.
  > 
  > This concludes the demonstration of our AWS Free-Tier DevOps architecture. Thank you for your time and consideration!"

---

## 💡 Quick Tips for a Flawless Recording
* **Speak confidently and steadily:** Don't rush through the technical terms. Let the visual diagrams stay on screen long enough for the viewer to read them.
* **Hide sensitive data:** Make sure no personal AWS keys or account numbers are displayed prominently if recording from a shared environment.
* **Keep it under 10 minutes:** The evaluation instructions specify a 5–10 minute limit. Following the script above will naturally land you right around 7 to 8 minutes!

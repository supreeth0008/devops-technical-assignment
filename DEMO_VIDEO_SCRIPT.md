# 5-Minute Demo Video Walkthrough Script (No Typing Required)

Target Duration: 4.5 to 5 Minutes
Style: Conversational, professional, with authentic engineer wit (zero AI cliches, zero emojis)

---

## Browser Setup Before Recording

Arrange your browser with exactly these 4 tabs open from left to right:
* Tab 1: GitHub Repository (https://github.com/supreeth0008/devops-technical-assignment)
* Tab 2: AWS EC2 Management Console (showing your running devops-freetier-prod-web-server instance)
* Tab 3: AWS IAM Console (showing devops-freetier-prod-ec2-role)
* Tab 4: CloudWatch Dashboard (showing your 4 monitoring graphs)

---

## The Walkthrough Script (Read directly from your phone)

### Scene 1: Tab 1 -- GitHub Repository (0:00 - 1:10)

[Action]: Sit on your main GitHub repo page. Scroll down slowly so they see the folders (app, terraform, load-testing) and your clean README.

"Hey everyone. Today I'm walking through my technical assignment for the DevOps Engineer role. The mission was to design, deploy, secure, monitor, and load test a production-grade web application on AWS.

The assignment came with one golden rule: stay 100% within the AWS Free Tier. And as anyone who works in cloud engineering knows, nothing wakes you up in a cold sweat faster than an unexpected AWS billing alert at 3 AM. So I took the zero-dollar budget very seriously.

Here in my Git repository, you can see our engineering layout. The infrastructure is written modularly in HashiCorp Terraform. We also built a custom Node.js Express API, performance benchmarking suites in Python, k6, and Locust, and a three-stage GitHub Actions CI/CD pipeline.

Let's jump over to the AWS console and see how this actually runs in the wild."

---

### Scene 2: Tab 2 -- AWS EC2 & Cost-Saving Architecture (1:10 - 2:20)

[Action]: Click Tab 2 (AWS EC2 Console). Point your mouse at your instance name (devops-freetier-prod-web-server) and highlight where it says t3.micro and Running.

"Here in the EC2 dashboard, our application is powered by a t3.micro instance running Ubuntu 22.04 LTS.

If you look at the architecture, you might wonder why our server is sitting in a public subnet instead of hiding neatly behind a NAT Gateway and an Application Load Balancer. Well, in AWS, a single NAT Gateway costs about thirty-two dollars a month just to sit there. Charging thirty-two bucks for basic routing is essentially charging rent for virtual oxygen.

To keep our budget at a crisp zero dollars without compromising on network security, we deployed our instance with strict Security Group firewall rules that block everything except HTTP and HTTPS web traffic. On the Linux box itself, Nginx acts as a reverse proxy forwarding requests to our Express API, managed by systemd for automatic restarts if the app ever crashes.

For ingress, we used Amazon HTTP API Gateway v2 instead of a traditional REST API. Why? Because HTTP APIs are up to 71% cheaper and deliver significantly lower latency."

---

### Scene 3: Tab 3 -- IAM Security & No-SSH Deployments (2:20 - 3:30)

[Action]: Click Tab 3 (AWS IAM Console). Point your mouse at devops-freetier-prod-ec2-role. If you want, click it to show the least-privilege policy.

"A major focus of this evaluation is cloud security and least privilege. Notice what you will never find in this repository: hardcoded AWS access keys or secrets in environment variables.

We all know at least one developer who accidentally pushed their root AWS keys to a public GitHub repo and had three thousand crypto-mining bots spin up in Sao Paulo before lunch. To make sure that never happens here, our server assumes an IAM Instance Profile. Our custom IAM policy explicitly restricts the server to only read and write to our single Terraform-created S3 backup bucket, and to push CloudWatch metrics.

Notice how we handled CI/CD deployments as well. We did not open SSH Port 22 to 0.0.0.0/0 so GitHub Actions could SSH in. Opening port 22 to the whole internet is basically putting a 'Free Bitcoin Here' sign on your Linux box. Instead, our GitHub Actions workflow deploys code via AWS Systems Manager SendCommand over encrypted AWS API endpoints. No open SSH ports, nobody brute-forcing our server."

---

### Scene 4: Tab 4 -- CloudWatch Observability & Alarms (3:30 - 4:20)

[Action]: Click Tab 4 (CloudWatch Dashboard). Point your mouse at the CPU utilization line on the top-left chart. Then click Alarms -> All alarms on the left menu to show the green OK status.

"Next up is observability. Our Terraform code automatically builds this custom CloudWatch dashboard. On the top left, the CloudWatch Agent streams real-time CPU and memory metrics from our server.

Because our Node.js app uses the Winston logger to format logs as structured JSON, CloudWatch Logs Insights can easily parse fields like HTTP methods, URLs, and request latency. We set up custom log metric filters that automatically catch 5xx server errors and track response times.

If you look at our Alarms tab, we configured automated guardrails: a High CPU Utilization alarm that fires if CPU hits 80% for two consecutive minutes, and an error rate alarm if server errors spike. Right now, everything is operating cleanly in an OK state."

---

### Scene 5: Conclusion & Benchmarks (4:20 - 5:00)

[Action]: Stay on the CloudWatch screen or switch back to Tab 1 (GitHub) to wrap up.

"Finally, we stress-tested the architecture using custom multi-threaded Python scripts, k6, and Locust.

Under steady-state concurrent traffic, our Free Tier instance handled over 12,400 requests, averaging 829 requests per second with a 0.0% error rate and a median response time of just 1.43 milliseconds.

Of course, when we intentionally hammered our computational stress test endpoint, Node.js did what Node.js loves to do when you feed it heavy math on a single thread -- it locked the main event loop and questioned its life choices. In our technical report, we detailed real production upgrades for scaling beyond Free Tier, including PM2 cluster mode across CPU cores, offloading heavy calculation to Lambda via SQS queues, and Nginx micro-caching.

That wraps up the architectural walkthrough! Now, if you'll excuse me, I'm going to run terraform destroy before AWS decides to charge me for breathing. Thank you for watching!"

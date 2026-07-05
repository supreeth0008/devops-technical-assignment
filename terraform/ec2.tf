# -----------------------------------------------------------------------------
# EC2 Compute Infrastructure & Automated Cloud-Init Provisioning
# Launches an AWS Free Tier eligible instance running Ubuntu 22.04 LTS.
# -----------------------------------------------------------------------------

# Fetch the latest official Ubuntu 22.04 LTS AMI
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical official AWS account ID

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "app_server" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type # t3.micro (Free tier eligible)
  subnet_id              = aws_subnet.public[0].id
  vpc_security_group_ids = [aws_security_group.ec2_app_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name

  # Enable detailed monitoring (optional, standard 5-minute is free tier default, detailed is 1-minute)
  monitoring = false # Keep false to stay 100% within AWS Free Tier limits

  root_block_device {
    volume_type           = "gp3"
    volume_size           = 20 # 30 GB total EBS storage is free tier eligible
    delete_on_termination = true
    encrypted             = true
  }

  user_data = <<-EOF
              #!/bin/bash
              set -ex

              # 1. Update OS & install essential DevOps tools
              export DEBIAN_FRONTEND=noninteractive
              apt-get update -y
              apt-get upgrade -y
              apt-get install -y curl wget git nginx jq unzip

              # 2. Install Node.js v20 LTS
              curl -fsSL https://deb.nodesource.com/setup_20.x | bash -
              apt-get install -y nodejs

              # 3. Install Amazon CloudWatch Agent for monitoring & log streaming
              wget https://s3.amazonaws.com/amazoncloudwatch-agent/ubuntu/amd64/latest/amazon-cloudwatch-agent.deb -O /tmp/amazon-cloudwatch-agent.deb
              dpkg -i -E /tmp/amazon-cloudwatch-agent.deb

              # 4. Configure CloudWatch Agent JSON
              mkdir -p /opt/aws/amazon-cloudwatch-agent/etc/
              cat << 'CW_EOF' > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json
              {
                "agent": {
                  "metrics_collection_interval": 60,
                  "run_as_user": "root"
                },
                "logs": {
                  "logs_collected": {
                    "files": {
                      "collect_list": [
                        {
                          "file_path": "/var/log/app/api.log",
                          "log_group_name": "/aws/ec2/${var.project_name}/app-logs",
                          "log_stream_name": "{instance_id}",
                          "timestamp_format": "%Y-%m-%dT%H:%M:%S.%fZ"
                        },
                        {
                          "file_path": "/var/log/nginx/access.log",
                          "log_group_name": "/aws/ec2/${var.project_name}/nginx-access",
                          "log_stream_name": "{instance_id}"
                        }
                      ]
                    }
                  }
                },
                "metrics": {
                  "append_dimensions": {
                    "InstanceId": "\$${aws:InstanceId}",
                    "InstanceType": "\$${aws:InstanceType}"
                  },
                  "metrics_collected": {
                    "cpu": {
                      "measurement": ["cpu_usage_idle", "cpu_usage_user", "cpu_usage_system"],
                      "metrics_collection_interval": 60,
                      "totalcpu": true
                    },
                    "disk": {
                      "measurement": ["used_percent"],
                      "metrics_collection_interval": 60,
                      "resources": ["*"]
                    },
                    "mem": {
                      "measurement": ["mem_used_percent"],
                      "metrics_collection_interval": 60
                    }
                  }
                }
              }
              CW_EOF

              # Start CloudWatch Agent
              /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
                -a fetch-config -m ec2 -s -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

              # 5. Set up Application Directory & Sample Code
              mkdir -p /opt/app /var/log/app
              chown -R ubuntu:ubuntu /opt/app /var/log/app

              # Create application package.json and server files directly if git clone not used
              cat << 'APP_PKG' > /opt/app/package.json
              {
                "name": "cloud-ops-api",
                "version": "1.0.0",
                "main": "index.js",
                "scripts": { "start": "node index.js" },
                "dependencies": {
                  "express": "^4.18.2",
                  "winston": "^3.11.0",
                  "prom-client": "^15.1.0",
                  "dotenv": "^16.4.1",
                  "cors": "^2.8.5",
                  "@aws-sdk/client-s3": "^3.500.0",
                  "@aws-sdk/s3-request-presigner": "^3.500.0"
                }
              }
              APP_PKG

              # Create environment variables file
              cat << 'ENV_EOF' > /opt/app/.env
              PORT=3000
              NODE_ENV=production
              S3_BUCKET_NAME=${aws_s3_bucket.app_storage.bucket}
              AWS_REGION=${var.aws_region}
              ENV_EOF

              # Copy the actual Node application code (In real production CI/CD, SSM/CodeDeploy or Git clone deploys this)
              # For reliable standalone automated provisioning, we bootstrap a fully functional API:
              mkdir -p /opt/app/src/utils /opt/app/src/routes
              
              cat << 'JS_INDEX' > /opt/app/index.js
              const app = require('./src/app');
              const logger = require('./src/utils/logger');
              const PORT = process.env.PORT || 3000;
              app.listen(PORT, () => logger.info("Server listening on port " + PORT));
              JS_INDEX

              cat << 'JS_LOG' > /opt/app/src/utils/logger.js
              const winston = require('winston');
              module.exports = winston.createLogger({
                level: 'info',
                format: winston.format.combine(winston.format.timestamp(), winston.format.json()),
                transports: [
                  new winston.transports.File({ filename: '/var/log/app/api.log' }),
                  new winston.transports.Console()
                ]
              });
              JS_LOG

              cat << 'JS_METRICS' > /opt/app/src/utils/metrics.js
              const client = require('prom-client');
              const register = new client.Registry();
              client.collectDefaultMetrics({ register });
              const httpRequestsTotal = new client.Counter({ name: 'http_requests_total', help: 'Total requests', labelNames: ['method', 'route', 'status_code'] });
              const httpRequestDurationMicroseconds = new client.Histogram({ name: 'http_request_duration_seconds', help: 'Duration', labelNames: ['method', 'route', 'status_code'] });
              register.registerMetric(httpRequestsTotal);
              register.registerMetric(httpRequestDurationMicroseconds);
              module.exports = { register, httpRequestsTotal, httpRequestDurationMicroseconds };
              JS_METRICS

              cat << 'JS_ROUTES' > /opt/app/src/routes/api.js
              const express = require('express');
              const router = express.Router();
              const { S3Client, ListObjectsV2Command } = require('@aws-sdk/client-s3');
              const s3 = new S3Client({ region: process.env.AWS_REGION || 'us-east-1' });
              router.get('/health', (req, res) => res.json({ status: 'healthy', uptime: process.uptime(), timestamp: new Date() }));
              router.get('/api/products', (req, res) => res.json({ success: true, data: [{ id: 1, name: 'Cloud Monitor Dashboard', price: 99.99 }, { id: 2, name: 'CI/CD Pipeline', price: 149.50 }] }));
              router.get('/api/s3/files', async (req, res) => {
                try {
                  const data = await s3.send(new ListObjectsV2Command({ Bucket: process.env.S3_BUCKET_NAME }));
                  res.json({ success: true, files: data.Contents || [] });
                } catch (e) { res.status(500).json({ error: e.message }); }
              });
              router.get('/api/load-test', (req, res) => {
                let sum = 0; for(let i=0; i<100000; i++) sum += Math.sqrt(i)*Math.sin(i);
                res.json({ success: true, computationResult: sum });
              });
              module.exports = router;
              JS_ROUTES

              cat << 'JS_APP' > /opt/app/src/app.js
              const express = require('express'), cors = require('cors'), dotenv = require('dotenv');
              const { register, httpRequestsTotal, httpRequestDurationMicroseconds } = require('./utils/metrics');
              const apiRoutes = require('./routes/api');
              dotenv.config();
              const app = express();
              app.use(cors()); app.use(express.json());
              app.use((req, res, next) => {
                const end = httpRequestDurationMicroseconds.startTimer();
                res.on('finish', () => {
                  end({ method: req.method, route: req.path, status_code: res.statusCode });
                  httpRequestsTotal.inc({ method: req.method, route: req.path, status_code: res.statusCode });
                });
                next();
              });
              app.get('/', (req, res) => res.json({ service: 'AWS DevOps API', status: 'Running' }));
              app.use('/', apiRoutes);
              app.get('/metrics', async (req, res) => { res.set('Content-Type', register.contentType); res.end(await register.metrics()); });
              module.exports = app;
              JS_APP

              # Install dependencies and fix ownership
              cd /opt/app && npm install
              chown -R ubuntu:ubuntu /opt/app

              # 6. Configure Systemd Service for Auto-Restart & Zero Downtime
              cat << 'SYS_EOF' > /etc/systemd/system/cloud-api.service
              [Unit]
              Description=Cloud DevOps Node.js Express API Service
              After=network.target

              [Service]
              Type=simple
              User=ubuntu
              WorkingDirectory=/opt/app
              ExecStart=/usr/bin/node index.js
              Restart=always
              RestartSec=5
              EnvironmentFile=/opt/app/.env

              [Install]
              WantedBy=multi-user.target
              SYS_EOF

              systemctl daemon-reload
              systemctl enable cloud-api
              systemctl start cloud-api

              # 7. Configure Nginx Reverse Proxy (Port 80 -> Port 3000)
              rm -f /etc/nginx/sites-enabled/default
              cat << 'NGINX_EOF' > /etc/nginx/sites-available/cloud-api
              server {
                  listen 80;
                  server_name _;

                  location / {
                      proxy_pass http://127.0.0.1:3000;
                      proxy_http_version 1.1;
                      proxy_set_header Upgrade \$http_upgrade;
                      proxy_set_header Connection 'upgrade';
                      proxy_set_header Host \$host;
                      proxy_cache_bypass \$http_upgrade;
                      proxy_set_header X-Real-IP \$remote_addr;
                      proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
                  }
              }
              NGINX_EOF

              ln -s /etc/nginx/sites-available/cloud-api /etc/nginx/sites-enabled/
              nginx -t && systemctl restart nginx
              EOF

  tags = {
    Name        = "${var.project_name}-web-server"
    Application = "Express API"
  }
}

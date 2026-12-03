# Cloud Log Monitoring & Alerting System

A small AWS project that watches application logs, detects repeated errors, and alerts an administrator automatically. The whole setup is created with Terraform.

This is a final-year B.Sc. Cloud Computing project built for learning. It monitors a **demo Flask application** that creates sample log events, not a production system.

## What it does

1. A Flask app on EC2 writes INFO, WARNING and ERROR lines to a log file.
2. The CloudWatch agent sends the log file to CloudWatch Logs.
3. A metric filter counts every log line that contains `ERROR`.
4. A CloudWatch alarm triggers when the count reaches **3 or more within 60 seconds**.
5. The alarm publishes to an SNS topic, which emails the administrator and triggers a Lambda function.
6. Lambda saves an incident record (JSON) in an S3 bucket.
7. A CloudWatch dashboard shows the error count and the alarm status.

```
Flask app (EC2) -> log file -> CloudWatch agent -> CloudWatch Logs
      -> Metric Filter (ERROR) -> Alarm (>= 3 errors / 60 s) -> SNS
      -> Email to admin
      -> Lambda -> S3 (incidents/YYYY/MM/DD/*.json)
```

## Real-life idea

On a shopping website, an order is an INFO log, low stock is a WARNING, and a failed payment is an ERROR. One failed payment may be a glitch, but several within a minute point to a real problem. This project shows how a team can be told about it automatically instead of reading logs by hand.

## Tech stack

Python, Flask, Terraform, AWS EC2, CloudWatch Logs, CloudWatch metric filter, CloudWatch alarm, CloudWatch dashboard, SNS, Lambda (Python 3.12), S3, IAM, Systems Manager (instance access without SSH keys).

## Repository structure

```
.
├── provider.tf               # Terraform and AWS provider settings
├── variables.tf              # Input variables
├── main.tf                   # All AWS resources
├── outputs.tf                # App URL, instance id, bucket name
├── user_data.sh              # Server start-up script (installs Flask app + CloudWatch agent)
├── lambda/handler.py         # Lambda function that saves incidents to S3
├── terraform.tfvars.example  # Example values (copy to terraform.tfvars)
└── docs/screenshots/         # Screenshots of the working system
```

## Prerequisites

- An AWS account and the AWS CLI configured (`aws configure`)
- Terraform 1.5 or newer
- An existing VPC and a public subnet (the default VPC works)
- Your public IP address (open https://checkip.amazonaws.com)

## Deploy

```bash
git clone https://github.com/<your-username>/cloud-log-monitoring-alerting-system.git
cd cloud-log-monitoring-alerting-system

cp terraform.tfvars.example terraform.tfvars
# edit terraform.tfvars: vpc_id, subnet_id, my_ip_cidr, alert_email

terraform init
terraform plan
terraform apply
```

To find your default VPC and subnets:

```bash
aws ec2 describe-vpcs --filters Name=isDefault,Values=true --query 'Vpcs[0].VpcId' --output text
aws ec2 describe-subnets --filters Name=vpc-id,Values=<vpc-id> --query 'Subnets[].SubnetId'
```

After `terraform apply`:

1. Open the email from AWS and click **Confirm subscription**. No alert emails are sent until you do.
2. Wait about 3 minutes for the server to finish installing, then open the `app_url` from the Terraform output.

## Test it

1. Click **Generate INFO** and **Generate WARNING**.
2. Click **Generate 5 ERRORs**.
3. In the AWS Console check: the log group `/clm-tf/application`, the alarm `clm-tf-error-alarm`, your email, and the `incidents/` folder of the S3 bucket.

The alarm email usually arrives a few minutes after the errors, not instantly.

## Clean up (avoid charges)

```bash
terraform destroy
```

## Cost

The project uses one `t3.micro` instance, 8 GB of storage, 7-day log retention, one alarm, one dashboard and a tiny S3 bucket. Check your account's free allowances and pricing for your region, and run `terraform destroy` when finished.

## Security notes

- The app is reachable only from the IP address you set in `my_ip_cidr`.
- EC2 and Lambda have separate IAM roles. Lambda can only write to the `incidents/` prefix of one bucket.
- The S3 bucket blocks all public access.
- The instance requires IMDSv2 tokens, and there is no SSH key (use Session Manager if you need a shell).
- `terraform.tfvars` and state files are excluded by `.gitignore`. Never commit them.

## Limitations

- Monitors one demo application and one pattern (`ERROR`).
- The threshold (3 errors per minute) is fixed by a variable, not learned.
- Terraform state is stored locally, not in a remote backend.
- The app is a simulation that creates log lines on button clicks.

## Future scope

Monitor several applications together, detect more error patterns, add Slack or SMS alerts, build richer dashboards, and store Terraform state in S3.

## Author

Bhakti Ghodke, B.Sc. Cloud Computing

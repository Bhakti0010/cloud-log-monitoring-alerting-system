# Cloud Log Monitoring & Alerting System

A small AWS project that watches application logs, detects repeated errors, and alerts an administrator automatically. All AWS resources are created with Terraform, so anyone can rebuild the whole system from this repository.

This is a final-year B.Sc. Cloud Computing project built for learning. It monitors a **demo Flask application** that creates sample log events on button clicks. It is not a production system.

## Screenshots

These come from a real run on 1 December 2026 (account details and IP addresses are hidden).

**1. Demo app.** Each button writes a log line on the server.

![Demo app](docs/screenshots/app.png)

**2. CloudWatch Logs.** The CloudWatch agent sends the server's log file to the log group `/clm-tf/application`.

![CloudWatch Logs](docs/screenshots/logs.png)

**3. CloudWatch alarm.** The alarm goes into the ALARM state when 3 or more errors happen within one minute.

![Alarm](docs/screenshots/alarm.png)

![Alarm overview](docs/screenshots/alarm-overview.png)

**4. Alert email.** SNS emails the administrator when the alarm changes state.

![Alert email](docs/screenshots/email.png)

**5. Incident records in S3.** Lambda saves a JSON file for every alarm state change (`-ALARM.json` when it triggers, `-OK.json` when it recovers).

![Incident records in S3](docs/screenshots/s3-incidents.png)

## How it works

```
Flask app (EC2) -> log file -> CloudWatch agent -> CloudWatch Logs
      -> Metric Filter (counts "ERROR") -> Alarm (>= 3 errors / 60 s) -> SNS
      -> Email to the administrator
      -> Lambda -> S3  incidents/YYYY/MM/DD/HHMMSS-<STATE>.json
```

1. A Flask app on EC2 writes INFO, WARNING and ERROR lines to a log file.
2. The CloudWatch agent sends the file to CloudWatch Logs.
3. A metric filter adds 1 to the metric `ApplicationErrors` for every line that contains `ERROR`.
4. A CloudWatch alarm adds up that metric every 60 seconds and triggers at 3 or more.
5. The alarm publishes to an SNS topic. SNS emails the administrator and triggers a Lambda function.
6. Lambda saves the incident details as a JSON file in S3.
7. A CloudWatch dashboard shows the error count and the alarm status.

**Example idea:** on a shopping website an order is an INFO log, low stock is a WARNING, and a failed payment is an ERROR. One failed payment may be a glitch, but several within a minute point to a real problem. This project tells the team automatically instead of making them read logs by hand.

## Tech stack

Python, Flask, Terraform, AWS EC2, CloudWatch Logs, metric filter, alarm and dashboard, SNS, Lambda (Python 3.12), S3, IAM, Systems Manager (access without SSH keys).

## Repository structure

```
.
├── README.md                  # This guide
├── .gitignore                 # Keeps secrets and Terraform state out of Git
├── provider.tf                # Terraform and AWS provider settings
├── variables.tf               # Input variables
├── main.tf                    # All AWS resources
├── outputs.tf                 # Prints the app URL, instance id and bucket name
├── terraform.tfvars.example   # Example values (copy to terraform.tfvars)
├── user_data.sh               # Server start-up script (installs Flask app + CloudWatch agent)
├── lambda/
│   └── handler.py             # Lambda function that saves incidents to S3
└── docs/
    └── screenshots/           # Images used in this README
        ├── app.png
        ├── logs.png
        ├── alarm.png
        ├── alarm-overview.png
        ├── email.png
        └── s3-incidents.png
```

| File | What it does |
|------|--------------|
| `provider.tf` | Tells Terraform to use AWS (and the archive provider that zips the Lambda code). |
| `variables.tf` | Settings you can change: region, VPC, subnet, your IP, alert email, error threshold. |
| `main.tf` | Creates the log group, metric filter, alarm, SNS topic and subscriptions, Lambda, S3 bucket, IAM roles, EC2 server, security group and dashboard. |
| `user_data.sh` | Runs once when the server starts: installs Flask and the CloudWatch agent, starts the demo app. |
| `lambda/handler.py` | Reads the alarm message from SNS and saves it as JSON in S3. |
| `outputs.tf` | Shows `app_url`, `instance_id` and `bucket` after deployment. |

## Run it yourself

### What you need

- An AWS account (resources used here can incur small charges, see [Cost](#cost))
- Terraform 1.5 or newer
- Access to the AWS CLI. The easiest way is **AWS CloudShell** (the `>_` icon in the AWS Console), which already has the AWS CLI and Git.
- An existing VPC with a public subnet (the default VPC works)
- Your own public IP address

### Step 1: Get the code

In AWS CloudShell, or any terminal with Git:

```bash
git clone https://github.com/Bhakti0010/cloud-log-monitoring-alerting-system.git
cd cloud-log-monitoring-alerting-system
```

### Step 2: Install Terraform (CloudShell only)

CloudShell does not include Terraform. Run:

```bash
sudo yum install -y yum-utils
sudo yum-config-manager --add-repo https://rpm.releases.hashicorp.com/AmazonLinux/hashicorp.repo
sudo yum install -y terraform
terraform version
```

If you use your own computer, install Terraform from the official website instead.

### Step 3: Find your VPC and subnet

Use the same region you will deploy in (default `ap-northeast-3`):

```bash
aws ec2 describe-vpcs --region ap-northeast-3 --filters Name=isDefault,Values=true --query 'Vpcs[0].VpcId' --output text
aws ec2 describe-subnets --region ap-northeast-3 --filters Name=vpc-id,Values=<your-vpc-id> --query 'Subnets[].SubnetId' --output text
```

Pick any one subnet id from the list.

### Step 4: Find your public IP

Open https://checkip.amazonaws.com **in the browser on the computer you will use to open the demo app**. Do not use the IP shown inside CloudShell. The app only accepts connections from this IP.

### Step 5: Create your settings file

```bash
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars
```

Fill in `vpc_id`, `subnet_id`, `my_ip_cidr` (your IP followed by `/32`, for example `203.0.113.10/32`) and `alert_email`. Save with Ctrl+O, Enter, Ctrl+X.

To use another region, uncomment the `region` line and use a VPC and subnet from that region.

### Step 6: Deploy

```bash
terraform init
terraform plan
terraform apply
```

Type `yes` when asked. It takes 1 to 3 minutes and ends with `Apply complete! Resources: 21 added`, plus three outputs: `app_url`, `instance_id` and `bucket`.

### Step 7: Confirm the email subscription

AWS sends a **"Subscription Confirmation"** email to your `alert_email`. Click **Confirm subscription**. Check your spam folder if you cannot find it. No alert emails are sent until you do this.

### Step 8: Test it

1. Wait about 3 minutes for the server to finish installing, then open the `app_url` from the Terraform output.
2. Click **Generate INFO** and **Generate WARNING**.
3. Click **Generate 5 ERRORs**.
4. Wait about 3 minutes, then check each stage:

| What to check | Where | What you should see |
|---------------|-------|---------------------|
| Logs | CloudWatch → Log groups → `/clm-tf/application` → the log stream | INFO, WARNING and ERROR lines |
| Alarm | CloudWatch → Alarms → `clm-tf-error-alarm` | State changes to **In alarm** |
| Email | Your inbox | "ALARM: clm-tf-error-alarm" |
| Incident record | S3 → the `clm-tf-incidents-...` bucket → `incidents/YYYY/MM/DD/` | `...-ALARM.json`, and later `...-OK.json` when the errors stop |
| Dashboard | CloudWatch → Dashboards → `clm-tf-dashboard` | Error graph and alarm status |

The alarm goes back to **OK** by itself a few minutes after the errors stop. That sends a second email and creates the `-OK.json` file.

### Step 9: Delete everything when you are done

```bash
terraform destroy
```

Type `yes`. This removes every resource this project created.

**Important:** Terraform remembers what it created in a local state file. CloudShell keeps its files separately for each region, and files can disappear if CloudShell is unused for a long time. If you lose the folder, `terraform destroy` will no longer work and you must delete the resources by hand. They all have names that start with `clm-tf` (EC2 instance, security group, S3 bucket, Lambda function, SNS topic, CloudWatch alarm, dashboard and log groups, and two IAM roles with an instance profile). Run `terraform destroy` before you close your terminal session for good.

## Troubleshooting

| Problem | Likely cause and fix |
|---------|----------------------|
| `terraform: command not found` in CloudShell | CloudShell was reset. Repeat Step 2. |
| `"...//32" is not a valid CIDR block` | `my_ip_cidr` has `/32` twice. Write it once, for example `203.0.113.10/32`. |
| App page says "This site can't be reached" or times out | Your IP changed, or the server is still starting. Wait 3 minutes, then check your IP again and update `my_ip_cidr`. You can also change the source IP of the port 5000 rule in the security group `clm-tf-app-sg` by hand. |
| No alert email | You did not confirm the SNS subscription (Step 7), or the email is in spam. |
| Alarm stays OK | You need 3 or more ERROR lines within one minute. Use **Generate 5 ERRORs**. |
| No file in S3 | Wait a minute and refresh. Then check the Lambda logs: Lambda → `clm-tf-processor` → Monitor → View CloudWatch logs. |
| Pasted a command and got a pager (`HELP -- Press RETURN`) | Press `q`. Run `export AWS_PAGER=""` to turn the pager off. |

## Cost

The project uses one `t3.micro` instance, an 8 GB disk, 7-day log retention, one alarm, one dashboard, one small Lambda function and a tiny S3 bucket. Prices and free allowances differ by account and region, so check the AWS pricing pages for your region, and run `terraform destroy` when you finish.

## Security notes

- The app is reachable only from the IP address in `my_ip_cidr`.
- EC2 and Lambda have separate IAM roles. Lambda can only write to the `incidents/` prefix of one bucket.
- The S3 bucket blocks all public access.
- The server requires IMDSv2 tokens and has no SSH key (use Session Manager if you need a shell).
- `terraform.tfvars` and state files are excluded by `.gitignore`. Never commit them, because they can contain your email, IP and account details.

## What was tested

The full chain was run end to end on 1 December 2026 in `ap-northeast-3` (Osaka): app button, CloudWatch log lines, alarm state change, alert email and the incident files in S3, as shown in the screenshots above. The dashboard is created by `main.tf` but is not shown in the screenshots.

## Limitations

- Monitors one demo application and one pattern (`ERROR`).
- The threshold (3 errors per minute) is set by a variable, not learned.
- The app is a simulation that writes log lines on button clicks.
- Terraform state is local, not in a remote backend.
- The demo app uses Flask's built-in development server over plain HTTP.

## Future scope

Monitor several applications together, detect more error patterns, send alerts to Slack or SMS, build richer dashboards, and keep Terraform state in S3.

## Author

Bhakti Ghodke, B.Sc. Cloud Computing

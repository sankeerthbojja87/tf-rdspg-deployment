# Terraform RDS PostgreSQL 14 Deployment Lab

This repository contains a practice Terraform deployment for Amazon RDS PostgreSQL 14.

It demonstrates:

- RDS PostgreSQL 14 deployment with Terraform
- Dev and prod-style variable files
- Imperative password mode using `TF_VAR_db_password`
- Declarative password mode using AWS-managed Secrets Manager password
- Private RDS networking
- Temporary EC2 bastion connectivity
- Secure security group flow from bastion to RDS
- Validation with `psql`
- Full cleanup with `terraform destroy`

## Architecture

```text
Mac / Admin Workstation
  |
  | SSH from allowed public IP
  v
Temporary EC2 Bastion Host
  |
  | PostgreSQL 5432 via security group reference
  v
Private RDS PostgreSQL 14
```

Base infrastructure:

```text
VPC: 10.50.0.0/16
Private DB subnet A: 10.50.10.0/24
Private DB subnet B: 10.50.20.0/24
Optional public bastion subnet: 10.50.1.0/24
RDS PostgreSQL: private, encrypted, SSL enforced
```

## Files

```text
provider.tf
variables.tf
main.tf
outputs.tf
envs/dev.tfvars
envs/dev-imperative.tfvars
envs/prod.tfvars
```

## Prerequisites

Install:

```bash
brew install awscli
brew tap hashicorp/tap
brew install hashicorp/tap/terraform
```

Configure AWS SSO:

```bash
aws configure sso
```

Example values:

```text
SSO start URL: https://d-9267c31783.awsapps.com/start
SSO region: us-west-2
Default client region: us-east-1
Default output format: json
Profile name: AdministratorAccess-881918373064
```

Login:

```bash
aws sso login --profile AdministratorAccess-881918373064
export AWS_PROFILE=AdministratorAccess-881918373064
aws sts get-caller-identity
```

## Initialize Terraform

```bash
terraform init
terraform fmt -recursive
terraform validate
```

## Option 1: Imperative Password Mode

This mode passes the database master password from the terminal.

Use only for practice.

```bash
export TF_VAR_db_password='change-this-practice-password'
terraform plan -var-file=envs/dev-imperative.tfvars
terraform apply -var-file=envs/dev-imperative.tfvars
```

This creates:

```text
aws_db_instance.postgres_imperative[0]
```

## Option 2: Declarative AWS-Managed Password Mode

This mode lets AWS generate and store the master password in Secrets Manager.

This is the preferred production-style pattern.

```bash
unset TF_VAR_db_password
terraform plan -var-file=envs/dev.tfvars
terraform apply -var-file=envs/dev.tfvars
```

This creates:

```text
aws_db_instance.postgres_managed[0]
```

The secret ARN is returned by:

```bash
terraform output master_user_secret_arn
```

## Temporary Bastion Connectivity

RDS is private and has no public access.

To connect, enable a temporary bastion in `envs/dev-imperative.tfvars`:

```hcl
enable_bastion       = true
bastion_allowed_cidr = "YOUR_PUBLIC_IP/32"
bastion_key_name     = "srb-rds-lab"
```

Create and import an SSH key:

```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/srb-rds-lab -N ""

aws ec2 import-key-pair \
  --key-name srb-rds-lab \
  --public-key-material fileb://~/.ssh/srb-rds-lab.pub
```

Find your public IP:

```bash
curl -s https://checkip.amazonaws.com
```

Apply the bastion changes:

```bash
terraform plan -var-file=envs/dev-imperative.tfvars
terraform apply -var-file=envs/dev-imperative.tfvars
```

SSH to bastion:

```bash
chmod 400 ~/.ssh/srb-rds-lab
ssh -i ~/.ssh/srb-rds-lab ec2-user@$(terraform output -raw bastion_public_ip)
```

Install PostgreSQL client:

```bash
sudo dnf install -y postgresql15
```

Connect to RDS:

```bash
RDSHOST="srb-dev-postgres14.example.us-east-1.rds.amazonaws.com"
psql "host=$RDSHOST port=5432 dbname=appdb user=app_user sslmode=require"
```

If running `psql` from inside the bastion, copy the endpoint from your Mac first:

```bash
terraform output -raw db_endpoint
```

Then remove the trailing `:5432` before assigning it to `RDSHOST`.

## PostgreSQL Validation Queries

```sql
SELECT version();

CREATE TABLE app_healthcheck (
  id serial PRIMARY KEY,
  message text,
  created_at timestamptz DEFAULT now()
);

INSERT INTO app_healthcheck(message)
VALUES ('Terraform RDS PostgreSQL 14 lab working');

SELECT * FROM app_healthcheck;

SELECT datname, numbackends
FROM pg_stat_database;

SELECT pid, usename, client_addr, state
FROM pg_stat_activity;
```

## Destroy Resources

Destroy immediately after practice to avoid cost.

For imperative mode:

```bash
terraform destroy -var-file=envs/dev-imperative.tfvars
```

For declarative mode:

```bash
terraform destroy -var-file=envs/dev.tfvars
```

Optional cleanup:

```bash
aws ec2 delete-key-pair --key-name srb-rds-lab
```

## Cost Notes

This lab is designed to be low-cost/free-tier friendly, but not guaranteed free.

Cost-safe choices:

- `db.t4g.micro`
- 20 GB gp2 storage
- Single-AZ
- No Aurora
- No RDS Proxy
- No NAT Gateway
- Destroy after practice

Avoid applying both dev and prod at the same time.

## Production Notes

For real production, add:

- Remote backend with S3 and DynamoDB locking
- Separate AWS accounts for dev/prod
- Multi-AZ for production
- Stronger backup/PITR retention
- CloudWatch log exports
- Enhanced monitoring / Database Insights
- RDS Proxy where connection pooling is required
- Secrets Manager-managed app users
- CI/CD validation for `terraform fmt`, `validate`, `plan`

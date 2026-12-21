# DevOps Learning Roadmap

Project used for all labs: this repo (Angular frontend, Node/Express backend, Jenkinsfile, EC2 deploy scripts in `deploy/`).

## Order and time estimate

| # | Module | File | Estimate |
|---|--------|------|----------|
| 1 | VPC, Load Balancer, Route 53 | 01-aws-networking.md | 1 week |
| 2 | CloudFront, WAF | 02-cloudfront-waf.md | 3-4 days |
| 3 | RDS | 03-rds.md | 3-4 days |
| 4 | Terraform | 04-terraform.md | 1-2 weeks |
| 5 | Docker, Kubernetes, Helm | 05-kubernetes-helm.md | 2 weeks |
| 6 | CI/CD: Jenkins, GitHub Actions | 06-cicd.md | 1-2 weeks |

## How to study

1. Read the theory section and write the key terms in your own words.
2. Do the labs in order. Do the first pass in the console, then repeat in Terraform (module 4 onward).
3. Break things on purpose (the "Break it" labs). Troubleshooting is where the learning happens.
4. Tick the checklist at the end. If you cannot explain an item out loud, redo the lab.

## Cost and safety rules

- Create an AWS Budget alert of USD 5 before starting (Billing > Budgets).
- Never use the root account. Create an IAM user or IAM Identity Center user with MFA.
- Billed hourly even when idle: NAT Gateway, ALB, RDS, EKS control plane, Elastic IPs not attached. Delete them at the end of each session.
- Never commit `.env`, `*.tfstate`, `*.tfvars` with secrets, or AWS keys. Check `.gitignore` before the first commit.
- Use one region for everything (for example `ap-south-1`). CloudFront certificates and WAF for CloudFront must be in `us-east-1`.

## Tools to install

`aws` CLI v2, `terraform`, `docker`, `kubectl`, `helm`, `kind`, `git`, `jq`. On macOS: `brew install awscli terraform kubectl helm kind jq` and Docker Desktop.

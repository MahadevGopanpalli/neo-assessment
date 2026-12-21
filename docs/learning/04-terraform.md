# Module 4: Terraform

## Theory

- **Infrastructure as Code**: infrastructure described in files, reviewed in git, reproducible.
- **Workflow**: `terraform init` (download providers) > `fmt` > `validate` > `plan` (diff) > `apply` > `destroy`.
- **Blocks**: `terraform` (version and backend), `provider`, `resource`, `data` (read existing), `variable`, `output`, `locals`, `module`.
- **State** (`terraform.tfstate`): maps your code to real resources. It can contain secrets. Never commit it. Use a **remote backend**: S3 bucket (versioned, encrypted) with locking (S3 native lockfile in current versions, or DynamoDB table in older setups).
- **Dependencies**: implicit via references (`aws_subnet.a.id`). Use `depends_on` only when needed.
- **Loops**: `count` (index based, fragile when removing items), `for_each` (keyed, preferred), `for` expressions, `dynamic` blocks.
- **Modules**: reusable folders with inputs (variables) and outputs. Use the registry's `terraform-aws-modules/vpc/aws` for real work but build your own once to learn.
- **Environments**: separate state per environment (folders `envs/dev`, `envs/prod`, or workspaces). Folders are clearer.
- **Drift**: real infra differs from state. `plan` shows it. `terraform import` brings existing resources under management.
- **Secrets**: do not put them in `.tf` files. Use `sensitive = true`, environment variables (`TF_VAR_x`), or reference Secrets Manager. RDS `manage_master_user_password = true` avoids handling a password.
- **Lifecycle**: `prevent_destroy`, `create_before_destroy`, `ignore_changes`.
- Always read the plan. Look for `-/+` (replace) which means destroy and recreate.

## Suggested repo layout (create under `terraform/`)

```
terraform/
  bootstrap/        # creates the S3 state bucket (local state, run once)
  modules/
    vpc/
    alb/
    rds/
    static-site/    # S3 + CloudFront
  envs/
    dev/
      main.tf
      variables.tf
      outputs.tf
      backend.tf
```

Add `.terraform/`, `*.tfstate*`, `*.tfvars` (or keep a `.tfvars.example`) to `.gitignore`.

## Labs

### Lab 4.1 First resources
Write a provider block and create an S3 bucket with `random_id` suffix. Run init, plan, apply, change a tag, plan again (in-place update), then destroy. Read the state with `terraform state list` and `terraform show`.

### Lab 4.2 Variables, outputs, locals
Parameterize region, environment and CIDR. Add outputs for the bucket name. Use `terraform.tfvars` and `-var` override.

### Lab 4.3 Remote state
Create `bootstrap/` that builds a versioned, encrypted S3 bucket. Add a backend block in `envs/dev`, run `terraform init -migrate-state`. Open two terminals and run apply in both to see locking.

### Lab 4.4 Recreate Module 1 as code
Write a `vpc` module: VPC, 2 public + 2 private subnets using `for_each` or `cidrsubnet()`, IGW, NAT, route tables. Output subnet IDs. Verify it matches your manual lab, then destroy the manual one.

### Lab 4.5 Compose the stack
Add modules for ALB + target group + EC2 (launch template + Auto Scaling Group), ACM + Route 53 records, RDS (private, Secrets Manager), S3 + CloudFront + WAF. Pass outputs between modules. `terraform plan` should show the whole environment from scratch.

### Lab 4.6 Drift and import
Change a security group rule in the console. Run `plan` and see the drift, then decide: apply to revert or update the code. Create an S3 bucket in the console and `terraform import` it into your code.

### Lab 4.7 Safety tools
Run `terraform fmt -check`, `terraform validate`, `tflint`, and `trivy config .` (or `checkov`) and fix findings. Add `prevent_destroy` on the RDS instance and try to destroy it.

### Lab 4.8 Break it
Remove a resource from state with `terraform state rm`, then plan. Rename a resource and see destroy/create, then use a `moved` block to avoid it. Corrupt a variable type and read the error.

## Checklist
- [ ] I can explain what state is and why it is stored remotely.
- [ ] I can read a plan and spot a destructive change.
- [ ] I can write a module with inputs and outputs.
- [ ] I can use `for_each` and explain why it beats `count`.
- [ ] I can import an existing resource.

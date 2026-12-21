# Module 6: CI/CD with Jenkins and GitHub Actions

Existing material in this repo: `Jenkinsfile`, `docs/CI-CD-GUIDE.md`, `docs/JENKINS-PIPELINE-TUTORIAL.md`. Read those first, then use the labs below.

## Theory

- **CI**: every push is built and tested automatically. **Continuous Delivery**: every passing build is deployable, with a manual approval. **Continuous Deployment**: deploys automatically.
- Typical stages: checkout > install > lint > test > build > scan > package (Docker image) > push to registry (ECR) > deploy > smoke test.
- Principles: fast feedback, same artifact promoted across environments (build once), pipeline as code, no secrets in the repo, every deploy is traceable to a commit SHA, easy rollback.
- Deployment strategies: rolling, blue/green, canary.

### Jenkins
- Controller schedules, **agents** run builds (labels, Docker agents, Kubernetes agents).
- **Declarative pipeline**: `pipeline { agent, environment, options, stages { stage { steps } }, post { always, success, failure } }`.
- Features: `when` conditions, `parallel`, `input` (approval), `credentials()` binding, shared libraries, multibranch pipelines, webhooks, `archiveArtifacts`, `junit`.
- Credentials: store in Jenkins Credentials, never in the Jenkinsfile. Prefer an instance role on the agent over static AWS keys.
- Maintenance: plugin updates, backups of `JENKINS_HOME`, run controller behind HTTPS, do not build on the controller.

### GitHub Actions
- Workflow YAML in `.github/workflows/`. **Events** (`push`, `pull_request`, `workflow_dispatch`, `schedule`) trigger **jobs** made of **steps**. Jobs run on **runners** (GitHub-hosted or self-hosted).
- Reuse: marketplace actions (pin to a commit SHA or version), reusable workflows (`workflow_call`), composite actions.
- Features: matrix builds, `needs` for job ordering, `concurrency`, `environments` with required reviewers, caching (`actions/cache` or `setup-node` cache), artifacts.
- **AWS auth with OIDC**: workflow assumes an IAM role via `aws-actions/configure-aws-credentials` with `id-token: write`. No long-lived keys. The role trust policy restricts repo and branch.
- Set `permissions:` to least privilege. Treat `pull_request` from forks as untrusted.

## Labs

### Lab 6.1 Jenkins setup
Run Jenkins in Docker (`jenkins/jenkins:lts` with a volume) or on an EC2 instance. Install the suggested plugins, add a Docker-capable agent, secure it (admin user, no anonymous access).

### Lab 6.2 Jenkins pipeline for this repo
Study the existing `Jenkinsfile`, then extend it so that it:
1. Runs backend and frontend install, lint, tests in `parallel`.
2. Builds Docker images tagged with `${GIT_COMMIT}`.
3. Pushes to ECR.
4. Deploys to the dev environment (SSH to EC2 with PM2 as in `deploy/`, or `helm upgrade --install` once Module 5 is done).
5. Runs a smoke test (`curl --fail https://dev.../health`).
6. Uses `input` before prod.
7. `post { failure { ... } }` sends a notification.

### Lab 6.3 Multibranch and webhooks
Create a multibranch pipeline, configure a GitHub webhook, and make PRs build automatically. Use `when { branch 'main' }` to deploy only from main.

### Lab 6.4 GitHub Actions CI
Create `.github/workflows/ci.yml`:
- Trigger on pull_request and push to main.
- Matrix over Node versions for backend tests, cache npm, upload test results as artifacts.
- A second job `needs` the first and builds the Angular app.

### Lab 6.5 GitHub Actions CD with OIDC
1. Create the IAM OIDC provider for `token.actions.githubusercontent.com` and a role (with Terraform) trusted only for `repo:<owner>/<repo>:ref:refs/heads/main`.
2. Workflow: build image, push to ECR, `aws s3 sync` the frontend to S3, CloudFront invalidation, deploy backend.
3. Use a GitHub `environment: production` with a required reviewer.

### Lab 6.6 Terraform in CI
Workflow that runs `fmt -check`, `validate`, `plan` on PRs (post the plan as a PR comment) and `apply` on merge to main after approval.

### Lab 6.7 Quality and security gates
Add `npm audit`, `trivy` image scan, secret scanning (`gitleaks`), and fail the build on high severity findings. Add a dependency update bot (Dependabot).

### Lab 6.8 Break it
- Push a failing test and confirm deployment is blocked.
- Use a wrong secret name and read the log.
- Remove `id-token: write` and read the OIDC error.
- Make a deploy fail halfway and perform a rollback (previous image tag or `helm rollback`).

### Lab 6.9 Port the same pipeline
Implement the same pipeline in Jenkins and in GitHub Actions and write a short comparison: syntax, secrets handling, runners/agents, cost, maintenance effort.

## Checklist
- [ ] I can write a declarative Jenkinsfile with parallel, when, post, input.
- [ ] I can write a GitHub Actions workflow with matrix, needs, caching, environments.
- [ ] I can configure OIDC to AWS and explain why it beats stored keys.
- [ ] I can explain build-once-promote-everywhere.
- [ ] I can roll back a failed deployment.

## Final capstone
Push to `main` triggers: tests > image build and scan > push to ECR > Terraform plan/apply for infra changes > Helm deploy to Kubernetes (or ASG rollout) > smoke test > Route 53 / CloudFront serving it behind WAF with the database in RDS. Document the architecture diagram in the repo README.

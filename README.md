# AWS Learning Lab

A small, self-contained Infrastructure-as-Code lab that provisions an AWS Lambda function with a shared Lambda Layer using Terraform, and wires up a keyless CI/CD deployment pipeline with GitHub Actions through OpenID Connect (OIDC) — no long-lived AWS credentials stored anywhere.

## Learning objectives

This lab was built to practice and demonstrate:

- Writing modular, provider-pinned Terraform for AWS compute resources.
- Packaging and deploying an AWS Lambda function together with a reusable Lambda Layer.
- Granting least-privilege IAM permissions scoped to a single Lambda function.
- Establishing federated, short-lived AWS access for CI/CD via GitHub's OIDC provider — eliminating static `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` secrets from the pipeline entirely.
- Automating Lambda code deployments from GitHub Actions, triggered only when the function source actually changes.

## Tech stack

| Category | Tools |
|---|---|
| Infrastructure as Code | Terraform (`>= 1.15.0, < 2.0.0`) |
| Cloud provider | AWS (`hashicorp/aws` ~> 6.0) |
| Compute | AWS Lambda (Node.js 24.x runtime) + Lambda Layers |
| Identity | AWS IAM, GitHub OIDC federation (`aws_iam_openid_connect_provider`) |
| CI/CD | GitHub Actions |
| Packaging | `hashicorp/archive` provider, Node.js |

## Repository structure

```
aws-learning-lab/
├── versions.tf          # Terraform & provider version constraints
├── provider.tf           # AWS provider configuration
├── identity.tf            # Exposes the AWS identity Terraform is running as
├── package.tf              # Zips the function and layer source into deployable artifacts
├── lambda.tf                # Lambda function + its execution role
├── layer.tf                   # Shared Lambda Layer definition
├── oidc.tf                      # GitHub OIDC provider + federated deploy role
├── event.json                     # Sample test event for local invocation
├── src/
│   ├── function/index.js            # Lambda handler
│   └── layer/nodejs/node_modules/
│       └── lab-utils/index.js         # Shared helper packaged into the Layer
└── .github/workflows/
    └── deploy-lambda.yml                # CI pipeline: packages & updates the Lambda on push
```

## Terraform

Four resources make up the core infrastructure, split by concern:

- **`lambda.tf`** — the `alex-learning-function` Lambda (Node.js 24.x), its execution role, and the attached `AWSLambdaBasicExecutionRole` managed policy.
- **`layer.tf`** — `alex-learning-shared-utils`, a Lambda Layer built from `src/layer`, attached to the function so shared code (`lab-utils`) doesn't have to be duplicated inside the function package.
- **`package.tf`** — uses the `archive` provider to zip `src/function` and `src/layer` into build artifacts, with their hash feeding `source_code_hash` so Terraform only redeploys when the code actually changes.
- **`identity.tf`** — a convenience output (`authenticated_identity`) that prints which AWS identity Terraform is currently authenticated as, useful for sanity-checking the active profile before applying.

State and build artifacts (`.terraform/`, `*.tfstate*`, `*.tfplan`, `build/`) are git-ignored; no state is committed to this repository.

## AWS Lambda and Layers

The function (`src/function/index.js`) is intentionally minimal — it reads an optional `name` from the incoming event and returns a greeting built by a helper function. That helper (`buildGreeting`) doesn't live inside the function package: it's published separately as `lab-utils` inside the **Lambda Layer** (`src/layer/nodejs/node_modules/lab-utils`), demonstrating how shared logic can be decoupled from the function deployment package and versioned independently.

## GitHub Actions

`.github/workflows/deploy-lambda.yml` runs on every push to `main` that touches `src/function/**`, plus manual `workflow_dispatch` runs. It:

1. Checks out the repository.
2. Requests short-lived AWS credentials via OIDC (`aws-actions/configure-aws-credentials`).
3. Zips `src/function` into `lambda.zip`.
4. Calls `aws lambda update-function-code` to push the new code.
5. Waits for the update to finish with `aws lambda wait function-updated`.

The workflow reads `AWS_ROLE_ARN`, `AWS_REGION`, and `LAMBDA_FUNCTION_NAME` from repository variables (`vars.*`) — no secrets are stored in GitHub for this pipeline.

## GitHub OIDC

`oidc.tf` registers GitHub's OIDC provider (`token.actions.githubusercontent.com`) with AWS IAM and creates a dedicated `github-actions-lambda-deployer` role. The trust policy is scoped tightly:

- The federated principal is GitHub's OIDC provider.
- The `sub` claim is pinned to `repo:Ahoyosga29/aws-learning-lab:ref:refs/heads/main` — only workflow runs on this repository's `main` branch can assume the role.
- The attached permissions are limited to `lambda:GetFunction`, `lambda:GetFunctionConfiguration`, and `lambda:UpdateFunctionCode`, scoped to this single function's ARN.

This means the CI pipeline never stores or exchanges static AWS credentials — it exchanges a GitHub-issued identity token for a short-lived AWS session, scoped to exactly what it needs to do.

## Usage

Prerequisites: Terraform `>= 1.15.0, < 2.0.0`, an AWS account, and an AWS CLI profile with permissions to create IAM roles, an OIDC provider, and a Lambda function/layer.

```bash
# 1. Configure an AWS CLI profile (the provider defaults to "alex-lab-terraform";
#    override via AWS_PROFILE or edit provider.tf for your own profile name)
aws configure --profile alex-lab-terraform

# 2. Initialize Terraform
terraform init

# 3. Review the plan
terraform plan

# 4. Provision the Lambda, Layer, IAM roles, and GitHub OIDC provider
terraform apply
```

After applying, grab the deployer role ARN from the Terraform output and set it as a repository variable:

```bash
terraform output github_actions_role_arn
```

In the GitHub repository, add these **Actions variables** (Settings → Secrets and variables → Actions → Variables):

- `AWS_ROLE_ARN` — the `github_actions_role_arn` output above.
- `AWS_REGION` — e.g. `us-east-1`.
- `LAMBDA_FUNCTION_NAME` — `alex-learning-function`.

From then on, any push to `main` touching `src/function/**` redeploys the function automatically.

To invoke the function locally for testing (via the AWS CLI, once deployed):

```bash
aws lambda invoke \
  --function-name alex-learning-function \
  --payload file://event.json \
  response.json
cat response.json
```

## Current status

This is a learning lab, not a production template:

- ✅ Terraform provisions the Lambda, Layer, execution role, and GitHub OIDC trust relationship end to end.
- ✅ CI/CD deploys function code changes automatically via GitHub Actions with no static AWS credentials.
- ⚠️ No remote Terraform backend is configured — state is local by default (add an S3/DynamoDB backend before using this as a multi-person or long-lived setup).
- ⚠️ No automated tests or linting are included; this repo favors clarity over completeness.

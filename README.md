# Local AWS Emulator & Terraform Kit

Run a local AWS environment on your laptop for development and testing, without creating resources in a real AWS account.

This kit bundles the official **AWS Emulator**, the **StackPort** web console, and a Terraform helper module (`terraform-module`) that keeps local runs separate from production.

> **Disclaimer:** This project is unofficial and is not affiliated with, endorsed by, or sponsored by Amazon Web Services, Inc. "AWS" and "Amazon Web Services" are trademarks of Amazon.com, Inc. or its affiliates.

The `/example` folder has a sample project that you can run and test locally. DynamoDB and S3 run on your machine, and event triggers work too. The same project can also be deployed to a real AWS account.

## What's Inside

```text
.
├── docker-compose.yml       # AWS Emulator (:9297) + StackPort UI (:9298)
├── dockerfile               # Builds the emulator image
├── makefile                 # make up, make down, make logs
├── stackport/               # Local UI data
└── terraform-module/        # Terraform helper module
    ├── main.tf
    └── outputs.tf
```

## Quick Start

1. **Start the emulator and UI:**

   ```bash
   make up
   ```

   _(To use a different UI port, run `make up PORT=9299`.)_

2. **Endpoints:**
   - **AWS Emulator API:** `https://127.0.0.1:9297`
   - **StackPort Console:** `http://127.0.0.1:9298`

3. **Stop and reset (all in-memory AWS state is discarded):**
   ```bash
   make down
   ```

---

## Using It in Your Terraform Project

Add `terraform-module` to your repo once, then use Terraform workspaces to choose between local and AWS targets.

### 1. Wire Up `providers.tf`

```hcl
locals {
  is_local_provider = module.local_provider.is_local
}

module "local_provider" {
  source = "git::https://github.com/devbks/aws-local-kit.git//terraform-module"
}

provider "aws" {
  region                      = "ap-southeast-2"
  skip_credentials_validation = module.local_provider.provider_settings.skip_credentials_validation
  skip_metadata_api_check     = module.local_provider.provider_settings.skip_metadata_api_check
  skip_requesting_account_id  = module.local_provider.provider_settings.skip_requesting_account_id
  s3_use_path_style           = module.local_provider.provider_settings.s3_use_path_style
  shared_credentials_files    = module.local_provider.provider_settings.shared_credentials_files
  custom_ca_bundle            = module.local_provider.provider_settings.custom_ca_bundle

  endpoints {
    apigateway     = module.local_provider.endpoint
    apigatewayv2   = module.local_provider.endpoint
    cloudformation = module.local_provider.endpoint
    cloudwatch     = module.local_provider.endpoint
    cloudwatchlogs = module.local_provider.endpoint
    dynamodb       = module.local_provider.endpoint
    ec2            = module.local_provider.endpoint
    ecs            = module.local_provider.endpoint
    ecr            = module.local_provider.endpoint
    events         = module.local_provider.endpoint
    iam            = module.local_provider.endpoint
    kinesis        = module.local_provider.endpoint
    kms            = module.local_provider.endpoint
    lambda         = module.local_provider.endpoint
    rds            = module.local_provider.endpoint
    route53        = module.local_provider.endpoint
    s3             = module.local_provider.endpoint
    secretsmanager = module.local_provider.endpoint
    ses            = module.local_provider.endpoint
    sns            = module.local_provider.endpoint
    sqs            = module.local_provider.endpoint
    ssm            = module.local_provider.endpoint
    stepfunctions  = module.local_provider.endpoint
    sts            = module.local_provider.endpoint
  }
}
```

### 2. Skip Cloud-Only Resources Locally (Optional)

Some AWS services are not yet supported by the emulator. Use `cloud_only_count` to skip those resources in the local workspace:

```hcl
resource "aws_ses_receipt_rule" "incoming" {
  count = module.local_provider.cloud_only_count
  # ...
}
```

### 3. Plan and Apply

- **Local (separate state, no changes to AWS):**
  ```bash
  terraform workspace select local || terraform workspace new local
  terraform init
  terraform apply
  ```
- **Real AWS:**
  ```bash
  terraform workspace select default
  terraform apply
  ```

---

## Quick Troubleshooting

- **Hanging on `data.aws_caller_identity` or `InvalidClientTokenId`?** Make sure `make up` is running, the `endpoints` block is in your `provider`, and no real `AWS_PROFILE` / `AWS_ACCESS_KEY_ID` variables are set in your terminal.
- **Resources still present after `make down`?** The emulator does not persist state across restarts. Delete `terraform.tfstate.d/local/terraform.tfstate` and apply again.

## License

MIT. See [LICENSE](LICENSE).

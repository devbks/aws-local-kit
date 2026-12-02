# Working in aws-emulator-kit

Developer and agent guide for this local AWS Emulator, StackPort UI, and Terraform wrapper repository. (The repository's `README.md` is the user-facing document; this file is the working guide for anyone consuming or editing this repository.)

## Specification

- **Container Runtime**: Docker Compose (`network_mode: "service:aws-emulator"`)
- **Emulator Port**: `9297` (self-signed HTTPS, health check at `GET /__admin/health`)
- **UI Port**: `9298` (default via `STACKPORT_PORT`, mapped to container port `8080`)
- **Default Region**: `ap-southeast-2`
- **IaC Integration**: Terraform (`aws-local-kit` helper module)

## Project Structure

```text
.
├── docker-compose.yml       # Multi-container definition (aws-emulator + aws-emulator-ui)
├── dockerfile               # Builds the Amazon Linux container with aws-emulator installed
├── makefile                 # Task runner (up, down, logs; defaults PORT ?= 9298)
├── stackport/               # Mounted to /root/.stackport for UI persistence (gitignored)
└── aws-local-kit/           # Reusable Terraform module consumed via Git or relative path
    ├── main.tf              # Workspace detection (is_local) and local credential/CA paths
    └── outputs.tf           # Exports is_local, cloud_only_count, endpoint, and provider_settings
```

### Which files do I edit?

| Want to... | Edit |
|---|---|
| Change emulator container build, user, or entrypoint | `dockerfile` |
| Adjust container ports, volumes, healthchecks, or StackPort env vars | `docker-compose.yml` |
| Change default UI port or lifecycle commands | `makefile` |
| Modify local credential/CA paths or port variables for Terraform | `aws-local-kit/main.tf` |
| Add or update provider flags or helper outputs for consumers | `aws-local-kit/outputs.tf` |

## Architecture & Invariants

1. **Shared Network Namespace (`network_mode: "service:aws-emulator"`):**
   - The AWS Emulator generates a self-signed TLS certificate (`ca.pem`) strictly bound to `127.0.0.1` / `localhost`.
   - `aws-emulator-ui` (StackPort) **must** share `aws-emulator`'s network namespace so `AWS_ENDPOINT_URL=https://localhost:9297` validates cleanly against `ca.pem`.
   - All host port mappings (`9297:9297` and `${STACKPORT_PORT}:8080`) **must** be declared on the `aws-emulator` service, never on `aws-emulator-ui`.

2. **Credential & TLS Certificate Mounts:**
   - Inside `aws-emulator`, the process runs as user `emulator` (`/home/emulator`) and writes port-scoped artifacts to `/home/emulator/.aws/emulator/9297/` (`emulator_credentials`, `ca.pem`, `config`, `truststore.p12`).
   - Host `${HOME}/.aws/emulator` is mounted read-write to `aws-emulator` and read-only (`:ro`) to `aws-emulator-ui` (`STACKPORT_AWS_EMULATOR_DIR=/home/emulator/.aws/emulator`). Never hardcode host usernames in `docker-compose.yml`.

3. **Terraform Module Constraints (`aws-local-kit/`):**
   - **Never place a `provider "aws"` block inside `aws-local-kit/`.** Child modules containing provider blocks break consumer `count`, `for_each`, and `depends_on` usage. Keep `aws-local-kit` strictly as a pure data/output helper module.
   - Local mode activation relies exclusively on `terraform.workspace == "local"`. When `is_local` is `false`, `endpoint`, `shared_credentials_files`, and `custom_ca_bundle` must evaluate to `null` so Terraform falls back cleanly to standard AWS behavior.

## Quick Start & Verification

### Build and Start
```bash
make up
```

### Verify Health & Generated Artifacts
```bash
# Confirm emulator health endpoint responds using the generated CA bundle
curl --cacert ~/.aws/emulator/9297/ca.pem --fail https://127.0.0.1:9297/__admin/health

# Confirm credentials and TLS files exist
ls -la ~/.aws/emulator/9297/
```

### Validate Terraform Module Changes
```bash
terraform init -backend=false
terraform validate
```

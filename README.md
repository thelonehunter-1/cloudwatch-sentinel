# CloudWatch Sentinel

**An event-driven AWS infrastructure monitoring and incident diagnostics platform built with CloudWatch, Lambda, EventBridge, SNS, DynamoDB, Terraform, and GitHub Actions.**

CloudWatch Sentinel monitors an Ubuntu EC2 instance, detects infrastructure health issues, automatically collects diagnostic information, sends email notifications, and maintains an incident history.

The project demonstrates AWS operations, serverless automation, Infrastructure as Code, IAM security, remote Terraform state management, and CI/CD using GitHub Actions with AWS OIDC authentication.

---

## Architecture

```mermaid
flowchart TB
    subgraph MON["1. Runtime Monitoring & Incident Response"]
        EC2["Amazon EC2<br/>Ubuntu Instance"]
        AGENT["CloudWatch Agent"]
        CW["Amazon CloudWatch"]
        ALARMS["CloudWatch Alarms<br/>CPU / Memory / Disk"]
        EB["Amazon EventBridge"]
        LAMBDA["AWS Lambda<br/>Sentinel-Diagnostics"]
        DDB[("Amazon DynamoDB<br/>Sentinel-Incidents")]
        SNS["Amazon SNS<br/>Sentinel-Alerts"]
        EMAIL["Email Notifications"]

        EC2 -->|"CPU metrics"| CW
        EC2 --> AGENT
        AGENT -->|"Memory & disk metrics"| CW
        CW --> ALARMS
        ALARMS -->|"Alarm state-change events"| EB
        ALARMS -->|"Direct alarm notifications"| SNS
        EB -->|"Matching ALARM events"| LAMBDA
        LAMBDA -->|"Query EC2 instance and status information"| EC2
        LAMBDA -->|"Record incident & status"| DDB
        LAMBDA -->|"Publish diagnostic report"| SNS
        SNS --> EMAIL
    end

    subgraph DELIVERY["2. CI/CD & Secure Deployment"]
        GH["GitHub Repository"]
        ACTIONS["GitHub Actions"]
        OIDC["GitHub OIDC Identity"]
        STS["AWS Security Token Service"]
        ROLE["Restricted IAM Deployment Role"]

        GH --> ACTIONS
        ACTIONS -->|"Request OIDC token"| OIDC
        OIDC -->|"Federated authentication"| STS
        STS -->|"Assume role credentials"| ROLE
        ROLE -->|"Authorized code deployment"| LAMBDA
        ACTIONS -.->|"Terraform fmt & validate only"| GH
    end

    subgraph IAC["3. Infrastructure as Code"]
        TF["Terraform Configuration"]
        S3[("Amazon S3<br/>Encrypted Remote State")]
        AWS["AWS Infrastructure"]

        TF -.->|"Infrastructure configuration (not applied by CI)"| AWS
        TF <-->|"State read / write & locking"| S3
    end
```
### Incident workflow

1. CloudWatch monitors CPU, memory, and disk utilization.
2. When a configured alarm enters the `ALARM` state, EventBridge matches the state-change event.
3. EventBridge invokes the `Sentinel-Diagnostics` Lambda function.
4. Lambda records the incident in DynamoDB using the EventBridge event ID.
5. Lambda collects EC2 instance and system status information.
6. Lambda publishes a diagnostic report through SNS.
7. Lambda independently updates the incident and diagnostic execution status in DynamoDB.

Duplicate event IDs are rejected using a conditional DynamoDB write.

## AWS services

| Service | Purpose |
|---|---|
| Amazon EC2 | Hosts the monitored Ubuntu instance |
| CloudWatch Agent | Collects memory and disk metrics |
| Amazon CloudWatch | Monitors metrics and evaluates alarms |
| Amazon EventBridge | Routes alarm state-change events |
| AWS Lambda | Collects diagnostics and sends reports |
| Amazon SNS | Delivers email notifications |
| Amazon DynamoDB | Stores incident history |
| Amazon S3 | Stores Terraform remote state |
| AWS IAM | Controls service and deployment permissions |
| Terraform | Manages AWS infrastructure |

## Monitoring configuration

Three CloudWatch alarms are configured:

- `Sentinel-High-CPU` — CPU utilization above 80%.
- `Sentinel-High-Memory` — memory utilization above 80%.
- `Sentinel-High-Disk` — root filesystem utilization above 80%.

Memory and disk metrics are collected by the CloudWatch Agent at 60-second intervals.

Alarm notifications are delivered through SNS. EventBridge separately routes matching alarm state changes to the diagnostics Lambda function.

## Incident tracking and diagnostics

The `Sentinel-Diagnostics` Lambda function:

- Processes CloudWatch alarm state-change events delivered by EventBridge.
- Uses the EventBridge event ID as the incident identifier, falling back to the Lambda invocation request ID if the event ID is unavailable.
- Prevents duplicate event processing with a conditional DynamoDB write.
- Collects EC2 and system diagnostic information.
- Publishes a diagnostic report through SNS.
- Marks the incident as `COMPLETED` when SNS accepts the notification request, even if diagnostic collection failed. This does not guarantee email delivery.

The project has been tested with a synthetic event and a real CloudWatch alarm transition.

**Automation scope:** The system detects and diagnoses issues and sends notifications. It does not automatically reboot, stop, or terminate EC2 instances.

## Infrastructure as Code

Terraform manages the existing AWS infrastructure. Existing resources were imported into Terraform state rather than recreated.

Terraform remote state is stored in a private S3 bucket with:

- Versioning enabled.
- Server-side encryption.
- Public access blocked.
- HTTPS-only bucket policy.
- Native S3 state locking using `use_lockfile`.

The S3 backend was bootstrapped separately.

Terraform CI initializes with `-backend=false` to validate configuration without accessing or modifying the production remote state.

## CI/CD with GitHub Actions

Two GitHub Actions workflows are configured.

### Lambda deployment workflow

File: `.github/workflows/deploy-lambda.yml`

Triggered by pushes to `main` that modify files under `lambda/` or the deployment workflow itself.

Pipeline:

1. Checks out the repository.
2. Sets up Python 3.12.
3. Compiles the Lambda Python source.
4. Packages the Lambda deployment ZIP.
5. Authenticates to AWS using GitHub Actions OIDC.
6. Updates the `Sentinel-Diagnostics` Lambda function.
7. Waits for the deployment to complete.
8. Verifies the Lambda function configuration.

### Terraform CI workflow

File: `.github/workflows/terraform-ci.yml`

Triggered by relevant pushes and pull requests targeting `main`.

Pipeline:

1. Checks out the repository.
2. Sets up Terraform.
3. Sets up Python and packages the Lambda source required by Terraform validation.
4. Checks Terraform formatting.
5. Initializes Terraform with the backend disabled.
6. Validates the Terraform configuration.

This workflow validates Terraform configuration; it does not apply infrastructure changes.

### AWS OIDC authentication

GitHub Actions assumes a dedicated AWS IAM role using OpenID Connect rather than storing long-lived AWS access keys in GitHub secrets.

The deployment role is restricted to the repository's `main` branch and has permissions limited to:

- `lambda:UpdateFunctionCode`
- `lambda:GetFunctionConfiguration`

The role cannot modify EC2, IAM, DynamoDB, SNS, or Terraform infrastructure.

## Security

- Lambda uses a dedicated IAM execution role.
- Lambda permissions are restricted to its required operations.
- Lambda does not have EC2 reboot, stop, or terminate permissions.
- GitHub Actions uses OIDC authentication rather than static AWS credentials.
- The GitHub deployment role is restricted to the intended repository and branch.
- Terraform state is stored in a private, encrypted S3 bucket.
- Terraform state, deployment packages, Python bytecode, and local credentials are excluded from Git.

## Validation and testing

The following checks and tests have been performed:

- Verified CloudWatch alarm configuration and state.
- Verified SNS email delivery.
- Invoked Lambda with a synthetic alarm event.
- Verified incident creation and completion in DynamoDB.
- Tested duplicate-event handling.
- Tested the CloudWatch → EventBridge → Lambda integration using a real alarm transition.
- Verified Terraform state migration to S3.
- Confirmed Terraform reported no infrastructure changes during the plan check.
- Validated Terraform formatting and configuration.
- Configured GitHub Actions Lambda deployment using OIDC.
- Configured Terraform CI validation without accessing the production backend.

## Known limitations

- Duplicate-event protection is based on EventBridge event IDs.
- DynamoDB and SNS do not share a transaction. A failure between incident recording, notification, and status updates can require manual investigation.
- If SNS publishing succeeds but the final DynamoDB status update fails, a retry can be rejected as a duplicate, leaving the incident record incomplete. Manual investigation or recovery may be required.
- The project collects diagnostics and sends notifications; it does not automatically remediate infrastructure problems.
- Alarm thresholds are demonstration settings and should be tuned for production workloads.
- Terraform CI validates configuration but does not deploy infrastructure.

## Project structure

```text
cloudwatch-sentinel/
├── .github/
│   └── workflows/
│       ├── deploy-lambda.yml
│       └── terraform-ci.yml
├── lambda/
│   └── sentinel_lambda.py
├── terraform/
│   ├── alarms.tf
│   ├── data.tf
│   ├── dynamodb.tf
│   ├── eventbridge.tf
│   ├── iam.tf
│   ├── lambda.tf
│   ├── main.tf
│   ├── sns.tf
│   ├── subscription.tf
│   └── .terraform.lock.hcl
├── .gitignore
└── README.md
```

## Future improvements

- Add operational dashboards for incident trends and infrastructure health.
- Improve retry and recovery handling for partially completed incidents.
- Add structured logging and more detailed diagnostic data.
- Introduce automated tests for Lambda event processing.
- Extend monitoring to additional EC2 instances and infrastructure components.
- Add controlled Terraform deployment through a separately approved workflow.

## Technologies

- AWS EC2
- Amazon CloudWatch and CloudWatch Agent
- AWS Lambda (Python 3.12)
- Amazon EventBridge
- Amazon SNS
- Amazon DynamoDB
- Amazon S3
- AWS IAM and OIDC
- Terraform
- GitHub Actions
- Linux and Bash

## Deployment region

AWS Region: `ap-southeast-2` (Asia Pacific — Sydney).

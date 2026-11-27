# CloudWatch Sentinel

**Automated AWS infrastructure monitoring, diagnostics, and incident tracking using CloudWatch, Lambda, EventBridge, SNS, DynamoDB, and Terraform.**

CloudWatch Sentinel monitors an EC2 instance, detects infrastructure health issues, automatically collects diagnostic information, sends email notifications, and maintains an incident history.

The project demonstrates AWS monitoring, event-driven automation, Infrastructure as Code, IAM security, remote Terraform state management, and serverless operations.

---

## Architecture

```mermaid
flowchart TD
    EC2[EC2 Ubuntu Instance]
    Agent[CloudWatch Agent]
    CW[Amazon CloudWatch]
    Alarms[CPU / Memory / Disk Alarms]
    EB[Amazon EventBridge]
    Lambda[AWS Lambda Diagnostics]
    DDB[(Amazon DynamoDB)]
    SNS[Amazon SNS]
    Email[Email Notifications]

    EC2 --> Agent
    Agent -->|Memory and disk metrics| CW
    EC2 -->|CPU metrics| CW
    CW --> Alarms
    Alarms -->|ALARM state change| EB
    EB --> Lambda
    Lambda -->|Collect EC2 diagnostics| EC2
    Lambda -->|Record incident| DDB
    Lambda -->|Publish diagnostic report| SNS
    Alarms -->|Alarm notifications| SNS
    SNS --> Email


```
### Incident workflow

1. CloudWatch monitors CPU, memory, and disk utilization.
2. When a configured alarm enters the `ALARM` state, EventBridge matches the event.
3. EventBridge invokes the `Sentinel-Diagnostics` Lambda function.
4. Lambda records the incident in DynamoDB using the EventBridge event ID.
5. Lambda collects EC2 instance and system status information.
6. Lambda publishes a diagnostic report through SNS.
7. DynamoDB is updated with the workflow and diagnostic status.

Duplicate event IDs are rejected using a conditional DynamoDB write.

### AWS services

| Service | Purpose |
|---|---|
| Amazon EC2 | Hosts the monitored Ubuntu instance |
| CloudWatch Agent | Collects memory and disk metrics |
| Amazon CloudWatch | Monitors metrics and evaluates alarms |
| Amazon EventBridge | Routes alarm state-change events |
| AWS Lambda | Collects diagnostics and sends reports |
| Amazon SNS | Delivers email notifications |
| Amazon DynamoDB | Stores incident history |
| Terraform | Manages AWS infrastructure |
| Amazon S3 | Stores encrypted Terraform remote state |

### Monitoring configuration

Three CloudWatch alarms are configured:

- `Sentinel-High-CPU` — CPU utilization above 80%.
- `Sentinel-High-Memory` — memory utilization above 80%.
- `Sentinel-High-Disk` — root filesystem utilization above 80%.

Memory and disk metrics are collected by the CloudWatch Agent at 60-second intervals.

### Infrastructure as Code

Terraform manages the existing AWS infrastructure. Resources were imported into Terraform state rather than recreated.

Terraform state is stored in a private S3 bucket with:

- Versioning enabled.
- Server-side encryption.
- Public access blocked.
- HTTPS-only bucket policy.
- Native S3 state locking.

The backend bucket was bootstrapped separately.

### Security

- Lambda uses a dedicated IAM execution role.
- Lambda permissions are limited to required diagnostic, DynamoDB, and SNS actions.
- Lambda does not have EC2 reboot, stop, or terminate permissions.
- Terraform state is stored in a private, encrypted S3 bucket.
- Deployment packages and Terraform state files are excluded from Git.

### Known limitations

- Duplicate-event protection is based on EventBridge event IDs.
- DynamoDB and SNS do not share a transaction. A failure between recording an incident and completing notification can require manual investigation.
- The project collects diagnostics and sends notifications; it does not automatically remediate infrastructure problems.
- Alarm thresholds are demonstration settings and should be tuned for production workloads.

### Project structure

```text
cloudwatch-sentinel/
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

### Validation performed

- Verified CloudWatch alarm configuration and state.
- Tested SNS email delivery.
- Invoked Lambda with a synthetic alarm event.
- Verified incident creation and completion in DynamoDB.
- Tested duplicate-event handling.
- Tested CloudWatch → EventBridge → Lambda integration.
- Verified Terraform state migration to S3.
- Confirmed that `terraform plan` reports no infrastructure changes.

### Future improvements

- GitHub Actions CI/CD.
- AWS IAM OIDC integration for GitHub Actions.
- Improved retry and recovery handling for partially completed incidents.
- Additional monitoring and operational dashboards.

### Region

AWS Region: `ap-southeast-2` (Asia Pacific — Sydney).

GitHub Actions CI/CD is the next development milestone.

```

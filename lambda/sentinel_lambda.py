import os
import boto3
from datetime import datetime, timezone
from botocore.exceptions import ClientError

REGION = os.environ.get("AWS_REGION", "ap-southeast-2")
SNS_TOPIC_ARN = os.environ["SNS_TOPIC_ARN"]
TARGET_INSTANCE_ID = os.environ.get("TARGET_INSTANCE_ID", "")

ec2 = boto3.client("ec2", region_name=REGION)
sns = boto3.client("sns", region_name=REGION)

dynamodb = boto3.resource("dynamodb", region_name=REGION)
incidents_table = dynamodb.Table("Sentinel-Incidents")


def find_instance_id(obj):
    """Find an EC2 instance ID in CloudWatch alarm dimensions."""
    if isinstance(obj, dict):
        for key, value in obj.items():
            if key == "InstanceId" and isinstance(value, str):
                if value.startswith("i-"):
                    return value

            result = find_instance_id(value)
            if result:
                return result

    elif isinstance(obj, list):
        for item in obj:
            result = find_instance_id(item)
            if result:
                return result

    return None


def lambda_handler(event, context):
    detail = event.get("detail", {})
    state = detail.get("state", {}).get("value", "UNKNOWN")
    alarm_name = detail.get("alarmName", "Unknown alarm")

    if state != "ALARM":
        print(f"Ignoring alarm state: {state}")
        return {"status": "ignored", "state": state}

    instance_id = (
        find_instance_id(detail.get("configuration", {}))
        or find_instance_id(detail)
        or TARGET_INSTANCE_ID
    )

    event_id = event.get("id") or context.aws_request_id
    reason = detail.get("state", {}).get("reason", "Not provided")
    event_time = event.get(
        "time", datetime.now(timezone.utc).isoformat()
    )

    incident = {
        "event_id": event_id,
        "alarm_name": alarm_name,
        "alarm_state": state,
        "reason": reason,
        "instance_id": instance_id or "Not identified",
        "region": REGION,
        "event_time": event_time,
        "received_at": datetime.now(timezone.utc).isoformat(),
        "event_status": "ALARM_RECEIVED"
    }

    # Record the event once. Duplicate EventBridge deliveries are ignored.
    try:
        incidents_table.put_item(
            Item=incident,
            ConditionExpression="attribute_not_exists(event_id)"
        )

    except ClientError as exc:
        error_code = exc.response.get("Error", {}).get("Code")

        if error_code == "ConditionalCheckFailedException":
            print(f"Duplicate event ignored: {event_id}")
            return {
                "status": "duplicate_ignored",
                "event_id": event_id,
                "alarm": alarm_name
            }

        raise

    diagnostic_status = "SKIPPED"
    diagnostic_error = None

    report = [
        "CLOUDWATCH SENTINEL - DIAGNOSTIC REPORT",
        "",
        f"Event ID: {event_id}",
        f"Alarm: {alarm_name}",
        f"Alarm state: {state}",
        f"Reason: {reason}",
        f"Instance ID: {instance_id or 'Not identified'}",
        f"Region: {REGION}",
        "",
        "INCIDENT HISTORY",
        "Incident successfully recorded in DynamoDB.",
        ""
    ]

    if instance_id:
        try:
            instances = ec2.describe_instances(
                InstanceIds=[instance_id]
            )

            found = False

            for reservation in instances.get("Reservations", []):
                for instance in reservation.get("Instances", []):
                    found = True
                    report.extend([
                        "EC2 INSTANCE DETAILS",
                        f"State: {instance.get('State', {}).get('Name', 'Unknown')}",
                        f"Instance type: {instance.get('InstanceType', 'Unknown')}",
                        f"Availability zone: {instance.get('Placement', {}).get('AvailabilityZone', 'Unknown')}",
                        ""
                    ])

            if not found:
                report.append("EC2 instance details were not returned.")

            statuses = ec2.describe_instance_status(
                InstanceIds=[instance_id],
                IncludeAllInstances=True
            )

            status_list = statuses.get("InstanceStatuses", [])

            if status_list:
                status = status_list[0]
                report.extend([
                    "EC2 STATUS CHECKS",
                    f"Instance status: {status.get('InstanceStatus', {}).get('Status', 'Unknown')}",
                    f"System status: {status.get('SystemStatus', {}).get('Status', 'Unknown')}",
                    ""
                ])
            else:
                report.append("EC2 status checks are not available yet.")

            diagnostic_status = "SUCCESS"

        except Exception as exc:
            diagnostic_status = "FAILED"
            diagnostic_error = str(exc)
            report.append(
                f"EC2 diagnostic lookup failed: {diagnostic_error}"
            )

    else:
        report.append("No EC2 instance ID could be identified.")
        diagnostic_error = "No EC2 instance ID could be identified."

    report.extend([
        "",
        f"Diagnostic status: {diagnostic_status}",
        "AUTOMATED ACTION: Diagnostics only.",
        "No reboot, stop, or termination action was performed."
    ])

    message = "\n".join(report)

    # If email publishing fails, record the failure before raising the error.
    try:
        sns.publish(
            TopicArn=SNS_TOPIC_ARN,
            Subject=f"Sentinel Diagnostic: {alarm_name}"[:100],
            Message=message
        )

    except Exception as exc:
        failure_reason = str(exc)[:1000]

        try:
            incidents_table.update_item(
                Key={"event_id": event_id},
                UpdateExpression=(
                    "SET #status = :failed, "
                    "diagnostics_status = :diag, "
                    "failure_stage = :stage, "
                    "failure_reason = :reason, "
                    "failed_at = :failed_at"
                ),
                ExpressionAttributeNames={
                    "#status": "event_status"
                },
                ExpressionAttributeValues={
                    ":failed": "FAILED",
                    ":diag": diagnostic_status,
                    ":stage": "SNS_NOTIFICATION",
                    ":reason": failure_reason,
                    ":failed_at": datetime.now(timezone.utc).isoformat()
                },
                ConditionExpression="attribute_exists(event_id)"
            )
        except Exception as update_exc:
            print(f"Could not record SNS failure in DynamoDB: {update_exc}")

        raise

    # Email was published successfully. Mark the incident completed.
    incidents_table.update_item(
        Key={"event_id": event_id},
        UpdateExpression=(
            "SET #status = :completed, "
            "diagnostics_status = :diag, "
            "completed_at = :completed_at"
        ),
        ExpressionAttributeNames={
            "#status": "event_status"
        },
        ExpressionAttributeValues={
            ":completed": "COMPLETED",
            ":diag": diagnostic_status,
            ":completed_at": datetime.now(timezone.utc).isoformat()
        },
        ConditionExpression="attribute_exists(event_id)"
    )

    if diagnostic_error:
        print(f"Diagnostic lookup issue: {diagnostic_error}")

    print(message)

    return {
        "status": "completed",
        "event_id": event_id,
        "alarm": alarm_name,
        "instance_id": instance_id,
        "diagnostics_status": diagnostic_status
    }

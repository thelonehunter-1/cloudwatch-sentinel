resource "aws_sns_topic_subscription" "sentinel_email" {
  topic_arn                       = aws_sns_topic.sentinel_alerts.arn
  protocol                        = "email"
  endpoint                        = "babum042@gmail.com"
  confirmation_timeout_in_minutes = 1
  endpoint_auto_confirms          = false

  lifecycle {
    ignore_changes = [
      confirmation_timeout_in_minutes,
      endpoint_auto_confirms
    ]
  }
}

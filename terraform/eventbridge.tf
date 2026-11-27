resource "aws_cloudwatch_event_rule" "sentinel_alarm_trigger" {
  name        = "Sentinel-Alarm-Trigger"
  description = "Triggers Sentinel diagnostics when a monitored CloudWatch alarm enters ALARM"

  event_pattern = jsonencode({
    source        = ["aws.cloudwatch"]
    "detail-type" = ["CloudWatch Alarm State Change"]

    detail = {
      alarmName = [
        "Sentinel-High-CPU",
        "Sentinel-High-Memory",
        "Sentinel-High-Disk"
      ]

      state = {
        value = ["ALARM"]
      }
    }
  })
}

resource "aws_cloudwatch_event_target" "sentinel_diagnostics" {
  rule      = aws_cloudwatch_event_rule.sentinel_alarm_trigger.name
  target_id = "SentinelDiagnostics"
  arn       = "arn:aws:lambda:ap-southeast-2:803817393192:function:Sentinel-Diagnostics"
}

resource "aws_lambda_permission" "allow_eventbridge_sentinel" {
  statement_id  = "AllowEventBridgeSentinelAlarm"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.sentinel_diagnostics.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.sentinel_alarm_trigger.arn
}

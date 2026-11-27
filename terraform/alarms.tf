resource "aws_cloudwatch_metric_alarm" "sentinel_high_cpu" {
  alarm_name          = "Sentinel-High-CPU"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  treat_missing_data  = "missing"

  dimensions = {
    InstanceId = "i-03f5832d7ae5d3f0d"
  }

  alarm_actions = [
    "arn:aws:sns:ap-southeast-2:803817393192:Sentinel-Alerts"
  ]

  actions_enabled = true
}

resource "aws_cloudwatch_metric_alarm" "sentinel_high_memory" {
  alarm_name          = "Sentinel-High-Memory"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "mem_used_percent"
  namespace           = "CWAgent"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  treat_missing_data  = "missing"

  dimensions = {
    InstanceId = "i-03f5832d7ae5d3f0d"
  }

  alarm_actions = [
    "arn:aws:sns:ap-southeast-2:803817393192:Sentinel-Alerts"
  ]

  actions_enabled = true
}

resource "aws_cloudwatch_metric_alarm" "sentinel_high_disk" {
  alarm_name          = "Sentinel-High-Disk"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "disk_used_percent"
  namespace           = "CWAgent"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  treat_missing_data  = "missing"

  dimensions = {
    InstanceId = "i-03f5832d7ae5d3f0d"
    path       = "/"
    device     = "nvme0n1p1"
    fstype     = "ext4"
  }

  alarm_actions = [
    "arn:aws:sns:ap-southeast-2:803817393192:Sentinel-Alerts"
  ]

  actions_enabled = true
}

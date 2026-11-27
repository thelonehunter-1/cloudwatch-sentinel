resource "aws_iam_role" "sentinel_lambda_execution" {
  name = "Sentinel-Lambda-Execution-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "sentinel_lambda_basic" {
  role       = aws_iam_role.sentinel_lambda_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "sentinel_diagnostics_sns" {
  name = "Sentinel-Diagnostics-And-SNS"
  role = aws_iam_role.sentinel_lambda_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ReadEC2Diagnostics"
        Effect = "Allow"
        Action = [
          "ec2:DescribeInstances",
          "ec2:DescribeInstanceStatus"
        ]
        Resource = "*"
      },
      {
        Sid      = "PublishSentinelNotifications"
        Effect   = "Allow"
        Action   = "sns:Publish"
        Resource = "arn:aws:sns:ap-southeast-2:803817393192:Sentinel-Alerts"
      }
    ]
  })
}

resource "aws_iam_role_policy" "sentinel_dynamodb_incidents" {
  name = "Sentinel-DynamoDB-Incidents"
  role = aws_iam_role.sentinel_lambda_execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "WriteAndUpdateSentinelIncidentRecords"
        Effect = "Allow"
        Action = [
          "dynamodb:PutItem",
          "dynamodb:UpdateItem"
        ]
        Resource = "arn:aws:dynamodb:ap-southeast-2:803817393192:table/Sentinel-Incidents"
      }
    ]
  })
}

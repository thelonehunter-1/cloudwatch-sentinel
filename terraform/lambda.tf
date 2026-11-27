resource "aws_lambda_function" "sentinel_diagnostics" {
  function_name = "Sentinel-Diagnostics"
  role          = "arn:aws:iam::803817393192:role/Sentinel-Lambda-Execution-Role"
  runtime       = "python3.12"
  handler       = "sentinel_lambda.lambda_handler"

  filename         = "${path.module}/../lambda/sentinel_lambda.zip"
  source_code_hash = filebase64sha256("${path.module}/../lambda/sentinel_lambda.zip")

  timeout     = 30
  memory_size = 128

  environment {
    variables = {
      SNS_TOPIC_ARN      = "arn:aws:sns:ap-southeast-2:803817393192:Sentinel-Alerts"
      TARGET_INSTANCE_ID = "i-03f5832d7ae5d3f0d"
    }
  }

  lifecycle {
    ignore_changes = [
      filename,
      source_code_hash,
      publish
    ]
  }
}

resource "aws_dynamodb_table" "sentinel_incidents" {
  name         = "Sentinel-Incidents"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "event_id"

  attribute {
    name = "event_id"
    type = "S"
  }
}

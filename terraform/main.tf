terraform {
  required_version = ">= 1.5.0"

  backend "s3" {
    bucket       = "cloudwatch-sentinel-tfstate-803817393192-ap-southeast-2"
    key          = "cloudwatch-sentinel/terraform.tfstate"
    region       = "ap-southeast-2"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "ap-southeast-2"
}

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

# Primary AWS region
provider "aws" {
  region = "us-east-1"
}

# Secondary AWS region for replication
provider "aws" {
  alias  = "replica"
  region = "us-west-2"
}

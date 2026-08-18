# =============================================================================
# Terraform Backend Configuration
# =============================================================================
# Stores Terraform state in S3 with DynamoDB locking.
# Update the bucket and DynamoDB table names to match your setup.

terraform {
  backend "s3" {
    bucket         = "aws-saa-lab-dev-tf-state-714757906623"
    key            = "full-architecture/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "aws-saa-lab-dev-terraform-lock"
  }
}

# Deployment guide

This guide explains how to provision the platform, connect the frontend, and validate the deployed services.

## Prerequisites

Before deploying, make sure you have:
- AWS CLI configured with valid credentials
- Terraform installed and available in your shell
- access to an AWS account with permission to create IAM, VPC, Lambda, API Gateway, RDS, ElastiCache, CloudFront, S3, and WAF resources
- a supported AWS region configured for deployment

## Project configuration

The main Terraform configuration is located in `terraform/`.

Review the variables in `terraform/variables.tf` before running terraform:

- `region` - AWS region
- `project_name` - unique project prefix
- `environment` - stage name such as `dev`, `staging`, or `prod`
- `db_name` - Aurora database name

## Deploy

From the repository root:

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

If you want to keep the deployment more explicit for an environment:

```bash
terraform apply -var="environment=prod" -var="project_name=serverless-ecommerce"
```

## Output values

After a successful apply, request Terraform output:

```bash
terraform output
```

The outputs include:
- Cognito pool ID and app client ID
- API base URL and product/order endpoints
- Aurora endpoint details
- Redis endpoint
- SNS topic ARN and SQS queue URLs
- CloudFront URL
- WAF ID

These values are needed for the frontend configuration.

## Configure the frontend

Edit `assets/frontend/config.js` using the output values:

```js
window.APP_CONFIG = {
  region: "us-east-1",
  userPoolId: "YOUR_USER_POOL_ID",
  userPoolClientId: "YOUR_APP_CLIENT_ID",
  apiUrl: "https://YOUR_API_ID.execute-api.us-east-1.amazonaws.com/prod",
  projectName: "Manara E-Commerce"
};
```

You can replace the placeholder values with output from Terraform.

## Upload the frontend

Sync the storefront to the frontend S3 bucket:

```bash
aws s3 sync ./assets/frontend s3://<frontend-bucket-name> --delete
```

Invalidate CloudFront cache after changes:

```bash
aws cloudfront create-invalidation \
  --distribution-id <cloudfront-distribution-id> \
  --paths "/*"
```

## Create a test user

Create a Cognito user for testing the auth flow:

```bash
aws cognito-idp sign-up \
  --client-id <app_client_id> \
  --username testuser@example.com \
  --password "Test1234!"

aws cognito-idp admin-confirm-sign-up \
  --user-pool-id <user_pool_id> \
  --username testuser@example.com
```

## Validate the API

Get a token and call the protected endpoint:

```bash
TOKEN=$(aws cognito-idp initiate-auth \
  --client-id <app_client_id> \
  --auth-flow USER_PASSWORD_AUTH \
  --auth-parameters USERNAME=testuser@example.com,PASSWORD="Test1234!" \
  --query 'AuthenticationResult.IdToken' \
  --output text)

curl -H "Authorization: $TOKEN" \
  https://<api_id>.execute-api.<region>.amazonaws.com/prod/products
```

## Teardown

When the lab or demo is complete:

```bash
cd terraform
terraform destroy
```

This removes the AWS resources created by the infrastructure code.

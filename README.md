# Manara Saa C03 Project

A serverless e-commerce platform built on AWS to demonstrate a production-style architecture for authentication, API exposure, transactional data, asynchronous processing, caching, security, and monitoring.

This repository is intended for learning and hands-on architecture work, especially around the AWS Certified Solutions Architect Associate domains.

## Project Architecture


![Architecture](assets/architecture.png)


## What the app does

- Users sign in with Cognito credentials
- The frontend fetches products via the protected `/products` endpoint
- Customers place orders through `/orders`
- Orders are pushed to an SQS queue for downstream processing
- A Lambda processes payment-related logic and publishes notifications
- CloudFront serves the static frontend from S3
- WAF and CloudWatch provide security and alarm coverage

## Repository layout

- `terraform/` - AWS infrastructure as code
- `lambda/` - Lambda source code
- `assets/frontend/` - lightweight storefront UI
- `setup/` - Terraform setup artifacts and notes
- `docs/` - deeper architecture, deployment, and operations documentation

## Quick start

1. Configure AWS credentials.
2. Review and adjust Terraform variables in `terraform/variables.tf`.
3. Deploy the environment:

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

4. Retrieve outputs:

```bash
terraform output
```

5. Configure the frontend with the generated Cognito and API values in `assets/frontend/config.js`.
6. Upload the storefront to S3 and invalidate CloudFront cache if needed.

## Documentation

- [docs/architecture.md](docs/architecture.md) - solution overview, request flows, and design reasoning
- [docs/deployment.md](docs/deployment.md) - prerequisites, deployment steps, and validation

## Cleanup

```bash
cd terraform
terraform destroy
```

This removes the deployed AWS resources used by the project.

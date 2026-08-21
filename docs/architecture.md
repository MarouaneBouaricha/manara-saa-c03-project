# Architecture overview

This project implements a serverless e-commerce platform on AWS with a clear separation between user-facing frontend, protected API, business logic, and data processing.

## High-level design
The application is designed around a layered, event-driven architecture:

- static frontend is hosted from Amazon S3 and distributed through CloudFront
- Cognito handles user authentication and access control
- API Gateway exposes protected endpoints for product browsing and ordering
- Lambda functions implement business logic and backend processing
- Aurora PostgreSQL stores transactional order and catalog data
- ElastiCache Redis reduces repeated reads and improves performance
- SQS decouples order intake from full payment and fulfillment processing
- SNS publishes order-related notifications
- WAF and CloudWatch protect and monitor the platform

## Component responsibilities

### Frontend layer

The frontend is a lightweight JavaScript application under `assets/frontend/`.

Responsibilities:
- sign in using Amazon Cognito
- fetch products from the API Gateway `/products` route
- create orders via the `/orders` route
- display cart state and basic user interactions

### Authentication and access

Amazon Cognito provides:
- user registration and sign-in
- token-based access for API calls
- integration with API Gateway custom authorizers

The API Gateway methods are configured with Cognito user-pool authorization.

### API layer

API Gateway routes the application traffic:
- `GET /products` -> product lookup Lambda
- `POST /orders` -> create-order Lambda

The API is regional, and the stage is configured as `prod` by default. Lambda integration is set as AWS proxy integration.

### Business logic

The Lambda functions currently support the demo flow:

- `get_products` reads product data and can use Redis before falling back to the database path
- `create_order` accepts order payloads and sends them to SQS
- `process_payment` is triggered by the SQS queue and performs downstream processing, such as payment handling and notifications

### Data and cache

- Aurora PostgreSQL is used as the durable transactional store
- Redis is used for quick reads and caching of product queries
- SQS provides decoupling and retry behavior via a dead-letter queue
- SNS enables order notifications or downstream event fan-out

### Security and observability

The project includes:
- WAF with managed rule sets and rate limiting
- CloudFront distribution for edge delivery
- CloudWatch alarms for API errors, DLQ backlog, Aurora CPU, and Lambda errors
- VPC isolation for Lambdas, Aurora, and ElastiCache

## Request flow

### Product browsing

1. User signs in with Cognito
2. Browser sends the JWT in the Authorization header
3. API Gateway validates the token against the Cognito user pool
4. The Lambda reads product catalog data
5. Redis is checked first for a cache hit
6. Successful results are returned to the browser

### Order creation

1. User adds products and submits an order
2. API Gateway receives the request with the Cognito token
3. `create_order` builds the order payload
4. The order is sent to the SQS queue
5. `process_payment` consumes the queue message
6. The process handler emits notifications and records processing outcomes

### Secrets Manager usage in this project

- Terraform now generates a random password and stores DB credentials in a Secrets Manager secret: `aws_secretsmanager_secret.db_creds`.
- The secret is seeded with a JSON object containing `username`, `password`, `host`, and `dbname`.
- The DB master password for the Aurora cluster is generated with `random_password.db_password` and used for `master_password` on the cluster.
- Each Lambda receives `DB_SECRET_ARN` as an environment variable and is granted `secretsmanager:GetSecretValue` permission via an IAM policy attached to the Lambda role.
- The `get_products` Lambda has been updated to read `DB_SECRET_ARN` at cold start, fetch the secret via the AWS SDK, cache it in memory, and use the secret values (host/dbname) instead of embedding sensitive values in code or environment variables.

Runtime flow

1. Terraform (or another provisioning process) creates the Secrets Manager secret and seeds it with the initial DB credentials.
2. Terraform deploys the Aurora cluster using the generated password.
3. Lambdas are deployed with `DB_SECRET_ARN` in their environment, but without secret plaintext.
4. When a Lambda executes (cold start), it calls Secrets Manager to retrieve the secret and caches it for subsequent warm invocations.
5. The Lambda uses the returned values to open DB connections; when rotation occurs, the next cold start will pick up the new credentials.




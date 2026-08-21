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

## Design strengths

This architecture demonstrates several important AWS design principles:
- serverless scaling with low operational overhead
- asynchronous processing through queueing
- separation of concerns across presentation, API, and business logic
- caching to reduce database load
- security controls built into the platform
- monitoring and alarms to improve operational awareness

## Design trade-offs and better options

The current project is intentionally simple and educational. For a production-grade implementation, better options include:

- externalize database credentials with AWS Secrets Manager
- use a custom domain and ACM certificate instead of default CloudFront and API endpoints
- add API Gateway request/response validation and throttling policies
- isolate environments using separate Terraform workspaces or state backends
- add DynamoDB or a separate transactional services layer if the workload grows
- add X-Ray tracing and stronger CI/CD validation

## Production hardening suggestions

Before production, consider:
- separate dev, staging, and prod infrastructure
- least-privilege IAM review for every Lambda and supporting service
- encryption at rest and in transit for all sensitive data
- backup strategy and recovery testing for Aurora
- regular patching and dependency review for all application code
- audit logs for admin actions and security changes

## Summary

This project is a practical example of a multi-service, serverless e-commerce architecture on AWS. It is useful for learning and architecture validation, and it provides a strong foundation for cases where you want to demonstrate resilience, security, and event-driven processing in a real cloud environment.

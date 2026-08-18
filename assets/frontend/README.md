# Static Frontend for the Serverless E-Commerce Platform

This folder contains a lightweight static storefront that:

- authenticates against Cognito
- loads products from the API Gateway `/products` endpoint
- allows the user to add items to a cart
- submits orders to the `/orders` endpoint

## 1) Configure the app

Edit `config.js` and replace the placeholders with the outputs from Terraform:

```js
window.APP_CONFIG = {
  region: "us-east-1",
  userPoolId: "YOUR_USER_POOL_ID",
  userPoolClientId: "YOUR_APP_CLIENT_ID",
  apiUrl: "https://YOUR_API_ID.execute-api.us-east-1.amazonaws.com/prod",
  projectName: "Manara E-Commerce"
};
```

Typically, you can get these values from:

```bash
terraform output
```

Look for:

- `cognito_user_pool_id`
- `cognito_app_client_id`
- `api_gateway_url`

## 2) Create a Cognito user

Before logging in, create a user in the Cognito User Pool from the AWS console or CLI.

Example CLI:

```bash
aws cognito-idp admin-create-user \
  --user-pool-id YOUR_USER_POOL_ID \
  --username user@example.com \
  --temporary-password 'TempPass123!' \
  --user-attributes Name=email,Value=user@example.com
```

Then sign in using the temporary password and change it the first time.

## 3) Upload the frontend to S3

Upload the contents of this folder to the S3 frontend bucket created by Terraform:

```bash
aws s3 sync ./assets/frontend s3://<frontend-bucket-name> --delete
```

Then invalidate CloudFront cache:

```bash
aws cloudfront create-invalidation \
  --distribution-id <cloudfront-distribution-id> \
  --paths "/*"
```

## 4) Visit the site

Open the CloudFront URL from Terraform output:

```bash
terraform output cloudfront_distribution_url
```

## Notes

This is a demo storefront intended to illustrate the full architecture. The front-end is intentionally minimal and intentionally does not hide the fact that it depends on real Cognito and API Gateway values.

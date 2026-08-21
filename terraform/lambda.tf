# IAM role, policies, archive_file data, Lambda functions, permissions, event mapping, and log groups
resource "aws_iam_role" "lambda_common" {
  name = "${var.project_name}-lambda-common-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Project = var.project_name
  }
}

resource "aws_iam_role_policy_attachment" "lambda_basic" {
  role       = aws_iam_role.lambda_common.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy_attachment" "lambda_vpc" {
  role       = aws_iam_role.lambda_common.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_iam_role_policy" "lambda_services" {
  name = "${var.project_name}-lambda-services"
  role = aws_iam_role.lambda_common.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "SQSAccess"
        Effect = "Allow"
        Action = [
          "sqs:SendMessage",
          "sqs:ReceiveMessage",
          "sqs:DeleteMessage",
          "sqs:GetQueueAttributes"
        ]
        Resource = [
          aws_sqs_queue.orders.arn,
          aws_sqs_queue.orders_dlq.arn
        ]
      },
      {
        Sid    = "SNSAccess"
        Effect = "Allow"
        Action = [
          "sns:Publish"
        ]
        Resource = aws_sns_topic.order_notifications.arn
      },
      {
        Sid    = "S3UploadsAccess"
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject"
        ]
        Resource = "${aws_s3_bucket.uploads.arn}/*"
      }
    ]
  })
}

resource "aws_iam_role_policy" "lambda_read_secrets" {
  name = "${var.project_name}-lambda-read-secrets"
  role = aws_iam_role.lambda_common.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Effect = "Allow",
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret"
        ],
        Resource = [aws_secretsmanager_secret.db_creds.arn]
      }
    ]
  })
}

data "archive_file" "get_products" {
  type        = "zip"
  source_file = "${path.module}/../lambda/get_products.py"
  output_path = "${path.module}/../lambda/get_products.zip"
}

resource "aws_lambda_function" "get_products" {
  filename         = data.archive_file.get_products.output_path
  function_name    = "${var.project_name}-get-products"
  role             = aws_iam_role.lambda_common.arn
  handler          = "get_products.handler"
  source_code_hash = data.archive_file.get_products.output_base64sha256
  runtime          = "python3.12"
  timeout          = 30
  memory_size      = 256

  vpc_config {
    subnet_ids         = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      DB_HOST        = aws_rds_cluster.main.endpoint
      DB_NAME        = var.db_name
      DB_SECRET_ARN  = aws_secretsmanager_secret.db_creds.arn
      REDIS_HOST     = aws_elasticache_replication_group.main.primary_endpoint_address
      REDIS_PORT     = "6379"
      PROJECT_NAME   = var.project_name
    }
  }

  tags = {
    Project  = var.project_name
    Function = "get-products"
  }
}

resource "aws_lambda_permission" "get_products" {
  statement_id  = "AllowAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.get_products.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.main.execution_arn}/*/*"
}

data "archive_file" "create_order" {
  type        = "zip"
  source_file = "${path.module}/../lambda/create_order.py"
  output_path = "${path.module}/../lambda/create_order.zip"
}

resource "aws_lambda_function" "create_order" {
  filename         = data.archive_file.create_order.output_path
  function_name    = "${var.project_name}-create-order"
  role             = aws_iam_role.lambda_common.arn
  handler          = "create_order.handler"
  source_code_hash = data.archive_file.create_order.output_base64sha256
  runtime          = "python3.12"
  timeout          = 30
  memory_size      = 256

  vpc_config {
    subnet_ids         = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      DB_HOST        = aws_rds_cluster.main.endpoint
      DB_NAME        = var.db_name
      DB_SECRET_ARN  = aws_secretsmanager_secret.db_creds.arn
      SQS_QUEUE_URL  = aws_sqs_queue.orders.url
      PROJECT_NAME   = var.project_name
    }
  }

  tags = {
    Project  = var.project_name
    Function = "create-order"
  }
}

resource "aws_lambda_permission" "create_order" {
  statement_id  = "AllowAPIGateway"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.create_order.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.main.execution_arn}/*/*"
}

data "archive_file" "process_payment" {
  type        = "zip"
  source_file = "${path.module}/../lambda/process_payment.py"
  output_path = "${path.module}/../lambda/process_payment.zip"
}

resource "aws_lambda_function" "process_payment" {
  filename         = data.archive_file.process_payment.output_path
  function_name    = "${var.project_name}-process-payment"
  role             = aws_iam_role.lambda_common.arn
  handler          = "process_payment.handler"
  source_code_hash = data.archive_file.process_payment.output_base64sha256
  runtime          = "python3.12"
  timeout          = 60
  memory_size      = 256

  vpc_config {
    subnet_ids         = aws_subnet.private[*].id
    security_group_ids = [aws_security_group.lambda.id]
  }

  environment {
    variables = {
      DB_HOST          = aws_rds_cluster.main.endpoint
      DB_NAME          = var.db_name
      DB_SECRET_ARN    = aws_secretsmanager_secret.db_creds.arn
      SNS_TOPIC_ARN    = aws_sns_topic.order_notifications.arn
      PROJECT_NAME     = var.project_name
    }
  }

  tags = {
    Project  = var.project_name
    Function = "process-payment"
  }
}

resource "aws_lambda_event_source_mapping" "sqs_trigger" {
  event_source_arn = aws_sqs_queue.orders.arn
  function_name    = aws_lambda_function.process_payment.arn
  batch_size       = 10
  enabled          = true
}

resource "aws_cloudwatch_log_group" "get_products" {
  name              = "/aws/lambda/${aws_lambda_function.get_products.function_name}"
  retention_in_days = 7
  tags = { Project = var.project_name }
}

resource "aws_cloudwatch_log_group" "create_order" {
  name              = "/aws/lambda/${aws_lambda_function.create_order.function_name}"
  retention_in_days = 7
  tags = { Project = var.project_name }
}

resource "aws_cloudwatch_log_group" "process_payment" {
  name              = "/aws/lambda/${aws_lambda_function.process_payment.function_name}"
  retention_in_days = 7
  tags = { Project = var.project_name }
}

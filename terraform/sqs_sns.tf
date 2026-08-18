# SQS queues (DLQ + main) and SNS topic
resource "aws_sqs_queue" "orders_dlq" {
  name                      = "${var.project_name}-orders-dlq"
  message_retention_seconds = 1209600

  tags = {
    Project = var.project_name
  }
}

resource "aws_sqs_queue" "orders" {
  name                       = "${var.project_name}-orders"
  visibility_timeout_seconds = 120
  message_retention_seconds  = 86400
  receive_wait_time_seconds  = 10

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.orders_dlq.arn
    maxReceiveCount     = 3
  })

  tags = {
    Project = var.project_name
  }
}

resource "aws_sns_topic" "order_notifications" {
  name = "${var.project_name}-order-notifications"

  tags = {
    Project = var.project_name
  }
}

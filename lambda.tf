resource "aws_iam_role" "lambda_execution" {
  name = "alex-learning-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Service = "lambda.amazonaws.com"
      }

      Action = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
  role       = aws_iam_role.lambda_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}
resource "aws_lambda_function" "learning" {
  function_name = "alex-learning-function"
  role          = aws_iam_role.lambda_execution.arn
  runtime       = "nodejs24.x"
  handler       = "index.handler"

  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256

  memory_size = 128
  timeout     = 5

  depends_on = [
    aws_iam_role_policy_attachment.lambda_basic_execution
  ]
  layers = [
    aws_lambda_layer_version.shared_utils.arn
  ]
  lifecycle {
    ignore_changes = [source_code_hash]
  }
}
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = "${path.module}/src/function"
  output_path = "${path.module}/build/lambda.zip"
}
data "archive_file" "layer_zip" {
  type        = "zip"
  source_dir  = "${path.module}/src/layer"
  output_path = "${path.module}/build/layer.zip"
}
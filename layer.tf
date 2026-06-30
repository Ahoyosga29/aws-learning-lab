resource "aws_lambda_layer_version" "shared_utils" {
  filename            = data.archive_file.layer_zip.output_path
  layer_name          = "alex-learning-shared-utils"
  compatible_runtimes = ["nodejs24.x"]
  source_code_hash    = data.archive_file.layer_zip.output_base64sha256
}
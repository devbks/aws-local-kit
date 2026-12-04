terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.4"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

resource "random_id" "unique_suffix" {
  byte_length = 4
}

# S3 BUCKET
resource "aws_s3_bucket" "file_upload_bucket" {
  bucket = "file-upload-bucket-${random_id.unique_suffix.hex}"
}

resource "aws_s3_bucket_public_access_block" "file_upload_bucket_access" {
  bucket                  = aws_s3_bucket.file_upload_bucket.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# DYNAMODB
resource "aws_dynamodb_table" "upload_file_meta" {
  name         = "file-metadata-${random_id.unique_suffix.hex}"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "fileName"

  attribute {
    name = "fileName"
    type = "S"
  }

  attribute {
    name = "fileType"
    type = "S"
  }

  attribute {
    name = "uploadedAt"
    type = "S"
  }

  attribute {
    name = "fileSize"
    type = "N"
  }

  global_secondary_index {
    name            = "FileTypeUploadedAtIndex"
    hash_key        = "fileType"
    range_key       = "uploadedAt"
    projection_type = "ALL"
  }

  global_secondary_index {
    name            = "FileTypeSizeIndex"
    hash_key        = "fileType"
    range_key       = "fileSize"
    projection_type = "ALL"
  }
}

# ROLE AND POLICIES
resource "aws_iam_role" "s3_metadata_processor_execution_role" {
  name = "s3-metadata-processor-execution-role"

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
}

resource "aws_iam_role_policy_attachment" "s3_metadata_processor_cloudwatch_access" {
  role       = aws_iam_role.s3_metadata_processor_execution_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "s3_read_and_dynamo_write_policy" {
  name = "s3-metadata-processor-s3-read-and-dynamo-write-policy"
  role = aws_iam_role.s3_metadata_processor_execution_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "AllowReadUploadedObject"
        Effect   = "Allow"
        Resource = "${aws_s3_bucket.file_upload_bucket.arn}/*"
        Action = [
          "s3:GetObject"
        ]
        }, {
        Sid      = "AllowInsertMetaDataDynamo"
        Effect   = "Allow"
        Resource = aws_dynamodb_table.upload_file_meta.arn
        Action = [
          "dynamodb:PutItem",
          "dynamodb:UpdateItem"
        ]
      }
    ]
  })
}

# LAMBDA
resource "terraform_data" "s3_metadata_processor_build" {
  provisioner "local-exec" {
    working_dir = path.module
    command     = "pnpm build"
  }
}

data "archive_file" "s3_metadata_processor_bundle" {
  type        = "zip"
  source_file = "${path.module}/dist/index.js"
  output_path = "${path.module}/s3-metadata-processor.zip"

  depends_on = [terraform_data.s3_metadata_processor_build]
}

resource "aws_lambda_function" "s3_metadata_processor" {
  function_name    = "s3-metadata-processor-${random_id.unique_suffix.hex}"
  role             = aws_iam_role.s3_metadata_processor_execution_role.arn
  handler          = "index.handler"
  runtime          = "nodejs22.x"
  filename         = data.archive_file.s3_metadata_processor_bundle.output_path
  source_code_hash = data.archive_file.s3_metadata_processor_bundle.output_base64sha256
  timeout          = 10
  memory_size      = 256

  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.upload_file_meta.name
      # Stop the SDK's lambda-invoke-store from writing globalThis.awslambda.InvokeStore,
      # which throws "object is not extensible" in this runtime.
      AWS_LAMBDA_NODEJS_NO_GLOBAL_AWSLAMBDA = "1"
    }
  }
}

# LAMBDA INVOKE PERMISSIONS
resource "aws_lambda_permission" "allow_s3_file_upload_bucket_invoke_function" {
  statement_id  = "AllowS3FileUploadInvokeFunction"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.s3_metadata_processor.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.file_upload_bucket.arn
}

resource "aws_s3_bucket_notification" "on_s3_file_upload_notification" {
  bucket = aws_s3_bucket.file_upload_bucket.id

  lambda_function {
    lambda_function_arn = aws_lambda_function.s3_metadata_processor.arn
    events              = ["s3:ObjectCreated:*"]
  }

  depends_on = [aws_lambda_permission.allow_s3_file_upload_bucket_invoke_function]
}

# Outputs
output "s3_bucket_name" {
  value = aws_s3_bucket.file_upload_bucket.id
}

output "dynamodb_table_name" {
  value = aws_dynamodb_table.upload_file_meta.name
}

output "lambda_function_name" {
  value = aws_lambda_function.s3_metadata_processor.function_name
}

locals {
  is_local_provider = module.local_provider.is_local
}

module "local_provider" {
  source = "../terraform-module"
}

provider "aws" {
  region                      = "ap-southeast-2"
  skip_credentials_validation = module.local_provider.provider_settings.skip_credentials_validation
  skip_metadata_api_check     = module.local_provider.provider_settings.skip_metadata_api_check
  skip_requesting_account_id  = module.local_provider.provider_settings.skip_requesting_account_id
  s3_use_path_style           = module.local_provider.provider_settings.s3_use_path_style
  shared_credentials_files    = module.local_provider.provider_settings.shared_credentials_files
  custom_ca_bundle            = module.local_provider.provider_settings.custom_ca_bundle

  endpoints {
    s3         = module.local_provider.endpoint
    dynamodb   = module.local_provider.endpoint
    lambda     = module.local_provider.endpoint
    sts        = module.local_provider.endpoint
    iam        = module.local_provider.endpoint
    cloudwatch = module.local_provider.endpoint
  }
}

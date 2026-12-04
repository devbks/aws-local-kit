output "is_local" {
  value = local.is_local
}

output "cloud_only_count" {
  value = local.is_local ? 0 : 1
}

output "endpoint" {
  value = local.is_local ? local.endpoint : null
}

output "provider_settings" {
  value = {
    skip_credentials_validation = local.is_local
    skip_metadata_api_check     = local.is_local
    skip_requesting_account_id  = local.is_local
    s3_use_path_style           = local.is_local
    shared_credentials_files    = local.is_local ? [local.cred_path] : null
    custom_ca_bundle            = local.is_local ? local.ca_path : null
  }
}

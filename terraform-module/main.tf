variable "emulator_port" {
  type    = number
  default = 9297
}

locals {
  is_local  = terraform.workspace == "local"
  endpoint  = "https://127.0.0.1:${var.emulator_port}"
  cred_path = pathexpand("~/.aws/emulator/${var.emulator_port}/emulator_credentials")
  ca_path   = pathexpand("~/.aws/emulator/${var.emulator_port}/ca.pem")
}

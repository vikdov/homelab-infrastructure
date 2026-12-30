# ---------------------------------------------------------------------------
# Remote State from 01-platform
# ---------------------------------------------------------------------------
# Stage 01 must be applied before this stage.
# This stage consumes its Terraform state outputs.
variable "platform_state" {
  description = "Backend and state config for reading outputs from 01-platform."
  type        = object({ backend = string, config = any })
  default = {
    backend = "local"
    config  = { path = "../01-platform/terraform.tfstate" }
  }
}

data "terraform_remote_state" "platform" {
  backend = var.platform_state.backend
  config  = var.platform_state.config
}

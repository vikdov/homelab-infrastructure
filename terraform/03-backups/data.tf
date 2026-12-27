# Stage 02 must be applied first. The PBS datastore must also be
# configured (Ansible) before this stage is applied.
variable "workloads_state" {
  description = "Backend and state config for reading outputs from 02-workloads."
  type        = object({ backend = string, config = any })
  default = {
    backend = "local"
    config  = { path = "../02-workloads/terraform.tfstate" }
  }
}

data "terraform_remote_state" "workloads" {
  backend = var.workloads_state.backend
  config  = var.workloads_state.config
}

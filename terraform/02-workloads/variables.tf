# Provider
variable "proxmox_endpoint" {
  description = "Proxmox API endpoint"
  type        = string
}

variable "proxmox_insecure" {
  description = "Skip TLS certificate verification for the Proxmox API"
  type        = bool
  default     = false
}

# Guest Provisioning & Access Controls
variable "global_ssh_keys" {
  description = "Public keys injected into every guest through cloud-init"
  type        = list(string)
  default     = []
}

# ---------------------------------------------------------------------------
# Guest inventory
# ---------------------------------------------------------------------------
#
# Guests are declared as typed maps and materialized through the VM and LXC
# modules below. This keeps the root configuration focused on orchestration
# while the modules own the Proxmox resource details.
#
# Guests are site data and have no default: declare them in terraform.tfvars
# (see terraform.tfvars.example).
# ---------------------------------------------------------------------------
variable "lxc_guests" {
  description = "Map of LXC container guest specifications keyed by host name."
  type = map(object({
    vmid          = number
    pool_id       = optional(string, null)
    cores         = number
    memory_mb     = number
    swap_mb       = optional(number, 0)
    disk_gb       = number
    mount_options = optional(list(string), [])
    mount_points = optional(list(object({
      path          = string
      volume        = string
      size          = optional(string)
      mount_options = optional(list(string), [])
    })), [])
    networks = list(object({
      bridge  = string
      ip      = string
      gateway = optional(string)
    }))
    dns_servers     = optional(list(string), null)
    ssh_public_keys = optional(list(string), [])
    # Defaults to null for dynamic fallback. If supplied should match a key for
    # downloaded image or created template in the stage 01
    lxc_template_key = optional(string, null)
    nesting          = optional(bool, false)
    protection       = optional(bool, false)
    tags             = optional(list(string), [])
    started          = optional(bool, true)
    on_boot          = optional(bool, true)

  }))
}
variable "vm_guests" {
  description = "Map of Virtual Machine guest specifications keyed by host name."
  type = map(object({
    vmid    = number
    pool_id = optional(string, null)
    # Defaults to null for dynamic fallback. If supplied should match a key for
    # downloaded image or created template in the stage 01
    image_key = optional(string, null)
    cores     = number
    memory_mb = number
    disk_gb   = number
    extra_disks = optional(list(object({
      size_gb      = number
      datastore_id = string
    })), [])
    networks = list(object({
      bridge  = string
      ip      = string
      gateway = optional(string)
    }))
    dns_servers         = optional(list(string), null)
    ssh_public_keys     = optional(list(string), [])
    username            = optional(string, "debian")
    vendor_data_file_id = optional(string, null)
    tags                = optional(list(string), [])
    started             = optional(bool, true)
    on_boot             = optional(bool, true)
    protection          = optional(bool, false)
  }))
}

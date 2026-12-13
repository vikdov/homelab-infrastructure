# ---------------------------------------------------------------------------
# Proxmox firewall variables
# ---------------------------------------------------------------------------
#
# Model: every guest gets default-deny INPUT / allow OUTPUT at the Proxmox
# firewall. A baseline (ssh from mgmt, node_exporter from the monitoring
# guest, icmp from internal networks) is added to every guest automatically;
# anything service-specific goes in var.guest_firewall_rules.
#
# Because inter-vnet traffic is routed by the PVE host and filtered at the
# destination guest's NIC, "who may reach me" rules on the destination guest
# are what enforce isolation between vnets.
#
# Tokens usable in a rule's `from` list:
#   <guest name>   all IPs of that guest            (e.g. "edge", "mon")
#   vnet:<key>     CIDR of a vnet in var.vnets      (e.g. "vnet:k8s")
#   lan            var.lan_cidr
#   mgmt           vnet gateways (the PVE host, i.e. ProxyJump) + var.mgmt_cidrs
#   internal       every vnet CIDR
#   all            every vnet CIDR + the LAN
#   anything else is treated literally and must be an IPv4 address or CIDR
# Reserved tokens (lan, mgmt, internal, all, vnet:*) win over guest names.
# ---------------------------------------------------------------------------

variable "lan_cidr" {
  description = "Subnet for the physical home network (vmbr0) allowed to reach internal services and proxies."
  type        = string

  validation {
    condition     = can(cidrnetmask(var.lan_cidr))
    error_message = "lan_cidr must be a valid IPv4 CIDR."
  }
}

variable "mgmt_cidrs" {
  description = <<-EOT
    Addresses allowed to SSH to every guest, AS THE GUEST SEES THEM. The vnet
    gateways (PVE host, used by ProxyJump) are added automatically; list your
    controller/workstation LAN address here for guests reached directly via
    the LAN (net, edge). Keep identical to bootstrap_mgmt_cidrs in Ansible
    (see output.ansible_site_vars).
  EOT
  type        = list(string)

  validation {
    condition = length(var.mgmt_cidrs) > 0 && alltrue([
      for c in var.mgmt_cidrs :
      can(cidrnetmask(c)) || can(regex("^[0-9]{1,3}(\\.[0-9]{1,3}){3}$", c))
    ])
    error_message = "Set mgmt_cidrs to at least one IPv4 address or CIDR (see terraform.tfvars.example)."
  }
}

variable "monitoring_guest" {
  description = "Guest name (key in lxc_guests/vm_guests) that scrapes node_exporter and the PVE API."
  type        = string
  default     = "mon"
}

variable "firewall_activate" {
  description = <<-EOT
    Datacenter-level firewall switch. Rules and per-guest options are always
    created; nothing is enforced until this is true. Stage a rollout by
    applying with false, reviewing in the PVE UI, then applying with true.
  EOT
  type        = bool
  default     = false
}

variable "host_firewall_input_policy" {
  description = <<-EOT
    Datacenter/host INPUT policy. ACCEPT is the safe default (guests are
    still protected). Switch to DROP only after confirming mgmt_cidrs covers
    this machine: the datacenter rules allow tcp 22 and 8006 from mgmt, and
    8006 from the monitoring guest.
  EOT
  type        = string
  default     = "ACCEPT"

  validation {
    condition     = contains(["ACCEPT", "DROP"], var.host_firewall_input_policy)
    error_message = "host_firewall_input_policy must be ACCEPT or DROP."
  }
}

variable "ansible_vars_dir" {
  description = <<-EOT
    Ansible host_vars directory. Terraform writes
    <dir>/<vm name>/firewall.generated.yml containing bootstrap_firewall_extra_rules,
    derived from the firewall rules. Relative paths are resolved from the
    directory Terraform runs in (terraform/02-workloads). Null disables generation.
  EOT
  type        = string
  default     = null
}

variable "guest_firewall_rules" {
  description = "Extra inbound ACCEPT rules per guest, on top of the baseline. Keys are guest names."
  type = map(list(object({
    comment = string
    proto   = string               # tcp | udp | icmp
    dport   = optional(string, "") # "443", "80,443" or "30000:32767"
    from    = list(string)         # see tokens above
    iface   = optional(string, "") # e.g. "net0"; empty = any NIC
  })))

  validation {
    condition = alltrue([
      for rules in values(var.guest_firewall_rules) : alltrue([
        for r in rules : contains(["tcp", "udp", "icmp"], r.proto) && length(r.from) > 0
      ])
    ])
    error_message = "Every rule needs proto tcp|udp|icmp and a non-empty from list."
  }
}

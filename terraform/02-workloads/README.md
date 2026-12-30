# 02-workloads

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | ~> 1.16.0 |
| <a name="requirement_local"></a> [local](#requirement\_local) | ~> 2.9.0 |
| <a name="requirement_proxmox"></a> [proxmox](#requirement\_proxmox) | ~> 0.120.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_local"></a> [local](#provider\_local) | 2.9.1 |
| <a name="provider_proxmox"></a> [proxmox](#provider\_proxmox) | 0.120.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_lxc"></a> [lxc](#module\_lxc) | ../modules/lxc | n/a |
| <a name="module_vm"></a> [vm](#module\_vm) | ../modules/vm | n/a |

## Resources

| Name | Type |
| ---- | ---- |
| [local_file.ansible_firewall](https://registry.terraform.io/providers/hashicorp/local/latest/docs/resources/file) | resource |
| [proxmox_virtual_environment_cluster_firewall.this](https://registry.terraform.io/providers/bpg/proxmox/latest/docs/resources/virtual_environment_cluster_firewall) | resource |
| [proxmox_virtual_environment_firewall_options.lxc](https://registry.terraform.io/providers/bpg/proxmox/latest/docs/resources/virtual_environment_firewall_options) | resource |
| [proxmox_virtual_environment_firewall_options.vm](https://registry.terraform.io/providers/bpg/proxmox/latest/docs/resources/virtual_environment_firewall_options) | resource |
| [proxmox_virtual_environment_firewall_rules.host](https://registry.terraform.io/providers/bpg/proxmox/latest/docs/resources/virtual_environment_firewall_rules) | resource |
| [proxmox_virtual_environment_firewall_rules.lxc](https://registry.terraform.io/providers/bpg/proxmox/latest/docs/resources/virtual_environment_firewall_rules) | resource |
| [proxmox_virtual_environment_firewall_rules.vm](https://registry.terraform.io/providers/bpg/proxmox/latest/docs/resources/virtual_environment_firewall_rules) | resource |
| [terraform_data.firewall_checks](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [terraform_data.guest_checks](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [terraform_remote_state.platform](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/data-sources/remote_state) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_ansible_vars_dir"></a> [ansible\_vars\_dir](#input\_ansible\_vars\_dir) | Ansible host\_vars directory. Terraform writes<br/><dir>/<vm name>/firewall.generated.yml containing bootstrap\_firewall\_extra\_rules,<br/>derived from the firewall rules. Relative paths are resolved from the<br/>directory Terraform runs in (terraform/02-workloads). Null disables generation. | `string` | `null` | no |
| <a name="input_firewall_activate"></a> [firewall\_activate](#input\_firewall\_activate) | Datacenter-level firewall switch. Rules and per-guest options are always<br/>created; nothing is enforced until this is true. Stage a rollout by<br/>applying with false, reviewing in the PVE UI, then applying with true. | `bool` | `false` | no |
| <a name="input_global_ssh_keys"></a> [global\_ssh\_keys](#input\_global\_ssh\_keys) | Public keys injected into every guest through cloud-init | `list(string)` | `[]` | no |
| <a name="input_guest_firewall_rules"></a> [guest\_firewall\_rules](#input\_guest\_firewall\_rules) | Extra inbound ACCEPT rules per guest, on top of the baseline. Keys are guest names. | <pre>map(list(object({<br/>    comment = string<br/>    proto   = string               # tcp | udp | icmp<br/>    dport   = optional(string, "") # "443", "80,443" or "30000:32767"<br/>    from    = list(string)         # see tokens above<br/>    iface   = optional(string, "") # e.g. "net0"; empty = any NIC<br/>  })))</pre> | n/a | yes |
| <a name="input_host_firewall_input_policy"></a> [host\_firewall\_input\_policy](#input\_host\_firewall\_input\_policy) | Datacenter/host INPUT policy. ACCEPT is the safe default (guests are<br/>still protected). Switch to DROP only after confirming mgmt\_cidrs covers<br/>this machine: the datacenter rules allow tcp 22 and 8006 from mgmt, and<br/>8006 from the monitoring guest. | `string` | `"ACCEPT"` | no |
| <a name="input_lan_cidr"></a> [lan\_cidr](#input\_lan\_cidr) | Subnet for the physical home network (vmbr0) allowed to reach internal services and proxies. | `string` | n/a | yes |
| <a name="input_lxc_guests"></a> [lxc\_guests](#input\_lxc\_guests) | Map of LXC container guest specifications keyed by host name. | <pre>map(object({<br/>    vmid          = number<br/>    pool_id       = optional(string, null)<br/>    cores         = number<br/>    memory_mb     = number<br/>    swap_mb       = optional(number, 0)<br/>    disk_gb       = number<br/>    mount_options = optional(list(string), [])<br/>    mount_points = optional(list(object({<br/>      path          = string<br/>      volume        = string<br/>      size          = optional(string)<br/>      mount_options = optional(list(string), [])<br/>    })), [])<br/>    networks = list(object({<br/>      bridge  = string<br/>      ip      = string<br/>      gateway = optional(string)<br/>    }))<br/>    dns_servers     = optional(list(string), null)<br/>    ssh_public_keys = optional(list(string), [])<br/>    # Defaults to null for dynamic fallback. If supplied should match a key for<br/>    # downloaded image or created template in the stage 01<br/>    lxc_template_key = optional(string, null)<br/>    nesting          = optional(bool, false)<br/>    protection       = optional(bool, false)<br/>    tags             = optional(list(string), [])<br/>    started          = optional(bool, true)<br/>    on_boot          = optional(bool, true)<br/><br/>  }))</pre> | n/a | yes |
| <a name="input_mgmt_cidrs"></a> [mgmt\_cidrs](#input\_mgmt\_cidrs) | Addresses allowed to SSH to every guest, AS THE GUEST SEES THEM. The vnet<br/>gateways (PVE host, used by ProxyJump) are added automatically; list your<br/>controller/workstation LAN address here for guests reached directly via<br/>the LAN (net, edge). Keep identical to bootstrap\_mgmt\_cidrs in Ansible<br/>(see output.ansible\_site\_vars). | `list(string)` | n/a | yes |
| <a name="input_monitoring_guest"></a> [monitoring\_guest](#input\_monitoring\_guest) | Guest name (key in lxc\_guests/vm\_guests) that scrapes node\_exporter and the PVE API. | `string` | `"mon"` | no |
| <a name="input_platform_state"></a> [platform\_state](#input\_platform\_state) | Backend and state config for reading outputs from 01-platform. | `object({ backend = string, config = any })` | <pre>{<br/>  "backend": "local",<br/>  "config": {<br/>    "path": "../01-platform/terraform.tfstate"<br/>  }<br/>}</pre> | no |
| <a name="input_proxmox_endpoint"></a> [proxmox\_endpoint](#input\_proxmox\_endpoint) | Proxmox API endpoint | `string` | n/a | yes |
| <a name="input_proxmox_insecure"></a> [proxmox\_insecure](#input\_proxmox\_insecure) | Skip TLS certificate verification for the Proxmox API | `bool` | `false` | no |
| <a name="input_vm_guests"></a> [vm\_guests](#input\_vm\_guests) | Map of Virtual Machine guest specifications keyed by host name. | <pre>map(object({<br/>    vmid    = number<br/>    pool_id = optional(string, null)<br/>    # Defaults to null for dynamic fallback. If supplied should match a key for<br/>    # downloaded image or created template in the stage 01<br/>    image_key = optional(string, null)<br/>    cores     = number<br/>    memory_mb = number<br/>    disk_gb   = number<br/>    extra_disks = optional(list(object({<br/>      size_gb      = number<br/>      datastore_id = string<br/>    })), [])<br/>    networks = list(object({<br/>      bridge  = string<br/>      ip      = string<br/>      gateway = optional(string)<br/>    }))<br/>    dns_servers         = optional(list(string), null)<br/>    ssh_public_keys     = optional(list(string), [])<br/>    username            = optional(string, "debian")<br/>    vendor_data_file_id = optional(string, null)<br/>    tags                = optional(list(string), [])<br/>    started             = optional(bool, true)<br/>    on_boot             = optional(bool, true)<br/>    protection          = optional(bool, false)<br/>  }))</pre> | n/a | yes |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_ansible_site_vars"></a> [ansible\_site\_vars](#output\_ansible\_site\_vars) | Paste into inventory/group\_vars/all/site.yml so Ansible and Proxmox agree. |
| <a name="output_global_ssh_keys"></a> [global\_ssh\_keys](#output\_global\_ssh\_keys) | List of global SSH public keys injected into all guests |
| <a name="output_inventory"></a> [inventory](#output\_inventory) | Guests with vmid, type, pool and IPs (no CIDR) |
| <a name="output_node_name"></a> [node\_name](#output\_node\_name) | The PVE node name (from stage 01) |
| <a name="output_public_ssh_keys"></a> [public\_ssh\_keys](#output\_public\_ssh\_keys) | Map of resolved SSH public keys injected into each guest |
<!-- END_TF_DOCS -->

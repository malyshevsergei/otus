variable "proxmox_api_url" {
  description = "Proxmox API URL, e.g. https://192.168.1.10:8006/api2/json"
  type        = string
}

variable "proxmox_api_token_id" {
  description = "API token ID in format user@realm!token-name"
  type        = string
}

variable "proxmox_api_token_secret" {
  description = "API token secret"
  type        = string
  sensitive   = true
}

variable "proxmox_tls_insecure" {
  type    = bool
  default = true
}

variable "proxmox_node" {
  type    = string
  default = "pve"
}

variable "template_name" {
  description = "Ubuntu 22.04 cloud-init template (created by homework10/scripts/prepare-template.sh)"
  type        = string
  default     = "ubuntu-22.04-cloud"
}

variable "storage_pool" {
  type    = string
  default = "local-lvm"
}

variable "network_bridge" {
  type    = string
  default = "vmbr0"
}

variable "network_prefix" {
  type    = number
  default = 24
}

variable "gateway" {
  type    = string
  default = "192.168.1.1"
}

variable "nameserver" {
  type    = string
  default = "8.8.8.8"
}

variable "vm_user" {
  type    = string
  default = "ubuntu"
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/id_rsa.pub"
}

# ── Ceph node sizing ─────────────────────────────────────────────────────────

variable "ceph_nodes" {
  description = "Ceph combined nodes (mon + mgr + osd + mds). At least 3 for quorum."
  type = map(object({
    ip_address = string
    cores      = number
    memory     = number
  }))
  default = {
    "ceph-1" = { ip_address = "192.168.1.121", cores = 4, memory = 4096 }
    "ceph-2" = { ip_address = "192.168.1.122", cores = 4, memory = 4096 }
    "ceph-3" = { ip_address = "192.168.1.123", cores = 4, memory = 4096 }
  }
}

variable "ceph_os_disk_size" {
  description = "OS disk size for Ceph nodes"
  type        = string
  default     = "30G"
}

variable "ceph_osd_disk_size" {
  description = "Size of each OSD data disk"
  type        = string
  default     = "50G"
}

variable "ceph_osd_disks_per_node" {
  description = "Number of OSD data disks per node"
  type        = number
  default     = 3
}

variable "clients" {
  description = "Client VMs that mount RBD and CephFS"
  type = map(object({
    ip_address = string
    cores      = number
    memory     = number
  }))
  default = {
    "client-1" = { ip_address = "192.168.1.131", cores = 2, memory = 2048 }
    "client-2" = { ip_address = "192.168.1.132", cores = 2, memory = 2048 }
  }
}

variable "client_disk_size" {
  type    = string
  default = "20G"
}

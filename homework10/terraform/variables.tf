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
  description = "Skip TLS verification (use true for self-signed certs)"
  type        = bool
  default     = true
}

variable "proxmox_node" {
  description = "Proxmox node name to deploy VMs on"
  type        = string
  default     = "pve"
}

variable "template_name" {
  description = "Name of the cloud-init VM template to clone from"
  type        = string
  default     = "ubuntu-22.04-cloud"
}

variable "storage_pool" {
  description = "Proxmox storage pool for VM disks"
  type        = string
  default     = "local-lvm"
}

variable "network_bridge" {
  description = "Proxmox network bridge"
  type        = string
  default     = "vmbr0"
}

variable "network_prefix" {
  description = "Network prefix length (CIDR notation, without /)"
  type        = number
  default     = 24
}

variable "gateway" {
  description = "Default gateway for VMs"
  type        = string
  default     = "192.168.1.1"
}

variable "nameserver" {
  description = "DNS server for VMs"
  type        = string
  default     = "8.8.8.8"
}

variable "vm_user" {
  description = "Default user created via cloud-init"
  type        = string
  default     = "ubuntu"
}

variable "ssh_public_key_path" {
  description = "Path to SSH public key injected via cloud-init"
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "vms" {
  description = "Map of VMs to create. Key is VM name."
  type = map(object({
    cores       = number
    memory      = number  # MB
    disk_size   = string  # e.g. "20G"
    ip_address  = string
    description = string
  }))
  default = {
    "vm-web-01" = {
      cores       = 2
      memory      = 2048
      disk_size   = "20G"
      ip_address  = "192.168.1.101"
      description = "Web server 01"
    }
  }
}

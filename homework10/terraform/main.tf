terraform {
  required_providers {
    proxmox = {
      source  = "telmate/proxmox"
      version = "~> 2.9.14"
    }
  }
  required_version = ">= 1.0.0"
}

provider "proxmox" {
  pm_api_url          = var.proxmox_api_url
  pm_api_token_id     = var.proxmox_api_token_id
  pm_api_token_secret = var.proxmox_api_token_secret
  pm_tls_insecure     = var.proxmox_tls_insecure
}

# --- Virtual Machine ---

resource "proxmox_vm_qemu" "vm" {
  for_each = var.vms

  name        = each.key
  target_node = var.proxmox_node
  clone       = var.template_name
  full_clone  = true
  agent       = 1

  os_type  = "cloud-init"
  cores    = each.value.cores
  sockets  = 1
  memory   = each.value.memory
  desc     = each.value.description

  # Boot disk
  disk {
    slot    = 0
    size    = each.value.disk_size
    type    = "scsi"
    storage = var.storage_pool
    discard = "on"
  }

  # Cloud-init drive
  disk {
    slot    = 0
    size    = "4M"
    type    = "ide"
    storage = var.storage_pool
    media   = "cdrom"
  }

  # Network interface
  network {
    model  = "virtio"
    bridge = var.network_bridge
  }

  # Cloud-init settings
  ipconfig0  = "ip=${each.value.ip_address}/${var.network_prefix},gw=${var.gateway}"
  nameserver = var.nameserver
  ciuser     = var.vm_user
  sshkeys    = file(var.ssh_public_key_path)

  lifecycle {
    ignore_changes = [
      network,
    ]
  }
}

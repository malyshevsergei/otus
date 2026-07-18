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

# ── Ceph nodes (mon + mgr + osd + mds colocated) ─────────────────────────────

resource "proxmox_vm_qemu" "ceph" {
  for_each = var.ceph_nodes

  name        = each.key
  target_node = var.proxmox_node
  clone       = var.template_name
  full_clone  = true
  agent       = 1
  os_type     = "cloud-init"

  cores   = each.value.cores
  sockets = 1
  memory  = each.value.memory

  # OS disk
  disk {
    slot    = 0
    size    = var.ceph_os_disk_size
    type    = "scsi"
    storage = var.storage_pool
    discard = "on"
  }

  # OSD data disks — scsi1..scsi3
  dynamic "disk" {
    for_each = range(var.ceph_osd_disks_per_node)
    content {
      slot    = disk.value + 1
      size    = var.ceph_osd_disk_size
      type    = "scsi"
      storage = var.storage_pool
      discard = "on"
    }
  }

  # Cloud-init
  disk {
    slot    = 0
    size    = "4M"
    type    = "ide"
    storage = var.storage_pool
    media   = "cdrom"
  }

  network {
    model  = "virtio"
    bridge = var.network_bridge
  }

  ipconfig0  = "ip=${each.value.ip_address}/${var.network_prefix},gw=${var.gateway}"
  nameserver = var.nameserver
  ciuser     = var.vm_user
  sshkeys    = file(var.ssh_public_key_path)

  lifecycle {
    ignore_changes = [network]
  }
}

# ── Client nodes ─────────────────────────────────────────────────────────────

resource "proxmox_vm_qemu" "client" {
  for_each = var.clients

  name        = each.key
  target_node = var.proxmox_node
  clone       = var.template_name
  full_clone  = true
  agent       = 1
  os_type     = "cloud-init"

  cores   = each.value.cores
  sockets = 1
  memory  = each.value.memory

  disk {
    slot    = 0
    size    = var.client_disk_size
    type    = "scsi"
    storage = var.storage_pool
    discard = "on"
  }

  disk {
    slot    = 0
    size    = "4M"
    type    = "ide"
    storage = var.storage_pool
    media   = "cdrom"
  }

  network {
    model  = "virtio"
    bridge = var.network_bridge
  }

  ipconfig0  = "ip=${each.value.ip_address}/${var.network_prefix},gw=${var.gateway}"
  nameserver = var.nameserver
  ciuser     = var.vm_user
  sshkeys    = file(var.ssh_public_key_path)

  lifecycle {
    ignore_changes = [network]
  }
}

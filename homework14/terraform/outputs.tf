output "ceph_nodes" {
  value = {
    for name, vm in proxmox_vm_qemu.ceph :
    name => var.ceph_nodes[name].ip_address
  }
}

output "clients" {
  value = {
    for name, vm in proxmox_vm_qemu.client :
    name => var.clients[name].ip_address
  }
}

output "ansible_inventory_hint" {
  value = <<-EOT
    # Paste into ansible/inventory/hosts.yml:
    %{for name, cfg in var.ceph_nodes}
    ${name}: ansible_host=${cfg.ip_address}
    %{endfor}
    %{for name, cfg in var.clients}
    ${name}: ansible_host=${cfg.ip_address}
    %{endfor}
  EOT
}

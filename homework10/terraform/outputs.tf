output "vm_names" {
  description = "Names of created VMs"
  value       = [for name, vm in proxmox_vm_qemu.vm : name]
}

output "vm_ip_addresses" {
  description = "IP addresses of created VMs"
  value = {
    for name, vm in proxmox_vm_qemu.vm : name => vm.ipconfig0
  }
}

output "ssh_connection" {
  description = "SSH connection commands for each VM"
  value = {
    for name, vm in proxmox_vm_qemu.vm :
    name => "ssh ${var.vm_user}@${var.vms[name].ip_address}"
  }
}

output "vm_ssh_user" {
  description = "Default SSH user for all VMs"
  value       = var.vm_user
}

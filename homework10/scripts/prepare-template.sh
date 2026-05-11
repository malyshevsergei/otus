#!/usr/bin/env bash
# Run this script ON the Proxmox host (via SSH) to create the Ubuntu cloud-init template.
# Usage: bash prepare-template.sh [VMID] [STORAGE]
# Example: bash prepare-template.sh 9000 local-lvm

set -euo pipefail

VMID="${1:-9000}"
STORAGE="${2:-local-lvm}"
TEMPLATE_NAME="ubuntu-22.04-cloud"
IMAGE_URL="https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-amd64.img"
IMAGE_FILE="/tmp/jammy-server-cloudimg-amd64.img"

echo "==> Downloading Ubuntu 22.04 cloud image..."
wget -q --show-progress -O "$IMAGE_FILE" "$IMAGE_URL"

echo "==> Creating VM $VMID ($TEMPLATE_NAME)..."
qm create "$VMID" \
  --name "$TEMPLATE_NAME" \
  --memory 2048 \
  --cores 2 \
  --net0 virtio,bridge=vmbr0 \
  --serial0 socket \
  --vga serial0 \
  --ostype l26 \
  --agent enabled=1

echo "==> Importing disk to $STORAGE..."
qm importdisk "$VMID" "$IMAGE_FILE" "$STORAGE"

echo "==> Attaching disk and configuring boot..."
qm set "$VMID" \
  --scsihw virtio-scsi-pci \
  --scsi0 "${STORAGE}:vm-${VMID}-disk-0,discard=on" \
  --ide2 "${STORAGE}:cloudinit" \
  --boot c \
  --bootdisk scsi0 \
  --ciuser ubuntu \
  --ipconfig0 ip=dhcp

echo "==> Installing qemu-guest-agent in template (cloud-init snippet)..."
qm set "$VMID" --cicustom ""

echo "==> Converting VM $VMID to template..."
qm template "$VMID"

echo ""
echo "Template '$TEMPLATE_NAME' (VMID $VMID) created successfully."
echo "Use template_name = \"$TEMPLATE_NAME\" in terraform.tfvars."

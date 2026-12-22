#!/bin/bash
set -e

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BOOT_IMG="${REPO_ROOT}/boot.img"
OVMF_CODE="/nix/store/v3yi1z89arvy4045d35jd3sknlg0phri-OVMF-202611-fd/FV/OVMF_CODE.fd"
OVMF_VARS_TEMPLATE="/nix/store/v3yi1z89arvy4045d35jd3sknlg0phri-OVMF-202611-fd/FV/OVMF_VARS.fd"
OVMF_VARS="${REPO_ROOT}/.ovmf_vars.fd"

if [ ! -f "$BOOT_IMG" ]; then
    echo "Boot image not found. Run: nix develop --command bash scripts/qemu.sh"
    exit 1
fi

# Create writable copy of OVMF_VARS
if [ ! -f "$OVMF_VARS" ]; then
    cp "$OVMF_VARS_TEMPLATE" "$OVMF_VARS"
fi

echo "Booting RustoS Phase 0..."
echo "Serial output follows:"
echo "---"

# Try using -bios for simple setup first
nix develop --command qemu-system-x86_64 \
    -M q35 \
    -bios "$OVMF_CODE" \
    -drive format=raw,file="$BOOT_IMG" \
    -serial stdio \
    -m 512 \
    -enable-kvm \
    -display none

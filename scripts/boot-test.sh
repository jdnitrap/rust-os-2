#!/bin/bash
set -e

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BOOT_IMG="${REPO_ROOT}/boot.img"
OVMF_CODE="/nix/store/v3yi1z89arvy4045d35jd3sknlg0phri-OVMF-202611-fd/FV/OVMF_CODE.fd"

echo "Testing QEMU boot configurations..."
echo ""

# Test 1: Try with pc machine + OVMF
echo "Test 1: pc machine + OVMF (legacy BIOS-like)"
timeout 3 nix develop --command qemu-system-x86_64 \
    -M pc \
    -bios "$OVMF_CODE" \
    -drive format=raw,file="$BOOT_IMG" \
    -serial stdio \
    -m 512 \
    -display none 2>&1 | head -50 || echo "Test 1 timeout/failed"

echo ""
echo "---"
echo ""

# Test 2: Try with q35 + just one drive (no OVMF state)
echo "Test 2: q35 machine + single OVMF (simpler setup)"
timeout 3 nix develop --command qemu-system-x86_64 \
    -M q35 \
    -drive if=pflash,format=raw,readonly=on,file="$OVMF_CODE" \
    -drive format=raw,file="$BOOT_IMG" \
    -serial stdio \
    -m 512 \
    -display none 2>&1 | head -50 || echo "Test 2 timeout/failed"

echo ""
echo "---"
echo ""

# Test 3: Try minimal config
echo "Test 3: Minimal BIOS boot (no OVMF)"
timeout 3 nix develop --command qemu-system-x86_64 \
    -M pc \
    -drive format=raw,file="$BOOT_IMG" \
    -serial stdio \
    -m 512 \
    -display none 2>&1 | head -50 || echo "Test 3 timeout/failed"

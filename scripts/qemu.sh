#!/bin/bash
set -e

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
KERNEL_ELF="${REPO_ROOT}/target/x86_64-unknown-none/release/kernel"
BOOT_IMG="${REPO_ROOT}/boot.img"

echo "=== RustoS Phase 0: Boot Image ==="

# 1. Build kernel
echo "[1/3] Building kernel..."
cd "$REPO_ROOT"
nix develop --command bash -c 'cargo build --bin kernel --release'

if [ ! -f "$KERNEL_ELF" ]; then
    echo "ERROR: kernel ELF not found at $KERNEL_ELF"
    exit 1
fi

# 2. Create FAT32 boot image
echo "[2/3] Creating FAT32 boot image..."
# Create a standalone FAT32 filesystem image (bootable for UEFI)
mkfs.fat -F 32 -C "$BOOT_IMG" 262144 >/dev/null 2>&1 || {
    # Fallback: use dd + mkfs.fat
    dd if=/dev/zero of="$BOOT_IMG" bs=1M count=256 2>/dev/null
    mkfs.fat -F 32 "$BOOT_IMG" >/dev/null 2>&1
}

# 3. Mount and populate with limine
echo "[3/3] Installing bootloader..."

# Use a temporary mount point
MOUNT_POINT=$(mktemp -d)
trap "sudo umount -l '$MOUNT_POINT' 2>/dev/null; rmdir '$MOUNT_POINT' 2>/dev/null" EXIT

sudo mount -o loop "$BOOT_IMG" "$MOUNT_POINT"

# Create EFI directory structure
sudo mkdir -p "$MOUNT_POINT/EFI/BOOT"

# Copy Limine UEFI bootloader
nix develop --command bash -c "
  LIMINE_DIR=\$(nix-store -q --references /nix/store/cfcfy3lw4k2ywxwqjl114b3988xd1lzg-limine-12.11.3 2>/dev/null | xargs -I {} find {} -name 'BOOTX64.EFI' 2>/dev/null | head -1)
  if [ -z \"\$LIMINE_DIR\" ]; then
    LIMINE_PATH=/nix/store/cfcfy3lw4k2ywxwqjl114b3988xd1lzg-limine-12.11.3/share/limine/BOOTX64.EFI
    if [ -f \"\$LIMINE_PATH\" ]; then
      LIMINE_DIR=\"\$LIMINE_PATH\"
    else
      echo 'WARNING: Could not find Limine UEFI bootloader'
      exit 1
    fi
  fi
  sudo cp \"\$LIMINE_DIR\" \"$MOUNT_POINT/EFI/BOOT/BOOTX64.EFI\"
"

# Copy kernel and config
sudo mkdir -p "$MOUNT_POINT/kernel"
sudo cp "$KERNEL_ELF" "$MOUNT_POINT/kernel/kernel.elf"
sudo cp "$REPO_ROOT/limine.conf" "$MOUNT_POINT/limine.conf"

# Install Limine to MBR if needed (for BIOS boot)
nix develop --command bash -c "
  limine bios-install '$BOOT_IMG' 2>/dev/null || true
"

echo ""
echo "=== Boot Image Ready ==="
echo "Boot image: $BOOT_IMG"
echo ""
echo "To boot with QEMU:"
echo "  nix develop --command qemu-system-x86_64 \\"
echo "    -M q35 \\"
echo "    -drive if=pflash,format=raw,readonly=on,file=/nix/store/v3yi1z89arvy4045d35jd3sknlg0phri-OVMF-202611-fd/FV/OVMF_CODE.fd \\"
echo "    -drive if=pflash,format=raw,file=/tmp/OVMF_VARS.fd \\"
echo "    -drive format=raw,file=$BOOT_IMG \\"
echo "    -serial stdio \\"
echo "    -m 512 \\"
echo "    -enable-kvm \\"
echo "    -display none"

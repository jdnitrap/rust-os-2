#!/bin/bash
set -e

REPO_ROOT="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="${REPO_ROOT}/build"
KERNEL_ELF="${BUILD_DIR}/kernel.elf"
BOOT_IMG="${BUILD_DIR}/boot.img"

echo "=== RustoS Phase 0: Build ==="

# 1. Compile kernel
echo "[1/4] Building kernel..."
cd "$REPO_ROOT"
nix develop --command cargo build --lib --release

# 2. Create build directory
echo "[2/4] Setting up build environment..."
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR/kernel"

# 3. Create kernel ELF (Limine Boot Protocol)
# The kernel is built as a staticlib; we need to wrap it in an ELF that Limine can load.
# Limine expects the kernel at a specific virtual address.
cat > "$BUILD_DIR/kernel.ld" <<'EOF'
ENTRY(kernel_main)
SECTIONS {
    . = 0xffffffff80000000;
    .text ALIGN(0x1000) : { *(.text*) }
    .data ALIGN(0x1000) : { *(.data*) }
    .rodata ALIGN(0x1000) : { *(.rodata*) }
    .bss ALIGN(0x1000) : { *(.bss*) *(COMMON) }
}
EOF

# Link kernel with Limine Boot Protocol entry
echo "[3/4] Linking kernel ELF..."
nix develop --command bash -c "
  ld -T \"$BUILD_DIR/kernel.ld\" \
     --image-base=0xffffffff80000000 \
     -o \"$KERNEL_ELF\" \
     \"$REPO_ROOT/kernel/target/x86_64-unknown-none/release/libkernel.a\" \
     --entry=kernel_main
"

echo "Kernel ELF: $KERNEL_ELF"

# 4. Create FAT32 boot image with Limine
echo "[4/4] Creating bootable disk image..."
nix develop --command bash -c "
  # Create 128MB FAT32 image
  dd if=/dev/zero of=\"$BOOT_IMG\" bs=1M count=128
  mkfs.fat -F 32 \"$BOOT_IMG\"

  # Mount and populate
  MOUNT_DIR=\$(mktemp -d)
  sudo mount -o loop \"$BOOT_IMG\" \"\$MOUNT_DIR\"
  trap \"sudo umount \\\"\$MOUNT_DIR\\\"; rmdir \\\"\$MOUNT_DIR\\\"\" EXIT

  # Install Limine bootloader
  sudo mkdir -p \"\$MOUNT_DIR/EFI/BOOT\"
  sudo cp /nix/store/*/share/limine/BOOTX64.EFI \"\$MOUNT_DIR/EFI/BOOT/\" 2>/dev/null || {
    echo 'Finding Limine EFI binary...'
    LIMINE_BIN=\$(nix-store -q --references /nix/store/cfcfy3lw4k2ywxwqjl114b3988xd1lzg-limine-12.11.3 | head -1)
    sudo cp \"\$LIMINE_BIN/share/limine/BOOTX64.EFI\" \"\$MOUNT_DIR/EFI/BOOT/\" || true
  }

  # Copy kernel and config
  sudo mkdir -p \"\$MOUNT_DIR/kernel\"
  sudo cp \"$KERNEL_ELF\" \"\$MOUNT_DIR/kernel/kernel.elf\"
  sudo cp \"$REPO_ROOT/limine.conf\" \"\$MOUNT_DIR/limine.conf\"
"

echo ""
echo "=== Build Complete ==="
echo "Boot image: $BOOT_IMG"
echo ""
echo "To run with QEMU:"
echo "  nix develop --command qemu-system-x86_64 \\"
echo "    -drive format=raw,file=$BOOT_IMG \\"
echo "    -serial stdio \\"
echo "    -m 512 \\"
echo "    -enable-kvm"

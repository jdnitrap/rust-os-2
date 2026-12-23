#!/usr/bin/env python3
"""Create a UEFI bootable disk image with proper MBR and EFI partition."""

import struct
import os
import sys

def create_mbr_partition_table(disk_size, partition_start_sector):
    """Create MBR with one EFI partition."""
    # Boot record starts with 446 bytes of boot code, then partition table
    mbr = bytearray(512)

    # MBR signature at offset 510-511
    mbr[510:512] = b'\x55\xAA'

    # Partition table entry 0 (offset 446)
    # Format: boot_flag (1), chs_start (3), type (1), chs_end (3), lba_start (4), lba_size (4)

    # Boot flag: 0x00 (not bootable)
    mbr[446] = 0x00

    # CHS start (not used for LBA): 0,0,1
    mbr[447] = 0x00
    mbr[448] = 0x01
    mbr[449] = 0x00

    # Partition type: 0xEF (EFI System Partition)
    mbr[450] = 0xEF

    # CHS end: doesn't matter for LBA
    mbr[451:454] = bytes([0xFE, 0xFF, 0xFF])

    # LBA start (little-endian): 2048 sectors (1 MiB) = 0x00000800
    struct.pack_into('<I', mbr, 454, partition_start_sector)

    # LBA size: remaining sectors
    # Disk size is typically 262144 sectors (256 MiB), partition uses from 2048 to end
    partition_sectors = (disk_size // 512) - partition_start_sector
    struct.pack_into('<I', mbr, 458, partition_sectors)

    return bytes(mbr)

def main():
    if len(sys.argv) < 2:
        print("Usage: create_boot_disk.py <output_file>")
        sys.exit(1)

    output_file = sys.argv[1]

    # Disk parameters
    disk_size = 256 * 1024 * 1024  # 256 MiB
    sector_size = 512
    partition_start = 2048  # 1 MiB offset = 2048 sectors

    print(f"Creating boot disk: {output_file}")
    print(f"  Size: {disk_size / (1024*1024):.0f} MiB")
    print(f"  Partition start: sector {partition_start} ({partition_start * 512 / (1024*1024):.1f} MiB)")

    # Create disk image
    with open(output_file, 'wb') as f:
        # Write MBR with partition table
        mbr = create_mbr_partition_table(disk_size, partition_start)
        f.write(mbr)

        # Pad to partition start
        padding = (partition_start - 1) * sector_size
        f.write(b'\x00' * padding)

        # Allocate remaining space for FAT32 filesystem
        remaining = disk_size - f.tell()
        f.write(b'\x00' * remaining)

    print(f"✓ Disk image created with MBR and partition table")
    print(f"  Next: format partition {partition_start}-end with mkfs.fat using offset {partition_start * 512}")

if __name__ == '__main__':
    main()

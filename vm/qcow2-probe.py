#!/usr/bin/env python3
"""Print the ext4 volume label of partition 2 of an Orionix VM disk.

Reads the GPT and the ext4 superblock directly from the qcow2 file,
without mounting it. Exit status 1 means: no Orionix root file system yet.
"""
import os
import struct
import sys


def read_guest(fd, off, n, cluster_bits, l1_off):
    cluster = 1 << cluster_bits
    l2_entries = cluster >> 3  # 8 bytes per L2 entry
    out = bytearray()
    while n > 0:
        idx1 = off >> (cluster_bits + (cluster_bits - 3))
        entry = struct.unpack(">Q", os.pread(fd, 8, l1_off + idx1 * 8))[0]
        if entry & 0x00FFFFFFFFFFFE00 == 0:
            out += b"\0" * n
            break
        l2_off = entry & 0x00FFFFFFFFFFFE00
        idx2 = (off >> cluster_bits) & (l2_entries - 1)
        e2 = struct.unpack(">Q", os.pread(fd, 8, l2_off + idx2 * 8))[0]
        phys = e2 & 0x00FFFFFFFFFFFE00
        if not e2 & (1 << 63) or phys == 0:
            out += b"\0" * n
            break
        take = min(n, cluster - (off & (cluster - 1)))
        out += os.pread(fd, take, phys + (off & (cluster - 1)))
        off += take
        n -= take
    return bytes(out)


def main():
    if len(sys.argv) != 2:
        return 2
    with open(sys.argv[1], "rb") as f:
        fd = f.fileno()
        hdr = f.read(104)
        if len(hdr) < 104 or hdr[:4] != b"QFI\xfb":
            return 1
        cluster_bits = struct.unpack(">I", hdr[20:24])[0]
        l1_off = struct.unpack(">Q", hdr[40:48])[0]
        head = read_guest(fd, 0, 1024 * 1024, cluster_bits, l1_off)
        if len(head) < 1024 * 1024 or head[512:520] != b"EFI PART":
            return 1
        entry = head[1024 + 128:1024 + 256]  # GPT entry 2
        start_lba = struct.unpack("<Q", entry[32:40])[0]
        if start_lba == 0:
            return 1
        sb = read_guest(fd, start_lba * 512 + 1024, 256, cluster_bits, l1_off)
    if len(sb) < 256 or struct.unpack("<H", sb[0x38:0x3A])[0] != 0xEF53:
        return 1
    label = sb[0x78:0x88].split(b"\0")[0].decode("ascii", "replace")
    print(label)
    return 0


if __name__ == "__main__":
    sys.exit(main())

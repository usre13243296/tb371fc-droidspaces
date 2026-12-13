#!/usr/bin/env python3
"""Structural diff of two Android boot images (header v2).

Compares, section by section:
  header fields (all 32-bit fields + cmdline/id), kernel payload, ramdisk,
  second stage, and the appended DTB tail.

Usage: python3 diff-boot.py <old.img> <new.img>
"""
import hashlib
import struct
import sys

PAGE = 4096


def pad(n):
    return (n + PAGE - 1) // PAGE * PAGE


def parse(path):
    d = open(path, "rb").read()
    assert d[:8] == b"ANDROID!", f"{path}: not a boot image"
    f = struct.unpack("<10I", d[8:48])
    page = f[7]
    ks, rs, ss = f[0], f[2], f[4]
    k_off = page
    r_off = k_off + pad(ks)
    s_off = r_off + pad(rs)
    end = s_off + pad(ss)
    return {
        "path": path,
        "size": len(d),
        "fields": f,
        "page": page,
        "name": d[48:64].rstrip(b"\0"),
        "cmdline": d[64:576].rstrip(b"\0"),
        "id": d[576:608].hex(),
        "kernel": d[k_off:k_off + ks],
        "ramdisk": d[r_off:r_off + rs],
        "second": d[s_off:s_off + ss],
        "tail": d[end:],
        "end": end,
    }


def sha(b):
    return hashlib.sha256(b).hexdigest()


def main():
    a, b = parse(sys.argv[1]), parse(sys.argv[2])
    print(f"old: {a['path']}  ({a['size']} bytes)")
    print(f"new: {b['path']}  ({b['size']} bytes)")

    print("\n-- header 32-bit fields --")
    names = ["kernel_size", "kernel_addr", "ramdisk_size", "ramdisk_addr",
             "second_size", "second_addr", "tags_addr", "page_size",
             "header_version", "os_version"]
    for i, n in enumerate(names):
        va, vb = a["fields"][i], b["fields"][i]
        mark = "same" if va == vb else "CHANGED"
        print(f"  {n:15s} {va:#x} -> {vb:#x}  {mark}")

    print("\n-- other header parts --")
    for key in ("name", "cmdline", "id"):
        same = a[key] == b[key]
        print(f"  {key:8s} {'identical' if same else 'CHANGED'}")
        if not same:
            print(f"    old={a[key]!r}\n    new={b[key]!r}")

    print("\n-- payload sections --")
    for key in ("kernel", "ramdisk", "second"):
        sa, sb = sha(a[key]), sha(b[key])
        print(f"  {key:8s} len {len(a[key]):>10} -> {len(b[key]):>10}  "
              f"{'IDENTICAL' if sa == sb else 'CHANGED'}")
        print(f"           old {sa}\n           new {sb}")

    ta, tb = a["tail"], b["tail"]
    print("\n-- appended DTB tail --")
    print(f"  old len {len(ta)} sha {sha(ta)}")
    print(f"  new len {len(tb)} sha {sha(tb)}")
    if len(tb) and ta.startswith(tb):
        print(f"  new tail is a byte-identical prefix of old (dropped "
              f"{len(ta)-len(tb)} trailing bytes of zero padding)")
    elif ta == tb:
        print("  tail byte-identical")

    print("\n-- verdict --")
    changed = [k for k in ("kernel", "ramdisk", "second", "tail")
               if sha(a[k]) != sha(b[k])]
    hdr = [n for i, n in enumerate(names) if a["fields"][i] != b["fields"][i]]
    print(f"  changed sections: {changed or 'none'}")
    print(f"  changed header fields: {hdr or 'none'}")


if __name__ == "__main__":
    main()

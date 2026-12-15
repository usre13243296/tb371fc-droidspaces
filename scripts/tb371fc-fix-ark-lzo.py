#!/usr/bin/env python3
"""Work around the Dolphin/Ark context-menu hang on TB371FC (ark 4:25.04.3).

The Ark KFileItemAction plugins call
    Kerfuffle::PluginManager::libarchiveHasLzo()
while building Dolphin's context menu.  That function starts `ldd` through
QProcess and synchronously waits for it.  On this Debian 13 / Qt 6.8.2
userspace the QProcess child-exit notification never reaches the death pipe,
so `ldd` stays a zombie and the whole context menu blocks for 1-2 minutes.

Here libarchive is not linked against liblzo at all, so the correct value of
libarchiveHasLzo() is simply `false`.  We patch that one function to return
false immediately (aarch64: `mov w0, #0; ret`), which removes the synchronous
ldd call and lets Ark's compress/extract menus work again.

Run INSIDE the Debian container as root:
    python3 tb371fc-fix-ark-lzo.py [apply|revert|status]

Only the exact Debian Ark build whose SHA-256 matches EXPECTED_SHA is
patched.  Anything else is refused so a package update cannot be silently
mangled.  Backup of the original file is kept under /var/lib/tb371fc-fixes/.
"""
import hashlib
import os
import shutil
import struct
import sys

LIB = "/usr/lib/aarch64-linux-gnu/libkerfuffle.so.25.04.3"
EXPECTED_SHA256 = "9ce3342b25b70a61d0d6b2f5356ea176de129623a2af0aa5a25c63eb2cb0e07a"
OFFSET = 0x81EE8  # virtual address == file offset in the first PT_LOAD

# aarch64 little-endian instructions:
#   mov w0, #0   -> 52 80 00 00  (0x52800000)
#   ret          -> d6 5f 03 c0  (0xd65f03c0)
PATCH = struct.pack("<II", 0x52800000, 0xD65F03C0)
ORIGINAL_PROLOGUE = bytes.fromhex("3f2303d5ff4305d1")  # paciasp; sub sp, sp, #0x150
BACKUP_DIR = "/var/lib/tb371fc-fixes"
BACKUP = os.path.join(BACKUP_DIR, "libkerfuffle.so.25.04.3.orig")

PLUGIN_DIR = "/usr/lib/aarch64-linux-gnu/qt6/plugins/kf6/kfileitemaction"
PLUGINS = ("compressfileitemaction.so", "extractfileitemaction.so")


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def read_at(path, offset, size):
    with open(path, "rb") as f:
        f.seek(offset)
        return f.read(size)


def write_at(path, offset, data):
    with open(path, "r+b") as f:
        f.seek(offset)
        f.write(data)
        f.flush()
        os.fsync(f.fileno())


def enable_ark_plugins():
    changed = []
    for name in PLUGINS:
        live = os.path.join(PLUGIN_DIR, name)
        disabled = live + ".disabled"
        if not os.path.exists(live) and os.path.exists(disabled):
            os.rename(disabled, live)
            changed.append(name)
    return changed


def status():
    if not os.path.exists(LIB):
        print(f"ERROR: {LIB} not found")
        return 2
    current = sha256(LIB)
    head = read_at(LIB, OFFSET, len(PATCH))
    if head == PATCH:
        state = "patched"
    elif current == EXPECTED_SHA256:
        state = "stock (expected version)"
    else:
        state = "unknown version (NOT patched; refuses to touch)"
    print(f"library : {LIB}")
    print(f"sha256  : {current}")
    print(f"state   : {state}")
    for name in PLUGINS:
        live = os.path.join(PLUGIN_DIR, name)
        disabled = live + ".disabled"
        print(f"plugin  : {name}: live={os.path.exists(live)} disabled={os.path.exists(disabled)}")
    print(f"backup  : {BACKUP if os.path.exists(BACKUP) else 'none'}")
    return 0


def apply():
    if not os.path.exists(LIB):
        print(f"ERROR: {LIB} not found")
        return 2
    head = read_at(LIB, OFFSET, len(PATCH))
    current = sha256(LIB)
    if head == PATCH:
        print("Already patched.")
        changed = enable_ark_plugins()
        if changed:
            print("Re-enabled Ark plugins:", ", ".join(changed))
        return 0
    if current != EXPECTED_SHA256:
        print("Refusing to patch: libkerfuffle does not match the known Ark 4:25.04.3 build.")
        print(f"  expected sha256: {EXPECTED_SHA256}")
        print(f"  actual   sha256: {current}")
        print("If Ark was upgraded, re-locate libarchiveHasLzo() with gdb/objdump and update")
        print("OFFSET and EXPECTED_SHA256 in this script before applying.")
        return 1
    if head != ORIGINAL_PROLOGUE:
        print("Refusing to patch: unexpected function prologue at the hard-coded offset.")
        print("  found:", head.hex())
        print("  wanted:", ORIGINAL_PROLOGUE.hex())
        return 1

    os.makedirs(BACKUP_DIR, exist_ok=True)
    if not os.path.exists(BACKUP):
        shutil.copy2(LIB, BACKUP)
        print(f"Backup saved: {BACKUP}")

    write_at(LIB, OFFSET, PATCH)
    if read_at(LIB, OFFSET, len(PATCH)) != PATCH:
        print("ERROR: patch verification failed")
        return 1
    print("Patched libarchiveHasLzo() -> return false.")
    changed = enable_ark_plugins()
    if changed:
        print("Re-enabled Ark plugins:", ", ".join(changed))
    print("Restart Dolphin (or log out/in) and test right-click.")
    return 0


def revert():
    if not os.path.exists(BACKUP):
        print(f"No backup found at {BACKUP}; nothing to revert.")
        return 1
    shutil.copy2(BACKUP, LIB)
    print(f"Restored {LIB} from {BACKUP}; sha256={sha256(LIB)}")
    return 0


def main():
    action = sys.argv[1] if len(sys.argv) > 1 else "apply"
    if action == "apply":
        return apply()
    if action == "revert":
        return revert()
    if action == "status":
        return status()
    print("usage: tb371fc-fix-ark-lzo.py [apply|revert|status]")
    return 2


if __name__ == "__main__":
    sys.exit(main())

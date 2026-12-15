#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
NekoHub build script.

Nối các module trong src/ (theo đúng thứ tự dưới đây) thành MỘT chunk duy
nhất ở dist/NekoHub.lua — đúng định dạng mà executor cần (loadstring 1 lần).

Vì sao phải nối chứ không dùng require: Roblox client không có `require` cho
file local, và mọi module ở đây dùng chung biến cục bộ của main chunk (giới
hạn 200 register của Luau). Nối nguyên văn giữ nguyên hành vi của bản gốc.

Cách dùng:
    python build.py                  # build + kiểm tra compile
    python build.py --no-check       # chỉ build
    python build.py --remote         # so hash với bản trên GitHub
    python build.py --remote <URL>   # so với URL khác

Lưu ý: thứ tự module KHÔNG được đổi tuỳ tiện — module sau dùng hàm/biến cục
bộ của module trước (ví dụ cleanup.lua gọi nmTagRestore của anonymity.lua).
"""

import argparse
import hashlib
import os
import subprocess
import sys
import urllib.request

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "dist", "NekoHub.lua")

# File phát hành ở gốc repo — trùng đúng URL raw mà loader đang trỏ tới:
#   https://raw.githubusercontent.com/Anony-VMH/anime/refs/heads/main/NekoHub.lua
PUBLISH = os.path.join(ROOT, "NekoHub.lua")

# Bản phẳng cũ vẫn được nhiều loader trỏ tới (đường dẫn quen thuộc). Nếu file
# đó tồn tại, ghi luôn cùng nội dung để hai bản không bị lệch nhau.
MIRRORS = [os.path.join(os.path.dirname(ROOT), "AnonyHub (2).lua")]

DEFAULT_REMOTE = (
    "https://raw.githubusercontent.com/Anony-VMH/anime/refs/heads/main/NekoHub.lua"
)

# Thứ tự nối. Đổi tên/đường dẫn thì sửa ở đây, không sửa trong code.
MODULES = [
    "src/00_head.lua",
    "src/core/anti_afk.lua",
    "src/core/game_hooks.lua",
    "src/core/lobby_combat.lua",
    "src/core/esp.lua",
    "src/ui/toast.lua",
    "src/lib/tele_common.lua",
    "src/lib/portal_guard.lua",
    "src/lib/portal_learn.lua",
    "src/lib/anonymity.lua",
    "src/ui/shell.lua",
    "src/ui/main_window.lua",
    "src/ui/components.lua",
    "src/tabs/tabs.lua",
    "src/core/bindings.lua",
    "src/core/cleanup.lua",
]

# Đường dẫn luau-compile, có thể override bằng biến môi trường LUAU_COMPILE.
LUAU_COMPILE = os.environ.get(
    "LUAU_COMPILE",
    os.path.join(os.environ.get("TEMP", ""), "luaucli", "luau-compile.exe"),
)


def read_module(rel_path):
    path = os.path.join(ROOT, rel_path.replace("/", os.sep))
    with open(path, "r", encoding="utf-8", newline="") as f:
        text = f.read()
    text = text.replace("\r\n", "\n").replace("\r", "\n")
    if text.startswith("\ufeff"):
        text = text[1:]
    return text.rstrip("\n") + "\n"


def build():
    chunks = []
    for rel in MODULES:
        text = read_module(rel)
        chunks.append(text)
        sys.stdout.write("  + %-28s %5d dòng\n" % (rel, text.count("\n")))

    code = "\n".join(chunks)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    for path in [OUT, PUBLISH] + [p for p in MIRRORS if os.path.isfile(p)]:
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(code)
        if path not in (OUT, PUBLISH):
            print("  = mirror %s" % os.path.relpath(path, ROOT))
    return code


def sha256_bytes(data):
    return hashlib.sha256(data).hexdigest()


def check_compile(path):
    if not os.path.isfile(LUAU_COMPILE):
        print("  ! không thấy luau-compile (%s) — bỏ qua bước compile" % LUAU_COMPILE)
        return True
    proc = subprocess.run(
        [LUAU_COMPILE, "--null", path],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    out = (proc.stdout or "") + (proc.stderr or "")
    print("  " + out.strip().replace("\n", "\n  "))
    return proc.returncode == 0


def check_remote(local_bytes, url):
    print("  tải %s" % url)
    try:
        with urllib.request.urlopen(url, timeout=30) as resp:
            remote = resp.read()
    except Exception as exc:  # noqa: BLE001
        print("  ! không tải được: %s" % exc)
        return False

    remote_norm = remote.replace(b"\r\n", b"\n")
    local_norm = local_bytes.replace(b"\r\n", b"\n")
    same = sha256_bytes(remote_norm) == sha256_bytes(local_norm)
    print("  local : %s" % sha256_bytes(local_norm))
    print("  remote: %s" % sha256_bytes(remote_norm))
    if same:
        print("  = KHỚP: bản trên GitHub giống hệt bản local")
    else:
        print("  ! LỆCH: cần push lại dist/NekoHub.lua lên GitHub")
        print("    (remote %d byte, local %d byte)" % (len(remote_norm), len(local_norm)))
    return same


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")

    ap = argparse.ArgumentParser(description="Build NekoHub thành 1 file duy nhất")
    ap.add_argument("--no-check", action="store_true", help="bỏ qua kiểm tra compile")
    ap.add_argument(
        "--remote",
        nargs="?",
        const=DEFAULT_REMOTE,
        default=None,
        help="so hash với bản trên GitHub",
    )
    args = ap.parse_args()

    print("NekoHub build")
    code = build()

    raw = code.encode("utf-8")
    print("\n  dist/NekoHub.lua: %d dòng · %d byte" % (code.count("\n"), len(raw)))
    print("  sha256: %s" % sha256_bytes(raw))

    ok = True
    if not args.no_check:
        print("\nCompile:")
        ok = check_compile(OUT)

    if args.remote:
        print("\nSo với GitHub:")
        ok = check_remote(raw, args.remote) and ok

    if not ok:
        print("\nKẾT QUẢ: CÓ LỖI")
        return 1
    print("\nKẾT QUẢ: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())

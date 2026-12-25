# -*- coding: utf-8 -*-
import os
import zipfile

ROOT = r"D:\好分数\apple"
OUT = r"C:\Users\weiwei\Doubao\chats\2026-12-06\new-chat-6\好分数-Apple版.zip"

include = ["HaoFenShu.xcodeproj", "HaoFenShu", "scripts", ".github", "README.md", ".gitignore"]

os.makedirs(os.path.dirname(OUT), exist_ok=True)
with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED) as zf:
    for item in include:
        path = os.path.join(ROOT, item)
        if os.path.isfile(path):
            zf.write(path, item)
        else:
            for dirpath, dirnames, filenames in os.walk(path):
                dirnames[:] = [d for d in dirnames if d not in ("xcuserdata",)]
                for name in filenames:
                    full = os.path.join(dirpath, name)
                    rel = os.path.relpath(full, ROOT)
                    zf.write(full, rel)

print("zip:", OUT, os.path.getsize(OUT), "bytes")
with zipfile.ZipFile(OUT) as zf:
    names = zf.namelist()
    print("entries:", len(names))
    for n in names[:8]:
        print(" ", n)

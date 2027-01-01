#!/usr/bin/env python3
"""Puts the converted models and textures from the base download back into .godot/imported.
A fresh copy of the project converts them again with tiny differences, and every one would then be sent out in updates."""
import glob, hashlib, os, struct
pck = open("../updates/base/1.pck", "rb").read()
base, folder = struct.unpack_from("<QQ", pck, 24)
count, = struct.unpack_from("<I", pck, folder); o = folder + 4; files = {}
for _ in range(count):
    n, = struct.unpack_from("<I", pck, o); name = pck[o + 4:o + 4 + n].rstrip(b"\0").decode(); o += 4 + n
    at, size = struct.unpack_from("<QQ", pck, o); md5 = pck[o + 16:o + 32]; o += 36
    if name.startswith(".godot/imported/"):
        data = pck[base + at:base + at + size]
        assert hashlib.md5(data).digest() == md5, name
        files[name] = data
md5 = lambda b: hashlib.md5(b).hexdigest(); done = 0
for info in glob.glob(".godot/imported/*.md5"):
    stem = info[:-4]; names = [n for n in files if n.startswith(stem + ".")]
    source = os.path.basename(stem).rsplit("-", 1)[0]; found = [p for p in glob.glob("assets/**/" + source, recursive=True)]
    if len(names) != 1 or len(found) != 1: continue
    if open(names[0], "rb").read() == files[names[0]]: continue
    open(names[0], "wb").write(files[names[0]])
    open(info, "w").write('source_md5="%s"\ndest_md5="%s"\n\n' % (md5(open(found[0], "rb").read()), md5(files[names[0]])))
    done += 1
print("put back", done, "converted files")

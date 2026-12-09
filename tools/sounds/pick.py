#!/usr/bin/env python3
"""Converts chosen files from the Free Firearm Sound Library (CC0) into game sounds.
map.txt lines:  <game sound id> = <path inside the library>   (paths from listing.txt)"""
import os, subprocess, sys

lib = sys.argv[1]
here = os.path.dirname(os.path.abspath(__file__))
out = os.path.join(here, "..", "..", "assets", "sfx")
os.makedirs(out, exist_ok=True)
mp = os.path.join(here, "map.txt")
if not os.path.exists(mp):
    sys.exit(0)
for line in open(mp, encoding="utf-8"):
    line = line.strip()
    if not line or line.startswith("#") or "=" not in line:
        continue
    sid, src = [x.strip() for x in line.split("=", 1)]
    parts = [x.strip() for x in src.split("|")]
    src = parts[0]
    trim = parts[1] if len(parts) > 1 and parts[1] else None
    extra = parts[2] if len(parts) > 2 else ""
    path = os.path.join(lib, src)
    if not os.path.exists(path):
        print("MISSING", src)
        continue
    af = "silenceremove=start_periods=1:start_threshold=-30dB," + (extra + "," if extra else "") + "loudnorm=I=-12:TP=-1.0"
    if trim:
        t = float(trim)
        af += ",atrim=0:%.3f,afade=t=out:st=%.3f:d=%.3f" % (t, max(t - 0.12, 0.0), min(0.12, t))
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-ac", "1", "-ar", "44100", "-af", af]
    cmd += ["-c:a", "libvorbis", "-q:a", "6", os.path.join(out, sid + ".ogg")]
    subprocess.run(cmd, check=True)
    print("OK", sid, "<-", src)

#!/usr/bin/env python3
"""Write a cover-sized wallpaper card thumbnail without blocking the shell."""

from __future__ import annotations

import os
import shutil
import subprocess
import sys

import gi

gi.require_version("GdkPixbuf", "2.0")
from gi.repository import GdkPixbuf


def cover_size(src_w: int, src_h: int, need_w: int, need_h: int) -> tuple[int, int]:
    scale = max(need_w / max(1, src_w), need_h / max(1, src_h))
    if scale >= 1:
        return src_w, src_h
    return max(1, round(src_w * scale)), max(1, round(src_h * scale))


def write_with_pixbuf(src: str, dest: str, width: int, height: int) -> None:
    pix = GdkPixbuf.Pixbuf.new_from_file_at_scale(src, width, height, True)
    if pix.get_width() > width + 2 or pix.get_height() > height + 2:
        pix = pix.scale_simple(width, height, GdkPixbuf.InterpType.HYPER)
    pix.savev(dest, "jpeg", ["quality"], ["92"])


def main() -> int:
    if len(sys.argv) != 5:
        print("usage: card-thumb.py SRC DEST NEED_W NEED_H", file=sys.stderr)
        return 2
    src, dest, need_w_s, need_h_s = sys.argv[1:]
    need_w, need_h = int(need_w_s), int(need_h_s)
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    info = GdkPixbuf.Pixbuf.get_file_info(src)
    if not info:
        return 1
    _fmt, src_w, src_h = info
    width, height = cover_size(src_w, src_h, need_w, need_h)
    tmp = f"{dest}.{os.getpid()}.tmp.jpg"
    vips = shutil.which("vipsthumbnail")
    magick = shutil.which("magick")
    try:
        if vips:
            subprocess.run(
                [vips, src, "--size", f"{width}x{height}", "-o", f"{tmp}[Q=92]"],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        elif magick:
            subprocess.run(
                [magick, src, "-resize", f"{width}x{height}", "-quality", "92", tmp],
                check=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        else:
            write_with_pixbuf(src, tmp, width, height)
        os.replace(tmp, dest)
    except Exception:
        if os.path.exists(tmp):
            os.remove(tmp)
        write_with_pixbuf(src, dest, width, height)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

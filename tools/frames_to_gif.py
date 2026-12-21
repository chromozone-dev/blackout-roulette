"""Turns <dir>/<name>_NNN.png frame sequences into <dir>/<name>.gif and <dir>/<name>_sheet.png."""
import os
import re
import sys
from collections import defaultdict

from PIL import Image

out = sys.argv[1]
groups = defaultdict(list)
for f in sorted(os.listdir(out)):
    m = re.match(r"(.+)_(\d{3})\.png$", f)
    if m:
        groups[m.group(1)].append(os.path.join(out, f))
for name, files in groups.items():
    ims = [Image.open(f).convert("RGB") for f in files]
    ims[0].save(os.path.join(out, name + ".gif"), save_all=True, append_images=ims[1:], duration=33, loop=0)
    pick = ims[::4]
    w, h = ims[0].size
    cols = 6
    sheet = Image.new("RGB", (w * cols, h * ((len(pick) + cols - 1) // cols)))
    for i, im in enumerate(pick):
        sheet.paste(im, ((i % cols) * w, (i // cols) * h))
    sheet.save(os.path.join(out, name + "_sheet.png"))
    print(f"{name}: {len(ims)} frames")

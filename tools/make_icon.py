"""LootLedger icon: the game's own leather-bound book (INV_Misc_Book_09), which the addon
uses in game by its texture path.

Usage: python tools/make_icon.py <inv_misc_book_09.png>
  source: file 133741 (interface/icons/inv_misc_book_09.blp) out of the local install,
  read with OST's tools/casc.py and saved as a PNG. It is 64x64 already.

Writes icon.ico (64/48/32/16, RGBA so the DrangedAddons manager's WPF decoder accepts it).
No icon.tga: the .toc points at the game's texture.
"""
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

src = Image.open(sys.argv[1]).convert("RGBA")
if src.size != (64, 64):
    src = src.resize((64, 64), Image.LANCZOS)
src.save(os.path.join(ROOT, "icon.ico"), sizes=[(64, 64), (48, 48), (32, 32), (16, 16)])
print("wrote icon.ico")

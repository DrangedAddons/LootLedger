"""Builds ArtData.lua: the art the calendar shows for a raid or dungeon.

Two pictures per instance, both Blizzard's own files, by file ID:
  background  the instance's loading screen. Which one is the game's data:
              Map.LoadingScreenID -> LoadingScreens (product wowf, wago.tools).
  icon        the dungeon finder's icon, Interface/LFGFrame/LFGIcon-<Name>.
              No table of this build links an instance to its icon, so the
              file is found by name: the instance's name without spaces and
              punctuation ("Molten Core" -> LFGIcon-MoltenCore). Where
              Blizzard named the file differently, ICON_NAMES below says
              which file it is. An instance with no icon gets the plain raid,
              dungeon or battleground one in the game.
Only files that are in the build are written. Each instance also says what it
is (Map.InstanceType: dungeon, raid or battleground), and the instances with
neither picture are written by name only (ART_BARE), so a note's word can be
matched to the right kind of instance.

A placeholder on the calendar has no instance, only a note ("Hyjal - 20man").
For those the script also writes the pictures by their file's name:
  ART_SCREENS  loadscreen<name>  -> file ID   (loadscreenhyjal -> "hyjal")
  ART_ICONS    LFGIcon-<name>    -> file ID   (LFGIcon-HyjalPast -> "hyjalpast")
Names of five letters or more, letters only. The addon looks a note's words up
in them when no instance matches. Nothing here is picked by hand.

Run it after a patch:

    python tools/build_art.py                 newest wowf build
    python tools/build_art.py --build 1.60.1.71309 --cache <folder>

--cache keeps the downloaded tables in a folder and reads them from there.
"""
import argparse
import csv
import io
import json
import os
import re
import urllib.request

PRODUCT = "wowf"
UA = {"User-Agent": "Mozilla/5.0"}
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "ArtData.lua")

# Instances whose icon file isn't named after them: map ID -> the file's name.
ICON_NAMES = {
    34: "StormwindStockades",   # Stormwind Stockade
    209: "ZulFarak",            # Zul'Farrak
    249: "OnyxiaEncounter",     # Onyxia's Lair
    509: "AQRuins",             # Ruins of Ahn'Qiraj
    531: "AQTemple",            # Ahn'Qiraj Temple
}
KIND_ICONS = {"raid": "raid", "dungeon": "dungeon", "pvp": "battleground"}
# Map.InstanceType -> what the addon calls it
TYPES = {"1": "dungeon", "2": "raid", "3": "pvp"}
# LoadingScreens columns, in the order tried; the last three are wide pictures
SCREENS = ("NarrowScreenFileDataID", "MainImageFileDataID", "WideScreenFileDataID", "WideScreen169FileDataID")
# a picture's name that a note's word can be: letters, five or more
WORD = re.compile(r"^[a-z]{5,}$")


def fetch(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as r:
        return r.read().decode("utf-8")


def cached(cache, name, url):
    path = cache and os.path.join(cache, name)
    if path and os.path.exists(path) and os.path.getsize(path) > 0:
        return open(path, encoding="utf-8").read()
    text = fetch(url)
    if path:
        with open(path, "w", encoding="utf-8", newline="") as f:
            f.write(text)
    return text


def table(cache, name, build):
    return list(csv.DictReader(io.StringIO(cached(cache, name + ".csv", "https://wago.tools/db2/%s/csv?build=%s" % (name, build)))))


def files(cache, search, build):
    """{file ID: file name without folder and extension} of the build's files whose path has `search`."""
    text = cached(cache, "files_%s.csv" % search, "https://wago.tools/api/files?search=%s&version=%s&format=csv" % (search, build))
    out = {}
    for line in text.splitlines():
        if ";" in line:
            fid, path = line.split(";", 1)
            out[int(fid)] = path.rsplit("/", 1)[-1].rsplit(".", 1)[0].lower()
    return out


def norm(s):
    return re.sub(r"[^a-z0-9]", "", s.lower())


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--build")
    ap.add_argument("--cache")
    a = ap.parse_args()
    build = a.build or json.loads(fetch("https://wago.tools/api/builds"))[PRODUCT][0]["version"]
    if a.cache:
        os.makedirs(a.cache, exist_ok=True)
    maps = table(a.cache, "Map", build)
    screens = {r["ID"]: r for r in table(a.cache, "LoadingScreens", build)}
    activities = table(a.cache, "GroupFinderActivity", build)
    screen_files = files(a.cache, "loadscreen", build)
    icon_files = {name[len("lfgicon-"):]: fid for fid, name in files(a.cache, "lfgicon-", build).items()}

    # the pictures by name: the old, narrow loading screens and the finder's icons
    by_screen, by_icon = {}, {}
    for fid, name in sorted(screen_files.items()):
        key = name[len("loadscreen"):].lstrip("_") if name.startswith("loadscreen") else ""
        if WORD.match(key) and not key.endswith("wide"):
            by_screen.setdefault(key, fid)
    for key, fid in sorted(icon_files.items()):
        if WORD.match(key):
            by_icon.setdefault(key, fid)

    art, names, bare = {}, {}, {}
    for r in sorted(maps, key=lambda r: int(r["ID"])):
        name = r["MapName_lang"]
        if r["InstanceType"] not in ("1", "2", "3") or not name or name.startswith("<"):
            continue
        m = int(r["ID"])
        screen = screens.get(r["LoadingScreenID"], {})
        bg, wide = 0, False
        for col in SCREENS:
            fid = int(screen.get(col) or 0)
            if fid and fid in screen_files:
                bg, wide = fid, col != SCREENS[0]
                break
        n = norm(ICON_NAMES.get(m, name))
        icon = icon_files.get(n) or (n.startswith("the") and icon_files.get(n[3:])) or 0
        if bg or icon:
            art[m] = (name, bg, icon, wide, TYPES[r["InstanceType"]])
            names.setdefault(name.lower(), m)
        else:
            bare.setdefault(name.lower(), TYPES[r["InstanceType"]])
    for name in names:
        bare.pop(name, None)
    for r in activities:
        m = int(r["MapID"] or 0)
        if m in art:
            for col in ("FullName_lang", "ShortName_lang"):
                if r.get(col):
                    names.setdefault(r[col].lower(), m)

    out = [
        "-- Generated by tools/build_art.py from the game's Map, LoadingScreens and",
        "-- GroupFinderActivity tables and its file list (wago.tools, product %s, build %s)." % (PRODUCT, build),
        "-- Regenerate rather than edit.",
        "--   NS.ART[instance map ID] = { loading screen file ID, icon file ID, wide picture, kind }; 0 = it has none",
        "--   NS.ART_BARE[name in lower case] = kind: the instances the game has neither picture for",
        "--   NS.ART_NAMES[name in lower case] = instance map ID: the instances' and the group finder's names",
        "--   NS.ART_KIND[kind] = the plain icon for a raid, a dungeon or a battleground",
        "--   NS.ART_SCREENS[name] = file ID of the loading screen file named loadscreen<name>",
        "--   NS.ART_ICONS[name] = file ID of the finder icon file named LFGIcon-<name>",
        "--   (the last two are for a placeholder's note: see NS.PlanArt)",
        "local ADDON, NS = ...",
        "",
        "NS.ART_BUILD = %s" % lua_str(build),
        "NS.ART_KIND = { %s }" % ", ".join("%s = %d" % (k, icon_files[v]) for k, v in sorted(KIND_ICONS.items()) if v in icon_files),
        "NS.ART = {",
    ]
    for m in sorted(art):
        name, bg, icon, wide, kind = art[m]
        out.append("    [%d] = { %d, %d, %s, %s }, -- %s" % (m, bg, icon, "true" if wide else "false", lua_str(kind), name))
    out.append("}")
    out.append("NS.ART_BARE = {")
    for name in sorted(bare):
        out.append("    [%s] = %s," % (lua_str(name), lua_str(bare[name])))
    out.append("}")
    out.append("NS.ART_NAMES = {")
    for name in sorted(names):
        out.append("    [%s] = %d," % (lua_str(name), names[name]))
    out.append("}")
    for var, found in (("ART_SCREENS", by_screen), ("ART_ICONS", by_icon)):
        out.append("NS.%s = {" % var)
        for key in sorted(found):
            out.append("    [%s] = %d," % (lua_str(key), found[key]))
        out.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out) + "\n")
    with_icon = sum(1 for v in art.values() if v[2])
    print("%s: %d instances (%d with their own icon), %d names, build %s" % (OUT, len(art), with_icon, len(names), build))
    print("  by file name: %d loading screens, %d icons" % (len(by_screen), len(by_icon)))
    for m in sorted(art):
        if not art[m][2]:
            print("  no icon of its own: %d %s" % (m, art[m][0]))


if __name__ == "__main__":
    main()

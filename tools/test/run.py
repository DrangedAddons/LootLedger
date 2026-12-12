"""Loads the addon against mock.lua (a stand-in for the WoW frame API), runs
smoke.lua once per window look, then feeds the saved data the smoke run wrote
to tools/export.py and reads the spreadsheet back.

Usage: python tools/test/run.py [folder holding lupa] [folder for the output]
  lupa: pip install lupa, or pip install lupa --target <folder> and pass the folder.

Exit code 1 when anything fails. The mock only proves the Lua runs and the
logic holds; layout and the real game events have to be checked in game.
"""
import glob
import os
import subprocess
import sys
import tempfile

if len(sys.argv) > 1:
    sys.path.insert(0, sys.argv[1])
import lupa.lua51 as lua

HERE = os.path.dirname(os.path.abspath(__file__)).replace("\\", "/")
ROOT = os.path.dirname(os.path.dirname(HERE)).replace("\\", "/")
OUT = (sys.argv[2] if len(sys.argv) > 2 else tempfile.mkdtemp(prefix="lootledger")).replace("\\", "/")
os.makedirs(OUT, exist_ok=True)

bad = 0
for look in ("none", "eui", "forever", "classic"):
    rt = lua.LuaRuntime(unpack_returned_tuples=True)
    g = rt.globals()
    g.ADDON_DIR = ROOT
    g.MOCK = HERE + "/mock.lua"
    g.LOOK = look
    g.OUT_DIR = OUT
    try:
        rt.execute(
            'local ok, err = xpcall(function() dofile("%s/smoke.lua") end, debug.traceback) '
            "if not ok then Say(err) FAILS = 999 end" % HERE
        )
    except Exception as e:
        print("ERROR", e)
        bad += 1
        continue
    if g.FAILS != 0:
        bad += 1
print("looks failed:", bad)

# The spreadsheet tool, on the saved data the "none" look wrote.
saved = OUT + "/LootLedger.lua"
sheets = OUT + "/sheets"
res = subprocess.run([sys.executable, ROOT + "/tools/export.py", "--file", saved, "--out", sheets],
                     capture_output=True, text=True)
print(res.stdout.strip())
if res.returncode != 0:
    print("export.py failed:", res.stderr)
    bad += 1
else:
    from openpyxl import load_workbook

    def check(cond, what):
        global bad
        print(("  ok   " if cond else "  FAIL ") + what)
        if not cond:
            bad += 1

    books = glob.glob(sheets + "/**/*.xlsx", recursive=True)
    check(len(books) >= 2, "a spreadsheet per group and night (%d written)" % len(books))
    raid = [b for b in books if "2026-12-05 Molten Core" in b and "Raid Team" in b.replace("\\", "/")]
    check(len(raid) == 1, "the raid night is filed under its renamed group, one file per night")
    if raid:
        wb = load_workbook(raid[0])
        check(wb.sheetnames == ["Players by boss", "Loot by boss", "By player", "Disenchant and trash"], "four sheets")
        grid = [[("" if c.value is None else str(c.value)) for c in row] for row in wb["Players by boss"].iter_rows(min_row=4)]
        check(grid[0][:5] == ["Player", "Class", "Loot", "Lucifron", "Trash"], "grid: bosses across the top, then trash")
        names = [r[0] for r in grid[1:] if r[0]]
        check(names == ["Alice Dawn", "Bob Stonefist (trash holder)", "Tessa Quill (DE)", "Tester Mock", "Disenchanted"],
              "grid: everyone in the group down the side, roles named, then what was disenchanted (%s)" % names)
        sent = [r for r in grid if r[0] == "Disenchanted"][0]
        tessa = [r for r in grid if r[0] == "Tessa Quill (DE)"][0]
        check(sent[2] not in ("", "0") and "(Tessa Quill)" in "".join(sent[3:]) and "".join(tessa[3:]) == "",
              "grid: disenchanted drops are in their own row with who they went to, not in the disenchanter's (%s)" % sent)
        alice = [r for r in grid if r[0] == "Alice Dawn"][0]
        check("Arcanist Boots" in alice[3] and "Felheart Gloves" in alice[3] and alice[2] == "2", "grid: a cell lists what the player got from that boss")
        tester = [r for r in grid if r[0] == "Tester Mock"][0]
        check(tester[2] == "0" and tester[3] == "", "grid: a player with no loot still has a row")
        cells = [[c.value for c in row] for row in wb["Loot by boss"].iter_rows()]
        flat = [v for row in cells for v in row if v is not None]
        check("Lucifron" in flat and "Trash loot" in flat, "boss and trash sections")
        check(flat.index("Lucifron") < flat.index("Trash loot"), "bosses come before trash")
        check("Arcanist Boots" in flat and "Master loot" in flat and "Gargul" in flat, "drops with how they were given")
        check("Disenchant" in flat and "Trash holder" in flat, "marks for the disenchanter and the trash holder")
        link = [c.hyperlink.target for row in wb["Loot by boss"].iter_rows() for c in row if c.hyperlink]
        check(any("item=16800" in t for t in link), "items link to their page")
        marked = [v for row in wb["Disenchant and trash"].iter_rows() for v in (c.value for c in row) if v]
        check("Tessa Quill" in marked and "Bob Stonefist" in marked, "the third sheet lists both holders")
        players = [row[0].value for row in wb["By player"].iter_rows(min_row=5) if row[0].value]
        check(players == sorted(players, key=str.lower) and len(players) >= 3, "players listed once each, in order")

print("FAILED" if bad else "ALL OK")
sys.exit(1 if bad else 0)

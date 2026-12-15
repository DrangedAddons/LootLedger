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
        at_alice = [i for i, r in enumerate(grid) if r[0] == "Alice Dawn"][0]
        alice, under = grid[at_alice], grid[at_alice + 1]
        got = sorted([alice[3], under[3]])
        check(len(got) == 2 and "Arcanist Boots" in got[0] and "Felheart Gloves" in got[1] and under[0] == "" and alice[2] == "2",
              "grid: each drop from a boss has a cell of its own, down the player's rows (%s)" % got)
        merged = [str(m) for m in wb["Players by boss"].merged_cells.ranges]
        check(all("%s%d:%s%d" % (col, at_alice + 4, col, at_alice + 5) in merged for col in "ABC"),
              "grid: the player's name, class and count span those rows (%s)" % merged)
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
        check(players[-1] == "Disenchanted" and players[:-1] == sorted(players[:-1], key=str.lower) and len(players) >= 3
              and "Tessa Quill" not in players,
              "players listed once each, in order, then what was disenchanted: not under the disenchanter (%s)" % players)
        check("Spec" in [c.value for c in wb["Loot by boss"][4]] and "Main spec" in flat, "spec: the drops say main spec or off spec")

    # Main spec and off spec, on made-up data: what is off spec, and how it is counted.
    sys.path.insert(0, ROOT + "/tools")
    import export as ex

    off = ex.off_spec_types({"rollTypes": [{"max": 100, "label": "Main spec", "off": False}, {"max": 99, "label": "Off spec"},
                                           {"max": 98, "label": "Transmog", "off": True}, {"max": 97, "label": "OS", "off": False}]})
    check(off == {"Off spec", "Transmog"} and ex.off_spec_types({}) == {"Off spec"},
          "spec: the off spec roll types are read from the settings (%s)" % sorted(off))
    t0 = 1796500000

    def drop(name, **kw):
        d = {"item": 1, "link": "|cffa335ee|Hitem:1|h[%s]|h|r" % name, "q": 4, "t": t0, "src": "trash"}
        d.update(kw)
        return d

    loot = [drop("Main Win", to="Ann", how="roll", pick="Main spec", roll=90),
            drop("Off Win", to="Ann", how="roll", pick="Off spec", roll=50),
            drop("Old Off", to="Bea", how="roll", pick="os"),
            drop("Mog", to="Bea", how="roll", pick="Transmog"),
            drop("Gargul Off", to="Cy", how="gargul", os=True),
            drop("Gargul Old", to="Cy", how="gargul", note="off spec, soft reserved"),
            drop("Need Marked", to="Cy", how="need", spec="os"),
            drop("Off Marked Main", to="Cy", how="roll", pick="Off spec", spec="ms"),
            drop("Plain Need", to="Cy", how="need"),
            drop("Dust", to="Dee", how="ml", tag="de"),
            drop("Eve's Own", to="Eve", how="greed"),
            drop("More Dust", to="Dee", how="ml", tag="de"),
            drop("Shard", to="Dee", how="ml", tag="de", gear=False, n=3, q=3)]
    flags = [ex.is_off_spec(e, off) for e in loot]
    check(flags == [False, True, True, True, True, True, True, False, False, False, False, False, False],
          "spec: by the mark set by hand, then the roll type, then Gargul's award (%s)" % flags)
    spec_run = {"inst": "Spec Test", "roster": {"Ann": "MAGE", "Bea": "PRIEST", "Cy": "ROGUE", "Dee": "DRUID", "Eve": "HUNTER"},
                "bosses": [], "loot": loot}
    for count in (True, False):
        target = sheets + "/spec/count-%s.xlsx" % count
        ex.write_book(target, "Spec Group", ex.night_of(t0), [(spec_run, {"name": "Spec Group"}, loot)], off, count)
        wb = load_workbook(target)
        rows = [[c.value for c in row] for row in wb["By player"].iter_rows(min_row=4)]
        head = rows[0]
        by = {r[0]: r for r in rows[1:] if r[0]}
        want = {"Ann": (2 if count else 1, 1, 1), "Bea": (2 if count else 0, 0, 2), "Cy": (5 if count else 2, 2, 3)}
        got = {name: tuple(by[name][2:5]) for name in want}
        marks = [r[head.index("Marked")] for r in rows[1:] if r[head.index("Item")] in ("Dust", "More Dust")]
        check("Dee" not in by and list(by)[-2:] == ["Disenchanted", "Disenchant materials"]
              and tuple(by["Disenchanted"][2:5]) == (2, None, None) and marks == ["Disenchant: Dee", "Disenchant: Dee"],
              "by player: disenchanted drops are a block of their own at the end, each with who it went to (%s)" % marks)
        mat = by["Disenchant materials"]
        check(mat[2] == 3 and str(mat[head.index("Item")]).startswith("Shard") and mat[head.index("Marked")] == "Disenchant: Dee"
              and ex.is_mat(loot[-1]) and not ex.is_mat(loot[-2]),
              "by player: the gear that was disenchanted, then the materials from it with how many (%s)" % mat[:7])
        held = [[c.value for c in row] for row in wb["Disenchant and trash"].iter_rows(min_row=5)]
        check([r[0] for r in held] == ["Disenchant", "Disenchant", "Material"] and held[2][3] == 3,
              "marked: gear first, then materials (%s)" % [r[0] for r in held])
        check(head[:5] == ["Player", "Class", "Loot", "Main spec", "Off spec"] and got == want,
              "spec: By player has Main spec and Off spec, and Loot is %s (%s)" % ("both" if count else "main spec only", got))
        at = head.index("Spec")
        specs = [r[at] for r in rows[1:] if r[head.index("Item")]]
        check(specs.count("Off spec") == 6 and specs.count("Main spec") == 4 and specs.count(None) + specs.count("") == 3,
              "spec: each drop says which it is, and a disenchanted one neither (%s)" % specs)

        def colour(cell):
            f = cell.fill
            return (f.start_color.rgb or "")[-6:] if f is not None and f.fill_type == "solid" else None

        fills = {colour(row[at]) for row in wb["By player"].iter_rows(min_row=5) if row[at].value == "Main spec"}
        fills_off = {colour(row[at]) for row in wb["By player"].iter_rows(min_row=5) if row[at].value == "Off spec"}
        check(fills == {ex.SPEC_FILL["ms"]} and fills_off == {ex.SPEC_FILL["os"]} and ex.SPEC_FILL["ms"] != ex.SPEC_FILL["os"],
              "spec: the Spec cells are filled, main spec one colour and off spec another (%s, %s)" % (fills, fills_off))
        sheet = wb["Players by boss"]
        at_row = {row[0].value: row[0].row for row in sheet.iter_rows(min_row=5) if row[0].value}
        merged = [str(m) for m in sheet.merged_cells.ranges]

        def item(name, down=0):
            return sheet.cell(row=at_row[name] + down, column=4)

        ms_fill, os_fill = ex.SPEC_FILL["ms"], ex.SPEC_FILL["os"]
        check(item("Ann").value == "Main Win" and colour(item("Ann")) == ms_fill and item("Ann", 1).value == "Off Win"
              and colour(item("Ann", 1)) == os_fill and all("%s%d:%s%d" % (col, at_row["Ann"], col, at_row["Ann"] + 1) in merged for col in "ABC"),
              "grid: a drop to a cell, each in its spec's colour, the player's name across their rows")
        check(colour(item("Eve")) == ms_fill and colour(item("Bea")) == os_fill and colour(item("Bea", 1)) == os_fill
              and colour(item("Disenchanted")) is None and at_row["Bea"] == at_row["Ann"] + 2 and at_row["Cy"] == at_row["Bea"] + 2
              and at_row["Dee"] == at_row["Cy"] + 5 and at_row["Eve"] == at_row["Dee"] + 1
              and not any(m.startswith("A%d:" % at_row["Eve"]) for m in merged),
              "grid: a player is as many rows as their fullest boss, and nobody's loot has no spec colour (%s)" % at_row)
        check(colour(sheet.cell(row=3, column=1)) == ex.SPEC_FILL["ms"] and sheet.cell(row=3, column=1).value == "Main spec"
              and colour(sheet.cell(row=3, column=2)) == ex.SPEC_FILL["os"], "spec: the grid sheet says what the colours stand for")
        tail = [[("" if c.value is None else str(c.value)) for c in row] for row in sheet.iter_rows(min_row=5)]
        at_de = [i for i, r in enumerate(tail) if r[0] == "Disenchanted"][0]
        check(at_de == len(tail) - 3 and tail[at_de][2] == "2" and tail[at_de][3] == "Dust (Dee)" and tail[at_de + 1][:3] == ["", "", ""]
              and tail[at_de + 1][3] == "More Dust (Dee)" and tail[at_de + 2][0] == "Disenchant materials" and tail[at_de + 2][2] == "3"
              and tail[at_de + 2][3] == "Shard x3 (Dee)",
              "grid: each disenchanted drop has a cell of its own too, the first row with the name and the count (%s)" % tail[at_de:])
        boss = [[c.value for c in row] for row in wb["Loot by boss"].iter_rows(min_row=4)]
        win = [r for r in boss if r[1] == "Off Win"][0]
        check(boss[0][7] == "Spec" and win[5] == "Off spec roll" and win[7] == "Off spec", "spec: Loot by boss names the roll type and the spec")
        grid = [[("" if c.value is None else str(c.value)) for c in row] for row in wb["Players by boss"].iter_rows(min_row=4)]
        ann = [r for r in grid if r[0] == "Ann"][0]
        check(ann[2] == ("2" if count else "1") and ann[3] == "Main Win" and not any("(off spec)" in v for r in grid for v in r),
              "spec: the grid's Loot follows the same count, and no cell needs words for its spec (%s)" % ann[2:4])

print("FAILED" if bad else "ALL OK")
sys.exit(1 if bad else 0)

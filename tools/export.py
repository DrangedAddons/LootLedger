"""LootLedger spreadsheets: one formatted .xlsx per raid group and night.

The game writes LootLedger's data to disk only on /reload or logout, into
WTF/Account/<account>/SavedVariables/LootLedger.lua. This reads that file and
writes <out>/<group>/<night> <instances>.xlsx with four sheets:
  Players by boss ..... a grid: everyone in the group down the side, the bosses
                        across the top, what each player got in the cells: a
                        drop to a cell, in the colour of its spec
  Loot by boss ........ every drop under the boss it came from, then trash
  By player ........... who got what, with what was disenchanted in a block
                        of its own at the end, and a count of what each player kept:
                        main spec, off spec, and Loot (both, or main spec alone
                        when "Count off spec" is unticked in the game window)
  Disenchant and trash  what the disenchanter and the trash holder were given

Usage: python export.py [--file LootLedger.lua] [--out folder] [--group name]
                        [--night YYYY-MM-DD] [--open]
  --file   the saved data; default: the newest LootLedger.lua under this install's WTF
  --out    where the spreadsheets go; default: Documents/LootLedger
  --group  only this raid group (its name as shown in game)
  --night  only this night; a raid that runs past midnight stays on the evening's date
  --open   open the output folder when done

Needs openpyxl: python -m pip install openpyxl
"""
import argparse
import glob
import os
import re
import sys
from collections import OrderedDict
from datetime import datetime, timedelta

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.abspath(os.path.join(HERE, "..", "..", "..", ".."))
ITEM_URL = "https://www.wowhead.com/forever/item=%d"
NIGHT_TURNS = 6  # the hour a new "night" starts, same as the addon

HOW = {"need": "Need", "greed": "Greed", "dis": "Disenchant roll", "roll": "Won roll",
       "ml": "Master loot", "gargul": "Gargul", "loot": "Looted"}
TAG = {"de": "Disenchant", "bank": "Trash holder"}
SPEC = {"ms": "Main spec", "os": "Off spec"}
SPEC_FILL = {"ms": "FFD9A8", "os": "BFD7FF"}  # orange and blue, as the roll types start out in the game window
OLD_PICK = {"ms": "Main spec", "os": "Off spec"}  # how 0.32 and 0.33 wrote a roll's kind
QUALITY = ["Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary"]
# item quality colours, darkened where the game's colour can't be read on white
QUALITY_FONT = ["6B6B6B", "222222", "178A00", "0064C8", "9A2FE0", "E07000"]
CLASS = {
    "WARRIOR": ("Warrior", "C79C6E"), "PALADIN": ("Paladin", "F58CBA"), "HUNTER": ("Hunter", "ABD473"),
    "ROGUE": ("Rogue", "FFF569"), "PRIEST": ("Priest", "F2F2F2"), "SHAMAN": ("Shaman", "6FA8FF"),
    "MAGE": ("Mage", "69CCF0"), "WARLOCK": ("Warlock", "B9A6E8"), "DRUID": ("Druid", "FF9A3D"),
}


# ---------------------------------------------------------------------------
#  Reading the saved data (a Lua table constructor per saved variable)
# ---------------------------------------------------------------------------
class LuaReader:
    """Just enough Lua to read what the game writes: tables, strings, numbers, booleans."""

    NUMBER = re.compile(r"-?(?:0[xX][0-9a-fA-F]+|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+)")
    NAME = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")

    def __init__(self, text):
        self.s = text
        self.i = 0

    def skip(self):
        s, n = self.s, len(self.s)
        while self.i < n:
            c = s[self.i]
            if c in " \t\r\n,;":
                self.i += 1
            elif s.startswith("--", self.i):
                end = s.find("\n", self.i)
                self.i = n if end < 0 else end
            else:
                return

    def globals(self):
        out = {}
        while True:
            self.skip()
            if self.i >= len(self.s):
                return out
            m = self.NAME.match(self.s, self.i)
            if not m:
                raise ValueError("unexpected text at offset %d" % self.i)
            self.i = m.end()
            self.skip()
            if self.s[self.i] != "=":
                raise ValueError("expected '=' at offset %d" % self.i)
            self.i += 1
            out[m.group()] = self.value()

    def value(self):
        self.skip()
        s = self.s
        c = s[self.i]
        if c == "{":
            return self.table()
        if c in "\"'":
            return self.string()
        for word, val in (("true", True), ("false", False), ("nil", None)):
            if s.startswith(word, self.i):
                self.i += len(word)
                return val
        m = self.NUMBER.match(s, self.i)
        if not m:
            raise ValueError("unexpected value at offset %d" % self.i)
        self.i = m.end()
        text = m.group()
        if text.lower().startswith(("0x", "-0x")):
            return int(text, 16)
        num = float(text)
        return int(num) if num.is_integer() else num

    def string(self):
        s = self.s
        quote = s[self.i]
        self.i += 1
        out = bytearray()
        while s[self.i] != quote:
            c = s[self.i]
            if c == "\\":
                self.i += 1
                c = s[self.i]
                m = re.compile(r"\d{1,3}").match(s, self.i)
                if m:
                    out.append(int(m.group()) & 255)
                    self.i = m.end()
                    continue
                out.append(ord({"n": "\n", "t": "\t", "r": "\r"}.get(c, c)))
            else:
                out.append(ord(c))
            self.i += 1
        self.i += 1
        return out.decode("utf-8", "replace")

    def table(self):
        s = self.s
        self.i += 1
        arr, keyed = [], OrderedDict()
        while True:
            self.skip()
            if s[self.i] == "}":
                self.i += 1
                break
            if s[self.i] == "[":
                self.i += 1
                key = self.value()
                self.skip()
                self.i += 1  # ]
                self.skip()
                self.i += 1  # =
                keyed[key] = self.value()
                continue
            m = self.NAME.match(s, self.i)
            if m:
                j = m.end()
                while s[j] in " \t\r\n":
                    j += 1
                if s[j] == "=" and s[j + 1] != "=":
                    self.i = j + 1
                    keyed[m.group()] = self.value()
                    continue
            arr.append(self.value())
        if not keyed:
            return arr
        for n, v in enumerate(arr, 1):
            keyed[n] = v
        return keyed


def as_list(t):
    """A Lua array, whether it was written positionally or with [n] = keys."""
    if isinstance(t, list):
        return t
    if isinstance(t, dict):
        return [t[k] for k in sorted(k for k in t if isinstance(k, int))]
    return []


def read_saved(path):
    with open(path, "rb") as fh:
        text = fh.read().decode("latin-1")  # bytes kept as they are; strings are decoded one by one
    db = LuaReader(text).globals().get("LootLedgerDB")
    if not isinstance(db, dict):
        raise ValueError("no LootLedgerDB in " + path)
    return db


def find_saved():
    found = glob.glob(os.path.join(GAME, "WTF", "Account", "*", "SavedVariables", "LootLedger.lua"))
    return max(found, key=os.path.getmtime) if found else None


# ---------------------------------------------------------------------------
#  Nights
# ---------------------------------------------------------------------------
def when(t):
    return datetime.fromtimestamp(t or 0)


def night_of(t):
    return (when(t) - timedelta(hours=NIGHT_TURNS)).date()


def clean_name(text):
    return re.sub(r'[<>:"/\\|?*\x00-\x1f]', "", str(text)).strip(" .") or "unnamed"


def item_name(e):
    m = re.search(r"\|h\[(.*?)\]\|h", str(e.get("link") or ""))
    return m.group(1) if m else "item %s" % e.get("item")


RECIPE_WORDS = ("Recipe:", "Pattern:", "Plans:", "Schematic:", "Formula:", "Manual:", "Design:", "Technique:")


def shown(e, floor, ignored=(), recipe_floor=None):
    """The window's "Show quality" pick: that quality and up, minus the items
    flagged to be ignored. recipe_floor: the lowest quality of recipe shown when
    the window's "Recipes follow the quality setting" box is unticked; None when
    recipes go by the same pick as everything else."""
    if e.get("item") in ignored:
        return False
    q = e.get("q")
    q = q if isinstance(q, int) else 1
    if recipe_floor is not None and (bool(e.get("recipe")) or item_name(e).startswith(RECIPE_WORDS)):
        return q >= recipe_floor
    return q >= floor


# ---------------------------------------------------------------------------
#  Main spec and off spec (the addon's NS.IsOffSpec, Core.lua)
# ---------------------------------------------------------------------------
def pick_label(e):
    """The name of the roll type a drop was won on in a loot master's roll."""
    pick = e.get("pick")
    return OLD_PICK.get(pick, pick) if isinstance(pick, str) else None


def off_spec_types(db):
    """The names of the roll types that are for off spec loot (Settings, "What
    a /roll means"). One saved before that was asked is off spec by its name."""
    rows = [t for t in as_list(db.get("rollTypes")) if isinstance(t, dict) and isinstance(t.get("label"), str)]
    if not rows:
        return {"Off spec"}
    out = set()
    for t in rows:
        off = t.get("off")
        if off is None:
            off = re.sub(r"[\s\-]", "", t["label"].lower()) in ("offspec", "os")
        if off:
            out.add(t["label"])
    return out


def is_held(e):
    """Looted by the master looter under master loot and not handed out yet:
    nobody's loot (NS.IsHeld in the addon). A marked drop isn't held."""
    return e.get("held") is True and not e.get("tag")


def is_off_spec(e, off_types):
    """The mark set by hand first, then the roll type, then Gargul's award.
    Everything else is main spec: the game's own rolls and plain loot don't say."""
    if e.get("spec") == "os":
        return True
    if e.get("spec") == "ms":
        return False
    if e.get("how") == "roll":
        return pick_label(e) in off_types
    if e.get("how") == "gargul":
        return bool(e.get("os")) or str(e.get("note") or "").startswith("off spec")
    return False


def collect(db, only_group=None, only_night=None, every=False):
    """{(group name, night): [(run, [entries of that night])]}, runs oldest first.
    every: also the drops below the quality picked in the game window."""
    floor = db.get("minQuality")
    floor = 0 if every or not isinstance(floor, int) else floor
    recipe_floor = None
    if db.get("recipeFollow") is False and not every:
        recipe_floor = db.get("recipeQuality")
        recipe_floor = recipe_floor if isinstance(recipe_floor, int) else 0
    ignore = db.get("ignore")
    ignored = set()
    if isinstance(ignore, dict) and not every:
        for key in ignore:
            try:
                ignored.add(int(key))
            except (TypeError, ValueError):
                pass
    groups = {g.get("id"): g for g in as_list(db.get("groups"))}
    pickup = db.get("pickup")
    groups[0] = pickup if isinstance(pickup, dict) and pickup.get("name") else {"name": "Pick-up runs"}
    nights = OrderedDict()
    runs = sorted(as_list(db.get("runs")), key=lambda r: r.get("start") or 0)
    for run in runs:
        group = groups.get(run.get("group"), {"name": "Group %s" % run.get("group")})
        if only_group and group["name"].lower() != only_group.lower():
            continue
        per_night = OrderedDict()
        for e in as_list(run.get("loot")):
            if not shown(e, floor, ignored, recipe_floor):
                continue
            per_night.setdefault(night_of(e.get("t")), []).append(e)
        for b in as_list(run.get("bosses")):  # a night with kills and no drops still gets a sheet
            per_night.setdefault(night_of(b.get("t")), [])
        for night, entries in per_night.items():
            if only_night and night.isoformat() != only_night:
                continue
            nights.setdefault((group["name"], night), []).append((run, group, entries))
    return nights


def sections(run, entries, night):
    """[(boss or None, [entries])] in kill order, trash last; bosses of other nights left out."""
    bosses = as_list(run.get("bosses"))
    by_boss = {i: [] for i in range(1, len(bosses) + 1)}
    trash = []
    for e in entries:
        if e.get("src") == "boss" and e.get("boss") in by_boss:
            by_boss[e["boss"]].append(e)
        else:
            trash.append(e)
    out = []
    for i, b in enumerate(bosses, 1):
        if by_boss[i] or night_of(b.get("t")) == night:
            out.append((b, by_boss[i]))
    if trash:
        out.append((None, trash))
    return out


# ---------------------------------------------------------------------------
#  Writing a workbook
# ---------------------------------------------------------------------------
def is_mat(e):
    """A drop marked as disenchanted that is no weapon or armour: what came out
    of the disenchanting. The addon saves gear = false for those (NS.IsGear)."""
    return e.get("gear") is False


def amount(e):
    n = e.get("n")
    return n if isinstance(n, int) and n > 0 else 1


def write_book(path, group_name, night, parts, off_types=frozenset(), count_os=True):
    """off_types: the roll types that are for off spec loot. count_os: whether
    off spec loot is in a player's Loot count (the window's "Count off spec")."""
    from openpyxl import Workbook
    from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
    from openpyxl.utils import get_column_letter

    def fill(hex_colour):
        return PatternFill("solid", start_color=hex_colour, end_color=hex_colour)

    thin = Side(style="thin", color="D0D0D0")
    line = Border(bottom=thin)
    head_font, head_fill = Font(bold=True, color="FFFFFF"), fill("2B2B33")
    boss_font, boss_fill = Font(bold=True, color="FFD100", size=12), fill("3A3A45")
    run_font, run_fill = Font(bold=True, color="FFFFFF", size=12), fill("7A5C00")
    tag_fill = {"de": fill("E8DAF7"), "bank": fill("FFF1C2")}
    spec_fill = {key: fill(colour) for key, colour in SPEC_FILL.items()}
    grey = Font(color="808080", italic=True)

    def header(ws, row, names, widths):
        for col, (name, width) in enumerate(zip(names, widths), 1):
            c = ws.cell(row=row, column=col, value=name)
            c.font, c.fill = head_font, head_fill
            c.alignment = Alignment(vertical="center")
            ws.column_dimensions[get_column_letter(col)].width = width
        ws.row_dimensions[row].height = 20

    def item_cell(ws, row, col, e):
        c = ws.cell(row=row, column=col, value=item_name(e))
        q = e.get("q") if isinstance(e.get("q"), int) and 0 <= e.get("q") <= 5 else 1
        c.font = Font(color=QUALITY_FONT[q], bold=q >= 3, underline=None)
        if isinstance(e.get("item"), int):
            c.hyperlink = ITEM_URL % e["item"]
        return c

    def class_cell(ws, row, col, e):
        name, colour = CLASS.get(e.get("cls") or "", ("", None))
        c = ws.cell(row=row, column=col, value=name)
        if colour:
            c.fill = fill(colour)
        return c

    def how_text(e):
        if is_held(e):
            return "Unassigned"
        text = HOW.get(e.get("how") or "loot", str(e.get("how")))
        if e.get("how") == "roll" and pick_label(e):
            text = "%s roll" % pick_label(e)  # the roll type, as the game window names it
        return text + " (not looted yet)" if e.get("wait") else text

    def spec_of(e):
        """"ms" or "os"; None for what is nobody's loot (disenchanted, held as trash loot, unassigned)."""
        if e.get("tag") or is_held(e):
            return None
        return "os" if is_off_spec(e, off_types) else "ms"

    def spec_cell(ws, row, col, e):
        spec = spec_of(e)
        c = ws.cell(row=row, column=col, value=SPEC.get(spec, ""))
        if spec in spec_fill:
            c.fill = spec_fill[spec]
        return c

    def counts(e):
        spec = spec_of(e)
        return spec == "ms" or (spec == "os" and count_os)

    loot_is = "Loot = main spec + off spec" if count_os else "Loot = main spec only (Count off spec is unticked in the game window)"

    def note_text(e):
        bits = []
        if e.get("note"):
            bits.append(str(e["note"]))
        if e.get("from"):
            bits.append("picked up by %s" % e["from"])
        if e.get("guess"):
            bits.append("boss by timing")
        return ", ".join(bits)

    def source_text(run, e):
        bosses = as_list(run.get("bosses"))
        if e.get("src") == "boss" and isinstance(e.get("boss"), int) and 1 <= e["boss"] <= len(bosses):
            return bosses[e["boss"] - 1].get("name") or "Boss"
        return "Trash" + (": %s" % e["mob"] if e.get("mob") else "")

    all_rows = [(run, e) for run, _, entries in parts for e in entries]
    instances = list(OrderedDict.fromkeys(run.get("inst") or "?" for run, _, _ in parts))
    title = "%s, %s" % (group_name, night.strftime("%A %d %B %Y"))
    kills = sum(1 for run, _, entries in parts for b, _ in sections(run, entries, night) if b)

    wb = Workbook()

    # ---- Players by boss ----
    ws = wb.active
    ws.title = "Players by boss"
    ws["A1"] = title
    ws["A1"].font = Font(bold=True, size=14)
    ws["A2"] = ("%s, without what was disenchanted or held as trash loot (held). Disenchanted drops have their own row, "
                "with who they went to. A drop's cell is in the colour of its spec." % loot_is)
    ws["A2"].font = Font(color="606060")
    # what the colours stand for
    for col, key in ((1, "ms"), (2, "os")):
        ws.cell(row=3, column=col, value=SPEC[key]).fill = spec_fill[key]
    ws.column_dimensions["A"].width = 24
    ws.column_dimensions["B"].width = 11
    ws.column_dimensions["C"].width = 7
    row = 4
    for run, group, entries in parts:
        secs = sections(run, entries, night)
        names = ["Player", "Class", "Loot"] + [(b.get("name") if b else "Trash") for b, _ in secs]
        if len(parts) > 1:
            c = ws.cell(row=row, column=1, value=run.get("inst"))
            for col in range(1, len(names) + 1):
                ws.cell(row=row, column=col).fill = run_fill
            c.font = run_font
            row += 1
        for col, name in enumerate(names, 1):
            c = ws.cell(row=row, column=col, value=name)
            c.font, c.fill = head_font, head_fill
            c.alignment = Alignment(vertical="center", wrap_text=True)
            if col > 3:
                ws.column_dimensions[get_column_letter(col)].width = 30
        ws.row_dimensions[row].height = 20
        row += 1
        roster = run.get("roster")
        people = OrderedDict()
        for name, cls in (roster.items() if isinstance(roster, dict) else []):
            people[name] = {"cls": cls or None, "cells": {}, "kept": 0}
        # what was sent to be disenchanted is nobody's loot: a row of its own, last
        # the gear first, then what came out of it
        sent = {"cls": None, "cells": {}, "kept": 0, "label": "Disenchanted"}
        mats = {"cls": None, "cells": {}, "kept": 0, "label": "Disenchant materials"}
        # what the master looter still has to hand out: a row of its own too
        unassigned = {"cls": None, "cells": {}, "kept": 0, "label": "Unassigned"}
        for n, (_, drops) in enumerate(secs):
            for e in drops:
                if is_held(e):
                    unassigned["cells"].setdefault(n, []).append(e)
                    unassigned["kept"] += 1
                    continue
                if e.get("tag") == "de":
                    part = mats if is_mat(e) else sent
                    part["cells"].setdefault(n, []).append(e)
                    part["kept"] += amount(e)
                    continue
                who = e.get("to") or "?"
                p = people.setdefault(who, {"cls": None, "cells": {}, "kept": 0})
                p["cls"] = p["cls"] or e.get("cls")
                p["cells"].setdefault(n, []).append(e)
                if counts(e):
                    p["kept"] += 1
        order = [(who, people[who]) for who in sorted(people, key=str.lower)]
        for part in (unassigned, sent, mats):
            if part["cells"]:
                order.append((None, part))
        for who, p in order:
            role = [label for key, label in (("de", "DE"), ("bank", "trash holder")) if who and group.get(key) == who]
            # A drop to a cell. A player is as many rows as their fullest boss
            # has drops, and their name, class and count each span those rows.
            height = max([len(drops) for drops in p["cells"].values()] + [1])
            last = row + height - 1
            c = ws.cell(row=row, column=1, value=p["label"] if who is None else who + (" (%s)" % ", ".join(role) if role else ""))
            c.font = Font(bold=True)
            c.alignment = Alignment(vertical="top")
            class_cell(ws, row, 2, {"cls": p["cls"]}).alignment = Alignment(vertical="top")
            ws.cell(row=row, column=3, value=p["kept"]).alignment = Alignment(vertical="top", horizontal="center")
            for n, drops in p["cells"].items():
                for i, e in enumerate(drops):
                    q = e.get("q") if isinstance(e.get("q"), int) and 0 <= e.get("q") <= 5 else 1
                    text = item_name(e) + (" x%d" % e["n"] if (e.get("n") or 1) > 1 else "")
                    if e.get("tag") == "de" or is_held(e):
                        text += " (%s)" % (e.get("to") or "?")
                    elif e.get("tag"):
                        text += " (held)"
                    c = ws.cell(row=row + i, column=4 + n, value=text)
                    c.font = Font(color=QUALITY_FONT[q], bold=q >= 3 and not e.get("tag"), underline=None)
                    if isinstance(e.get("item"), int):
                        c.hyperlink = ITEM_URL % e["item"]
                    c.alignment = Alignment(vertical="top", wrap_text=True)
                    if spec_of(e) in spec_fill:
                        c.fill = spec_fill[spec_of(e)]
            # a line under the player: along their last row, and under the cells that span
            for col in range(4, len(names) + 1):
                ws.cell(row=last, column=col).border = line
            for col in range(1, 4):
                ws.cell(row=row, column=col).border = line
                if height > 1:
                    ws.merge_cells(start_row=row, start_column=col, end_row=last, end_column=col)
            row += height
        row += 1
    ws.freeze_panes = "D4" if len(parts) > 1 else "D5"
    ws.page_setup.orientation = "landscape"
    ws.page_setup.fitToWidth = 1
    ws.page_setup.fitToHeight = 0
    ws.sheet_properties.pageSetUpPr.fitToPage = True

    # ---- Loot by boss ----
    ws = wb.create_sheet("Loot by boss")
    ws["A1"] = title
    ws["A1"].font = Font(bold=True, size=14)
    ws["A2"] = "%s  |  %d bosses  |  %d drops" % (", ".join(instances), kills, len(all_rows))
    ws["A2"].font = Font(color="606060")
    cols = ["Time", "Item", "Qty", "Received by", "Class", "How", "Roll", "Spec", "Marked", "Note"]
    widths = [8, 36, 6, 24, 11, 22, 7, 11, 14, 34]
    header(ws, 4, cols, widths)
    ws.freeze_panes = "A5"
    row = 5
    for run, group, entries in parts:
        if len(parts) > 1:
            c = ws.cell(row=row, column=1, value=run.get("inst"))
            for col in range(1, len(cols) + 1):
                ws.cell(row=row, column=col).fill = run_fill
            c.font = run_font
            row += 1
        for boss, drops in sections(run, entries, night):
            label = boss.get("name") if boss else "Trash loot"
            c = ws.cell(row=row, column=1, value=label)
            for col in range(1, len(cols) + 1):
                ws.cell(row=row, column=col).fill = boss_fill
            c.font = boss_font
            if boss:
                k = ws.cell(row=row, column=len(cols), value="killed %s" % when(boss.get("t")).strftime("%H:%M"))
                k.font = Font(color="C8C8C8", italic=True)
                k.alignment = Alignment(horizontal="right")
            ws.row_dimensions[row].height = 20
            row += 1
            if not drops:
                ws.cell(row=row, column=2, value="nothing recorded").font = grey
                row += 1
            for e in drops:
                ws.cell(row=row, column=1, value=when(e.get("t")).strftime("%H:%M"))
                item_cell(ws, row, 2, e)
                ws.cell(row=row, column=3, value=e.get("n") or 1)
                ws.cell(row=row, column=4, value=e.get("to"))
                class_cell(ws, row, 5, e)
                ws.cell(row=row, column=6, value=how_text(e))
                ws.cell(row=row, column=7, value=e.get("roll"))
                spec_cell(ws, row, 8, e)
                m = ws.cell(row=row, column=9, value=TAG.get(e.get("tag") or "", ""))
                if e.get("tag") in tag_fill:
                    m.fill = tag_fill[e["tag"]]
                text = note_text(e)
                if not boss and e.get("mob"):
                    text = ", ".join(x for x in (e["mob"], text) if x)
                ws.cell(row=row, column=10, value=text).font = Font(color="606060")
                for col in range(1, len(cols) + 1):
                    ws.cell(row=row, column=col).border = line
                row += 1
    ws.page_setup.orientation = "landscape"
    ws.page_setup.fitToWidth = 1
    ws.page_setup.fitToHeight = 0
    ws.sheet_properties.pageSetUpPr.fitToPage = True

    # ---- By player ----
    ws = wb.create_sheet("By player")
    ws["A1"] = title
    ws["A1"].font = Font(bold=True, size=14)
    ws["A2"] = ("%s. Unassigned loot (with the master looter, not handed out yet), disenchanted gear, then the "
                "materials from it, are in blocks of their own at the end; they and held trash loot are nobody's loot." % loot_is)
    ws["A2"].font = Font(color="606060")
    players = OrderedDict()
    sent = []  # what was sent to be disenchanted: not the disenchanter's, a block of its own, last
    unassigned = []  # what the master looter still has to hand out
    for run, e in sorted(all_rows, key=lambda x: ((x[1].get("to") or "").lower(), x[1].get("t") or 0)):
        if is_held(e):
            unassigned.append((run, e))
        elif e.get("tag") == "de":
            sent.append((run, e))
        else:
            players.setdefault(e.get("to") or "?", []).append((run, e))
    blocks = [(player, rows, None) for player, rows in players.items()]
    # the gear that was disenchanted, then what came out of it
    for label, part in (("Unassigned", unassigned),
                        ("Disenchanted", [x for x in sent if not is_mat(x[1])]),
                        ("Disenchant materials", [x for x in sent if is_mat(x[1])])):
        if part:
            blocks.append((None, sorted(part, key=lambda x: x[1].get("t") or 0), label))
    header(ws, 4, ["Player", "Class", "Loot", "Main spec", "Off spec", "Item", "From", "How", "Roll", "Spec", "Marked", "Time"],
           [24, 11, 7, 10, 9, 36, 26, 22, 7, 11, 30, 8])
    ws.freeze_panes = "A5"
    row = 5
    for player, rows, label in blocks:
        main = sum(1 for _, e in rows if spec_of(e) == "ms")
        off = sum(1 for _, e in rows if spec_of(e) == "os")
        for n, (run, e) in enumerate(rows):
            if n == 0 and player is None:
                ws.cell(row=row, column=1, value=label).font = Font(bold=True)
                ws.cell(row=row, column=3, value=sum(amount(e) for _, e in rows)).font = grey
            elif n == 0:
                ws.cell(row=row, column=1, value=player).font = Font(bold=True)
                class_cell(ws, row, 2, e)
                ws.cell(row=row, column=3, value=main + (off if count_os else 0)).font = Font(bold=True)
                ws.cell(row=row, column=4, value=main)
                ws.cell(row=row, column=5, value=off)
            item_cell(ws, row, 6, e)
            ws.cell(row=row, column=7, value=source_text(run, e))
            ws.cell(row=row, column=8, value=how_text(e))
            ws.cell(row=row, column=9, value=e.get("roll"))
            spec_cell(ws, row, 10, e)
            marked = TAG.get(e.get("tag") or "", "")
            if player is None and is_held(e):
                marked = "Held by %s" % (e.get("to") or "?")
            elif player is None:
                marked = "%s: %s" % (marked, e.get("to") or "?")  # who it was handed to
            m = ws.cell(row=row, column=11, value=marked)
            if e.get("tag") in tag_fill:
                m.fill = tag_fill[e["tag"]]
            ws.cell(row=row, column=12, value=when(e.get("t")).strftime("%H:%M"))
            row += 1
        for col in range(1, 13):
            ws.cell(row=row - 1, column=col).border = line

    # ---- Disenchant and trash ----
    ws = wb.create_sheet("Disenchant and trash")
    ws["A1"] = title
    ws["A1"].font = Font(bold=True, size=14)
    roles = []
    for _, group, _ in parts:
        for key, label in (("de", "Disenchanter"), ("bank", "Trash holder")):
            text = "%s: %s" % (label, group.get(key) or "nobody set")
            if text not in roles:
                roles.append(text)
    ws["A2"] = "  |  ".join(roles)
    ws["A2"].font = Font(color="606060")
    header(ws, 4, ["Marked", "Held by", "Item", "Qty", "Quality", "From", "Time"], [14, 24, 36, 6, 11, 26, 8])
    ws.freeze_panes = "A5"
    row = 5
    marked = [(run, e) for run, e in all_rows if e.get("tag")]
    # the gear that was disenchanted, then the materials from it, then held trash loot
    for run, e in sorted(marked, key=lambda x: (x[1].get("tag"), is_mat(x[1]), x[1].get("t") or 0)):
        m = ws.cell(row=row, column=1, value="Material" if e["tag"] == "de" and is_mat(e) else TAG.get(e["tag"], e["tag"]))
        if e["tag"] in tag_fill:
            m.fill = tag_fill[e["tag"]]
        ws.cell(row=row, column=2, value=e.get("to"))
        item_cell(ws, row, 3, e)
        ws.cell(row=row, column=4, value=e.get("n") or 1)
        q = e.get("q") if isinstance(e.get("q"), int) and 0 <= e.get("q") <= 5 else 1
        ws.cell(row=row, column=5, value=QUALITY[q])
        ws.cell(row=row, column=6, value=source_text(run, e))
        ws.cell(row=row, column=7, value=when(e.get("t")).strftime("%H:%M"))
        row += 1
    if not marked:
        ws.cell(row=row, column=1, value="nothing marked this night").font = grey

    os.makedirs(os.path.dirname(path), exist_ok=True)
    wb.save(path)
    return len(all_rows)


def main():
    ap = argparse.ArgumentParser(description="Write LootLedger's saved loot as one .xlsx per raid group and night.")
    ap.add_argument("--file")
    ap.add_argument("--out", default=os.path.join(os.path.expanduser("~"), "Documents", "LootLedger"))
    ap.add_argument("--group")
    ap.add_argument("--night")
    ap.add_argument("--open", action="store_true")
    ap.add_argument("--all", action="store_true",
                    help="every recorded drop, also those below the quality picked in the game window")
    args = ap.parse_args()

    try:
        import openpyxl  # noqa: F401
    except ImportError:
        print("openpyxl is missing. Install it with:  python -m pip install openpyxl")
        return 1

    path = args.file or find_saved()
    if not path or not os.path.isfile(path):
        print("No saved LootLedger data found under %s" % os.path.join(GAME, "WTF"))
        print("The game writes it on /reload or logout. Do one of those, then run this again.")
        return 1
    print("Reading %s" % path)
    print("  last written %s" % datetime.fromtimestamp(os.path.getmtime(path)).strftime("%Y-%m-%d %H:%M"))
    db = read_saved(path)
    nights = collect(db, args.group, args.night, args.all)
    off_types, count_os = off_spec_types(db), db.get("countOffSpec") is not False
    if not nights:
        print("Nothing recorded yet" + (" for that group or night." if args.group or args.night else "."))
        return 0

    written = 0
    for (group_name, night), parts in nights.items():
        instances = list(OrderedDict.fromkeys(run.get("inst") or "?" for run, _, _ in parts))
        label = ", ".join(instances)
        if len(label) > 60:
            label = "%s and %d more" % (instances[0], len(instances) - 1)
        target = os.path.join(args.out, clean_name(group_name), "%s %s.xlsx" % (night.isoformat(), clean_name(label)))
        try:
            n = write_book(target, group_name, night, parts, off_types, count_os)
        except PermissionError:
            print("  SKIPPED %s (is it open in Excel?)" % target)
            continue
        written += 1
        print("  %s  (%d drops)" % (target, n))
    print("%d spreadsheet(s) written to %s" % (written, args.out))
    if args.open and written and hasattr(os, "startfile"):
        os.startfile(args.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())

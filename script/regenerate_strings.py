"""Regenerate the packed core string macros in b2core.gsh.

Every string the core needs is listed in STRINGS below. The script packs them
into as few memtree bytes as it can and rewrites everything between the
START/END STRING BLOCK markers in b2core.gsh.

How T6 stores a script string (from the engine decomp):
  - SL_GetStringOfSize allocates len + 1 (null) + 4 (RefString header) bytes
    through MT_AllocIndex.
  - MT_GetSize rounds that to a power-of-two number of 24-byte memtree nodes.
So one string occupies 24 * 2^k bytes, and holds at most 24 * 2^k - 5 chars:
19, 43, 91, 187, 379, 763, 1531, ...

Packing strategy:
  1. Identical values are stored once, and a value that is a substring of
     another value is not stored at all (it points into the longer one).
  2. The remaining values are split into bundles so that the sum of the
     bundles' block sizes is as small as possible: at each step the search
     either puts everything left into one bundle, or fills a bundle of one of
     the two largest size classes below the remaining total as full as
     possible (subset sum) and recurses on what is left, keeping the cheapest
     result.
  3. Inside a bundle, values are chained by suffix/prefix overlap where
     possible.
  4. A bundle that holds exactly one string, with nothing else pointing into
     it, is emitted as a plain literal (no getsubstr call at runtime).

Usage:
  python script/regenerate_strings.py           rewrite core/b2core.gsh
  python script/regenerate_strings.py --check   exit 1 if core/b2core.gsh is out of date
  python script/regenerate_strings.py --scan ../T6-B2FR-PATCH
                                         also count macro usage in other dirs
"""

import argparse
import functools
import re
import sys
from pathlib import Path

# Macro name -> string value. Order here is the order the macros are emitted in.
STRINGS = {
    "S_FORMAT": "%s",
    "S_NEWLINE": "\n",
    "S_CARRIAGE": "\r",
    "S_TAB": "\t",
    "S_COLON": ":",
    "S_ARROW_OPEN": "<",
    "S_ARROW_CLOSED": ">",
    "S_TRACER": " - TRACE - ",
    "S_STRFORMAT_DOES_NOT_SUPPORT": "str_format does not support %s",
    "S_SSTR_PLAYER": "<player:",
    "S_SSTR_VEHICLE": "<vehicle:",
    "S_SSTR_ZOMBIE": "<zombie:",
    "S_SSTR_LEVEL": "<level:",
    "S_SSTR_ENTITY": "<entity:",
    "S_SSTR_FUNCTION": "<function:",
    "S_SSTR_CLOSE_DETAIL": ")>",
    "S_PLUTONIUM": "Plutonium",
    "S_BRANCH_OLDSTABLE": "-oldstable",
    "S_BRANCH_STAGING": "-staging",
    "S_HASHES_PRINT": "Showing patch checksums",
    "S_NETFRAME": "Network frame: %s",
    "S_NETFRAME_GOOD": "^2GOOD",
    "S_NETFRAME_BAD": "^1BAD",
    "S_ONLINE": "^2ONLINE",
    "S_OFFLINE": "^3OFFLINE",
    "S_PRIVATE": "^2PRIVATE",
    "S_SOLO": "^3SOLO",
    "S_UNRESTRICTED_GC": "^2UNRESTRICTED GC",
    "S_RESTRICTED_GC": "^3REDUCED GC",
    "S_TWATERMARK_SLOTS": "NO FREE TWATERMARK SLOTS",
    "S_FLASHSCRIPTHASHES": "flashScriptHashes",
    "S_CG_DRAWCHECKSUMS": "cg_drawChecksums",
    "S_CON_GAMEMSGWINDOW": "con_gameMsgWindow0LineCount",
    "S_CON_GAMEMSGWINDOW_FADEIN": "con_gameMsgWindow0FadeInTime",
    "S_CON_GAMEMSGWINDOW_TIME": "con_gameMsgWindow0MsgTime",
    "S_CON_GAMEMSGWINDOW_FADEOUT": "con_gameMsgWindow0FadeOutTime",
    "S_APPEND": "append",
    "S_WRITE": "write",
    "S_B2_FLAG_PARAM": "%s flag param must be an integer",
    "S_BURIED": "Buried",
    "S_BUS_DEPOT": "Bus Depot",
    "S_DIE_RISE": "Die Rise",
    "S_FARM": "Farm",
    "S_MOB_OF_THE_DEAD": "Mob of the Dead",
    "S_NUKETOWN": "Nuketown",
    "S_ORIGINS": "Origins",
    "S_TOWN": "Town",
    "S_SEMTEX": "Semtex",
    "S_TRANZIT": "Tranzit",
    "S_B2_LS_MAPNAME": "b2_ls_mapname",
    "S_DEBUGINFOCORNEROFFSET": "cg_debugInfoCornerOffset",
    "S_DEPOSITBOX": "depositBox",
    "S_DVARCHANGED": "dvar_changed",
    "S_GET_CLIENT_DVAR_RESPONSE": "get_client_dvar_response",
    "S_ENTITY_NUM": "entity_num",
    "S_FS_GAME": "fs_game",
    "S_GIVE_TEAM_CHARACTERS": "give_team_characters",
    "S_ASSIGN_LOWEST_UNUSED_CHARACTER_INDEX": "assign_lowest_unused_character_index",
    "S_CHECK_PERS_UPGRADE": "check_pers_upgrade",
    "S_INIT_PERSISTENT_ABILITIES": "init_persistent_abilities",
    "S_IS_PERS_SYSTEM_ACTIVE": "is_pers_system_active",
    "S_MALE": "male",
    "S_MAPNAME": "mapname",
    "S_REMOVED_ENTITY": "removed entity",
    "S_SAY": "say",
    "S_SHORTVERSION": "shortversion",
    "S_TRANSIT": "transit",
    "S_GAMEMODEGROUP": "ui_zm_gamemodegroup",
    "S_MAPSTARTLOCATION": "ui_zm_mapstartlocation",
    "S_VERSION": "version",
    "S_ERROR_LOG": "ERROR [%s]: ^1%s^7",
    "S_LS_LOG": "LS;%s;%s;%s;%s;%s\n",
    "S_MAPS_MP": "maps/mp/",
    "S_PATH_ZM_PERS_UPGRADES": "maps/mp/zombies/_zm_pers_upgrades",
    "S_PATH_ZM_PERS_UPGRADES_SYSTEM": "maps/mp/zombies/_zm_pers_upgrades_system",
    "S_MUST_BE_CALLED_ON_A_PLAYER": "%s must be called on a player",
}

HEADER_FILE = "core/b2core.gsh"
START_MARKER = "// START STRING BLOCK"
END_MARKER = "// END STRING BLOCK"
BUNDLE_PREFIX = "CORE_STRINGS_"

# Engine constants (T6 ZM / MP): memtree node size and per-string overhead.
MT_NODE_SIZE = 24
STRING_OVERHEAD = 4 + 1  # RefString header + null terminator
# Largest bundle allowed. 1531 chars = one 1536-byte block. Lower it if you want
# to keep bundles below the 1024-char getsubstr comfort zone (763).
MAX_BUNDLE_CHARS = 1531
# How many size classes the bundle search tries at each step (see solve()).
SEARCH_CLASSES = 2

GSC_ESCAPES = {"\\": "\\\\", '"': '\\"', "\n": "\\n", "\t": "\\t", "\r": "\\r"}
MACRO_NAME = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


def block_bytes(chars):
    """Memtree bytes used by one script string of `chars` characters."""
    if chars <= 0:
        return 0
    nodes_minus_one = (chars + STRING_OVERHEAD + MT_NODE_SIZE - 1) // MT_NODE_SIZE - 1
    return MT_NODE_SIZE << nodes_minus_one.bit_length()


def class_caps():
    """Max chars per size class, smallest first, up to MAX_BUNDLE_CHARS."""
    caps = []
    k = 0
    while True:
        cap = (MT_NODE_SIZE << k) - STRING_OVERHEAD
        if cap > MAX_BUNDLE_CHARS:
            return caps
        caps.append(cap)
        k += 1


def gsc_literal(value):
    out = []
    for ch in value:
        if ch in GSC_ESCAPES:
            out.append(GSC_ESCAPES[ch])
        elif " " <= ch <= "~":
            out.append(ch)
        else:
            raise ValueError(f"unsupported character {ch!r} in {value!r}")
    return '"' + "".join(out) + '"'


def validate(strings):
    errors = []
    for name, value in strings.items():
        if not MACRO_NAME.match(name):
            errors.append(f"{name!r} is not a valid macro name")
        if name.startswith(BUNDLE_PREFIX):
            errors.append(f"{name} clashes with the bundle prefix {BUNDLE_PREFIX}")
        if not isinstance(value, str) or value == "":
            errors.append(f"{name} must be a non-empty string")
            continue
        if len(value) > MAX_BUNDLE_CHARS:
            errors.append(f"{name} is longer than MAX_BUNDLE_CHARS ({len(value)} > {MAX_BUNDLE_CHARS})")
        try:
            gsc_literal(value)
        except ValueError as exc:
            errors.append(f"{name}: {exc}")
    if errors:
        sys.exit("regenerate_strings: " + "\n  ".join(["invalid STRINGS:"] + errors))


def storable_values(strings):
    """Unique values that are not contained in another value."""
    unique = sorted(set(strings.values()), key=lambda v: (-len(v), v))
    kept = []
    for value in unique:
        if not any(value in other for other in kept):
            kept.append(value)
    return kept


def max_fill(items, cap):
    """Subset of `items` (indices into LENGTHS) with the largest total <= cap.

    Items are tried longest first, so for equal totals the subset prefers long
    strings and leaves the short, easy-to-place ones for later bundles.
    """
    reach = {0: ()}
    for idx in items:
        length = LENGTHS[idx]
        for total, chosen in list(reach.items()):
            new_total = total + length
            if new_total <= cap and new_total not in reach:
                reach[new_total] = chosen + (idx,)
    best_total = max(reach)
    return frozenset(reach[best_total]) if best_total else frozenset()


LENGTHS = []
CAPS = []


@functools.lru_cache(maxsize=None)
def solve(remaining):
    """Cheapest split of `remaining` into bundles: (bytes, tuple of frozensets)."""
    if not remaining:
        return 0, ()
    total = sum(LENGTHS[i] for i in remaining)
    ordered = sorted(remaining, key=lambda i: (-LENGTHS[i], i))
    best = None
    if total <= MAX_BUNDLE_CHARS:
        best = (block_bytes(total), (remaining,))
    # Only the two largest classes below the remaining total are worth filling:
    # smaller bundles waste more per char, and trying every class makes the
    # search exponential on big string sets.
    for cap in [c for c in CAPS if c < total][-SEARCH_CLASSES:]:
        chosen = max_fill(ordered, cap)
        if not chosen:
            continue
        rest_cost, rest_bundles = solve(remaining - chosen)
        cost = block_bytes(sum(LENGTHS[i] for i in chosen)) + rest_cost
        bundles = (chosen,) + rest_bundles
        # Equal bytes: prefer fewer bundles, each one is a string table slot.
        if best is None or (cost, len(bundles)) < (best[0], len(best[1])):
            best = (cost, bundles)
    return best


def overlap(a, b):
    """Longest suffix of a that is a prefix of b."""
    for k in range(min(len(a), len(b)) - 1, 0, -1):
        if a.endswith(b[:k]):
            return k
    return 0


def chain(values):
    """Join values, merging suffix/prefix overlaps greedily."""
    parts = sorted(values, key=lambda v: (-len(v), v))
    while len(parts) > 1:
        best = (0, None, None)
        for i, a in enumerate(parts):
            for j, b in enumerate(parts):
                if i != j:
                    k = overlap(a, b)
                    if k > best[0]:
                        best = (k, i, j)
        k, i, j = best
        if k == 0:
            break
        merged = parts[i] + parts[j][k:]
        parts = [p for n, p in enumerate(parts) if n not in (i, j)] + [merged]
    return "".join(parts)


def build_bundles(strings):
    global LENGTHS, CAPS
    values = storable_values(strings)
    LENGTHS = [len(v) for v in values]
    CAPS = class_caps()
    solve.cache_clear()
    _, groups = solve(frozenset(range(len(values))))
    bundles = [chain([values[i] for i in group]) for group in groups]
    return sorted(bundles, key=lambda b: (-len(b), b))


def locate(strings, bundles):
    """Macro name -> (bundle index, start, end)."""
    located = {}
    for name, value in strings.items():
        for index, bundle in enumerate(bundles):
            start = bundle.find(value)
            if start >= 0:
                located[name] = (index, start, start + len(value))
                break
        else:
            raise RuntimeError(f"{name} was not placed in any bundle")
    return located


def render(strings, bundles, located):
    users = {}
    for name, (index, _, _) in located.items():
        users.setdefault(index, []).append(name)

    # Bundles holding exactly one whole string become plain literals.
    direct = {}
    for index, bundle in enumerate(bundles):
        names = users.get(index, [])
        if len(names) == 1 and strings[names[0]] == bundle:
            direct[names[0]] = bundle

    lines = [START_MARKER, "// Generated by script/regenerate_strings.py - edit STRINGS there and rerun, do not edit by hand"]
    bundle_names = {}
    for index, bundle in enumerate(bundles):
        if any(name in direct for name in users.get(index, [])):
            continue
        macro = f"{BUNDLE_PREFIX}{len(bundle_names)}"
        bundle_names[index] = macro
        spare = block_bytes(len(bundle)) - STRING_OVERHEAD - len(bundle)
        lines.append(f"// {macro}: {len(bundle)} chars, {block_bytes(len(bundle))} B block, {spare} chars spare")
        lines.append(f"#define {macro} {gsc_literal(bundle)}")
    for name in strings:
        if name in direct:
            lines.append(f"#define {name} {gsc_literal(direct[name])}")
        else:
            index, start, end = located[name]
            lines.append(f"#define {name} getsubstr({bundle_names[index]}, {start}, {end})")
    lines.append(END_MARKER)
    return lines


def replace_block(text, block_lines):
    newline = "\r\n" if "\r\n" in text else "\n"
    lines = text.split(newline)
    starts = [i for i, line in enumerate(lines) if line.strip() == START_MARKER]
    ends = [i for i, line in enumerate(lines) if line.strip() == END_MARKER]
    if len(starts) != 1 or len(ends) != 1 or starts[0] >= ends[0]:
        sys.exit(f"regenerate_strings: expected exactly one '{START_MARKER}' before one '{END_MARKER}' in {HEADER_FILE}")
    lines[starts[0]:ends[0] + 1] = block_lines
    return newline.join(lines)


def report_usage(strings, dirs, header):
    pattern = re.compile(r"\b(" + "|".join(map(re.escape, strings)) + r")\b")
    counts = dict.fromkeys(strings, 0)
    for directory in dirs:
        for path in sorted(Path(directory).rglob("*")):
            if path.suffix not in (".gsc", ".gsh", ".csc") or path.resolve() == header.resolve():
                continue
            text = path.read_text(encoding="latin-1")
            for match in pattern.finditer(text):
                counts[match.group(1)] += 1
    unused = [name for name, count in counts.items() if count == 0]
    if unused:
        print(f"warning: {len(unused)} macro(s) not referenced in {', '.join(map(str, dirs))}: {', '.join(unused)}")


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="do not write; exit 1 if the header is out of date")
    parser.add_argument("--scan", action="append", default=[], metavar="DIR",
                        help="extra directory to search for macro usage (repeatable)")
    args = parser.parse_args()

    here = Path(__file__).resolve().parent.parent  # repo root
    header = here / HEADER_FILE

    validate(STRINGS)
    bundles = build_bundles(STRINGS)
    located = locate(STRINGS, bundles)
    block_lines = render(STRINGS, bundles, located)

    with open(header, encoding="utf-8", newline="") as fh:
        original = fh.read()
    updated = replace_block(original, block_lines)

    packed = sum(block_bytes(len(b)) for b in bundles)
    separate = sum(block_bytes(len(v)) for v in set(STRINGS.values()))
    print(f"{len(STRINGS)} strings -> {len(bundles)} bundle(s), {packed} B memtree "
          f"(separate literals: {separate} B)")
    for bundle in bundles:
        print(f"  {len(bundle):4} chars -> {block_bytes(len(bundle)):4} B")
    report_usage(STRINGS, [here] + [Path(d) for d in args.scan], header)

    if updated == original:
        print(f"{HEADER_FILE} is up to date")
        return 0
    if args.check:
        print(f"{HEADER_FILE} is out of date, run script/regenerate_strings.py")
        return 1
    with open(header, "w", encoding="utf-8", newline="") as fh:
        fh.write(updated)
    print(f"{HEADER_FILE} updated")
    return 0


if __name__ == "__main__":
    sys.exit(main())

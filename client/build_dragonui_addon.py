#!/usr/bin/env python3
"""
Makes DragonUI the built-in Temucraft interface: its two addon folders (DragonUI, DragonUI_Options) as the server
ships them, from the Temucraft/DragonUI-Temucraft fork, ready for the release folder's addons/ (PTR: ptr/addons/).

The launcher installs everything under addons/ for every player (launcher-policy.json "installAddons", enforced),
keeps it up to date by hash, turns it back on in AddOns.txt before every start and greys out its Remove button. So
DragonUI no longer comes from GitHub through addons.json, and keeps its own SavedVariables (DragonUIDB), /dui,
/dui edit and its load-on-demand settings addon. (FrameXML can't do that: no addon name or table for its 236
"local addonName, addon = ..." files, no ADDON_LOADED for AceDB, no SavedVariables.) See
_dev/reference/dragonui-builtin-2026-12-03.md.

What it writes, per folder:
  - the fork's committed files at HEAD (git archive: no stray or uncommitted files),
  - "## X-Temucraft-Builtin: 1" in both .toc files: the interface (TemucraftDragonUI.lua, TemucraftAddOns.lua,
    TemucraftGlueAddOns.lua) locks the server's copy only; a GitHub copy (Live) has no such line,
  - DragonUI/README-DragonUI.md (upstream README: Credits and References, contributors) and DragonUI/TEMUCRAFT.txt
    (where it comes from, what we changed, the license). DragonUI's own LICENSE.txt, THIRD_PARTY_NOTICES.md and
    LICENSES/ (and DragonUI_Options/LICENSE.txt, LICENSES/) come with the archive; the build stops if one is missing.

    python3 build_dragonui_addon.py --out "<release>/ptr/addons" [--fork <DragonUI-Temucraft folder>] [--ref HEAD]

The two folders in --out are replaced (only folders that hold DragonUI's own .toc are removed first).
"""
import argparse, io, os, shutil, subprocess, sys, tarfile

HERE = os.path.dirname(os.path.abspath(__file__))
FOLDERS = ["DragonUI", "DragonUI_Options"]
MARKER = "## X-Temucraft-Builtin: 1"
# must be in what ships (MIT: the notice goes with every copy; bundled parts: their own texts)
REQUIRED = ["DragonUI/LICENSE.txt", "DragonUI/THIRD_PARTY_NOTICES.md", "DragonUI/LICENSES/GPL-2.0.txt",
            "DragonUI/LICENSES/Ace3.txt", "DragonUI_Options/LICENSE.txt", "DragonUI_Options/LICENSES/OFL-1.1.txt"]

TEMUCRAFT_TXT = """DragonUI in Temucraft
=====================

DragonUI is the Temucraft interface. The launcher installs it with the game files for every player, so it is
always there; it is not downloaded as a separate addon any more.

DragonUI is made by NeticSoul and the DragonUI contributors: https://github.com/NeticSoul/DragonUI
It is released under the MIT License (LICENSE.txt in this folder). Bundled libraries, fonts and artwork keep their
own terms: see THIRD_PARTY_NOTICES.md and the LICENSES folder. The credits of the authors and projects DragonUI
builds on are in README-DragonUI.md ("Credits and References", "Hall of Fame").

This copy is the Temucraft fork, https://github.com/Temucraft/DragonUI-Temucraft (commit {commit}), with changes
for the Temucraft server: custom races, talents between a talent and its prerequisite, flight map route points,
Temucraft defaults, the spellbook Racials tab, hosting inside the Temucraft interface (Esc menu, options), bag
auto-locks, the Professions tab, quest icon defaults, and the settings addon protected in the Addon Manager.
The changes are under the same MIT License.

Settings: /dui (also in the Options window, AddOns > DragonUI). Edit mode: /dui edit.
"""


def git(fork, *args):
    return subprocess.run(["git", "-C", fork] + list(args), check=True, stdout=subprocess.PIPE).stdout


def add_marker(toc):
    text = toc.decode("utf-8")
    nl = "\r\n" if "\r\n" in text else "\n"
    rows = [r for r in text.split(nl) if not r.startswith("## X-Temucraft-Builtin:")]
    # after the last "## " header line, so it stays in the header block
    last = max((i for i, r in enumerate(rows) if r.startswith("## ")), default=-1)
    rows.insert(last + 1, MARKER)
    return nl.join(rows).encode("utf-8")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True, help="the release addons folder (PTR: 5) Release/ptr/addons)")
    ap.add_argument("--fork", default=os.path.normpath(os.path.join(HERE, "..", "..", "..", "addons", "DragonUI-Temucraft")))
    ap.add_argument("--ref", default="HEAD")
    a = ap.parse_args()

    commit = git(a.fork, "rev-parse", "--short", a.ref).decode().strip()
    if git(a.fork, "status", "--porcelain", "--", *FOLDERS).strip():
        print("note: the fork has uncommitted changes in %s; packing %s (%s) without them" % (", ".join(FOLDERS), a.ref, commit))
    tar = tarfile.open(fileobj=io.BytesIO(git(a.fork, "archive", "--format=tar", a.ref, "README.md", *FOLDERS)))
    members = {m.name: m for m in tar.getmembers() if m.isfile()}
    missing = [p for p in REQUIRED + ["README.md"] if p not in members]
    if missing:
        sys.exit("license or credits files missing in the fork: " + ", ".join(missing))

    os.makedirs(a.out, exist_ok=True)
    for folder in FOLDERS:
        target = os.path.join(a.out, folder)
        if os.path.isdir(target):
            if not os.path.isfile(os.path.join(target, folder + ".toc")):
                sys.exit("%s is not a DragonUI folder (no %s.toc): not replacing it" % (target, folder))
            shutil.rmtree(target)

    count = size = 0
    def write(rel, data):
        nonlocal count, size
        path = os.path.join(a.out, *rel.split("/"))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(data)
        count += 1
        size += len(data)

    for name, m in sorted(members.items()):
        if name == "README.md":
            continue
        data = tar.extractfile(m).read()
        if name in ("%s/%s.toc" % (f, f) for f in FOLDERS):
            data = add_marker(data)
        write(name, data)
    write("DragonUI/README-DragonUI.md", tar.extractfile(members["README.md"]).read())
    write("DragonUI/TEMUCRAFT.txt", TEMUCRAFT_TXT.format(commit=commit).replace("\n", "\r\n").encode("utf-8"))
    print("DragonUI %s: %d files, %.1f MB -> %s" % (commit, count, size / 1048576.0, a.out))


if __name__ == "__main__":
    main()

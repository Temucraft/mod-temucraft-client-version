#!/usr/bin/env python3
"""
Builds the Temucraft interface patch: Data/patch-^.MPQ (the same for every language).

It is a Data patch on purpose: the client ranks every Data\patch-?.MPQ above every Data\<locale>\patch-<locale>-?.MPQ
(see claude/temucraft-client-patch-order-and-hd.md), and patch-5 has its own FrameXML.toc. As a locale patch (the old
patch-<locale>-T) our FrameXML.toc lost to it, TemucraftCore.lua never ran, the server never got the version and
kicked everyone. "^" ranks above every other Data patch that has interface files.

It carries
  - Interface\\GlueXML\\TemucraftVersion.lua: "Temucraft <version>" on the login screen,
  - Interface\\GlueXML\\TemucraftCharCreate.lua / TemucraftCharSelect.lua: the retail-style character create and select
    screens, on top of the client's own (TemucraftGlueData.lua: their data, made by gen_glue_data.py),
  - Interface\\TemucraftCharSummary.lua: an empty TEMUCRAFT_CHAR_SUMMARY (the launcher writes the real one, loose),
  - Interface\\TemucraftScenes.lua: the character screen scenes ("old" here; the launcher writes a loose Interface\\TemucraftScenes.lua
    with the player's choice: "new" for Character models HD, plus the scenes they picked per race),
  - Interface\\FrameXML\\Temucraft\\TemucraftIssueBug.blp: the Issue Reporter's bug icon (Blizzard's FeedbackUI icon),
  - Interface\\FrameXML\\Temucraft\\*.lua: the core (sends the version to the server, shows "out of date") and the
    module windows (mission table / companions, wardrobe, vanity, the spellbook / talents window, collections), loaded by
    FrameXML itself, so they always run like Blizzard's UI,
  - Interface\\GlueXML\\TemucraftGlueAddOns.lua: the character screen's AddOns list keeps the built-in DragonUI on
    (DragonUI's own folders are not in this patch: build_dragonui_addon.py makes them for the release's addons/),
  - FrameXML.toc / GlueXML.toc: copies of the client's own lists (base/) with those files added.

The version comes from VERSION. Put the MPQ in the launcher's patches/ folder, and the same version in
client-version.txt and in mod-temucraft-client-version.conf (Temucraft.ClientVersion.Required).

    python3 build_mpq.py [--out folder] [--stormlib path/to/libstorm.so|StormLib.dll]

base/*.toc must be the highest-priority copies of the client you ship (here: FrameXML.toc from patch-5.MPQ,
GlueXML.toc from patch-enUS-C.MPQ). If another patch changes them later, refresh base/.
"""
import argparse, ctypes, os, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
FRAME_FILES = ["Temucraft\\TemucraftCore.lua",
               # the first-login queue (before every file and addon that puts a prompt in it)
               "Temucraft\\TemucraftFirstLogin.lua",
               # the shared window look (TemucraftStyle_Window / _Inset / _Header ...), before every window that uses it
               "Temucraft\\TemucraftStyle.lua", "Temucraft\\TemucraftMissions.lua", "Temucraft\\TemucraftDisguise.lua",
               "Temucraft\\TemucraftAutoLearn.lua", "Temucraft\\TemucraftHeritage.lua",
               "Temucraft\\TemucraftSpellTabs.lua", "Temucraft\\TemucraftTankRoles.lua",
               "Temucraft\\TemucraftTokenPreview.lua", "Temucraft\\TemucraftCostumes.lua",
               "Temucraft\\TemucraftVanity.lua",
               "Temucraft\\TemucraftExpeditions.lua", "Temucraft\\TemucraftSpellInfo.lua",
               # the race tooltip's racial categories for DragonUI's spellbook Racials tab (gen_racials.py)
               "Temucraft\\TemucraftRacialCategories.lua",
               # after TemucraftSpellTabs.lua (the spell flags) and TemucraftAutoLearn.lua (the Train button)
               "Temucraft\\TemucraftStore.lua",
               # what DragonUI has taken over (before everything that asks: TemucraftPlayerSpells.lua, TemucraftInterface.lua)
               "Temucraft\\TemucraftDragonUI.lua", "Temucraft\\TemucraftPlayerSpells.lua",
               "Temucraft\\TemucraftFlyouts.lua", "Temucraft\\TemucraftSpellBook.lua", "Temucraft\\TemucraftTalentsData.lua",
               "Temucraft\\TemucraftTalents.lua", "Temucraft\\TemucraftCollectionsData.lua",
               "Temucraft\\TemucraftCollections.lua",
               # the Adventure Guide (after the style, DragonUI and collections files it uses; before the micro menu)
               "Temucraft\\TemucraftAdventureGuideData.lua", "Temucraft\\TemucraftAdventureGuide.lua",
               # the player UI overhaul (after the spellbook and collections they open)
               "Temucraft\\TemucraftInterface.lua", "Temucraft\\TemucraftGossip.lua", "Temucraft\\TemucraftTooltips.lua",
               "Temucraft\\TemucraftCharacter.lua", "Temucraft\\TemucraftMicroMenu.lua",
               "Temucraft\\TemucraftAddOns.lua", "Temucraft\\TemucraftChangelog.lua",
               # the Options window (after TemucraftInterface.lua, its "Classic options menu"; before the game menu)
               "Temucraft\\TemucraftOptions.lua", "Temucraft\\TemucraftGameMenu.lua", "Temucraft\\TemucraftTaxi.lua",
               # after TemucraftInterface.lua, TemucraftStore.lua and TemucraftMicroMenu.lua (the guild button)
               "Temucraft\\TemucraftGuild.lua", "Temucraft\\TemucraftGuildBank.lua",
               # after TemucraftCharacter.lua (its tabs and ToggleCharacter) and TemucraftInterface.lua
               "Temucraft\\TemucraftReputationData.lua", "Temucraft\\TemucraftReputation.lua",
               "Temucraft\\TemucraftCurrency.lua", "Temucraft\\TemucraftRenown.lua",
               # the Professions window (after TemucraftInterface.lua, its "Classic professions window", and TemucraftDragonUI.lua)
               "Temucraft\\TemucraftProfessions.lua",
               # the Achievements window (after TemucraftInterface.lua, its "Classic achievements window")
               "Temucraft\\TemucraftAchievements.lua",
               # the Group Finder and PvP window (after TemucraftInterface.lua, its Classic boxes, TemucraftMicroMenu.lua and
               # TemucraftAdventureGuide.lua, its link; the PvP file adds its pages to the Group Finder's window)
               "Temucraft\\TemucraftGroupFinder.lua", "Temucraft\\TemucraftGroupFinderPvP.lua",
               # after TemucraftCore.lua (the version), TemucraftStore.lua and TemucraftTooltips.lua (its lines come first)
               "Temucraft\\TemucraftIssues.lua",
               # the new-player tutorial (after TemucraftStore.lua; the Options window's Tutorials row calls it)
               "Temucraft\\TemucraftTutorialSteps.lua", "Temucraft\\TemucraftTutorial.lua",
               # the starting zone window (mod-temucraft-starting-zone; after TemucraftStyle.lua)
               "Temucraft\\TemucraftStartingZone.lua",
               # the world map's Debug checkbox (after TemucraftStore.lua, its saved setting; its data made by
               # gen_map_debug_data.py; reads the Adventure Guide data for level ranges)
               "Temucraft\\TemucraftMapDebugData.lua", "Temucraft\\TemucraftMapDebug.lua",
               # "Choose your experience" (World of Warcraft or Sandbox; after TemucraftStyle.lua, TemucraftStore.lua and
               # TemucraftFirstLogin.lua; before TemucraftSettings.lua, which reads it)
               "Temucraft\\TemucraftExperience.lua",
               # the Temucraft Settings window (mod-temucraft-player-settings; after TemucraftStyle.lua, TemucraftStore.lua,
               # TemucraftFirstLogin.lua, TemucraftTutorial.lua and TemucraftOptions.lua, where it adds Gameplay > Temucraft)
               "Temucraft\\TemucraftSettings.lua"]
# pictures (not in FrameXML.toc): Interface\\FrameXML\\<file>
ART_FILES = ["Temucraft\\TemucraftIssueBug.blp"]
# pictures for the login screens: Interface\\Glues\\<file>
# (the race ring uses the glue screen's own ring art in UI-CharacterCreatePatchwerk); the race portraits
# (CharacterCreate\TemucraftRace_<file>_<sex>.blp, gen_race_portraits.py) are added from the folder
GLUE_ART_FILES = []
# after the client's own glue files (CharacterCreate / CharacterSelect), so they can sit on top of them
# (TemucraftNameFilters.lua, TemucraftRacialsData.lua, TemucraftRacePortraits.lua: character create's data, made by
# gen_name_filters.py, gen_racials.py and gen_race_portraits.py; see GENERATORS)
GLUE_FILES = ["TemucraftGlueSafety.lua", "TemucraftVersion.lua", "TemucraftGlueData.lua", "TemucraftNameFilters.lua",
              "TemucraftRacialsData.lua", "TemucraftRacePortraits.lua", "TemucraftCharCreate.lua", "TemucraftCharSelect.lua", "TemucraftGlueOptions.lua",
              # the character screen's AddOns list: the built-in DragonUI greyed and kept on (build_dragonui_addon.py)
              "TemucraftGlueAddOns.lua"]
# listed in GlueXML.toc (after GLUE_FILES) but packed into another patch, not patch-^: TemucraftGlueMusic.lua goes into
# Data\\patch-0.MPQ with the quiet login music (_tools/client-fixes-2026-12-01/build_glue_music.py); a client without
# that patch has no such file and plays the original tracks
GLUE_FILES_ELSEWHERE = ["TemucraftGlueMusic.lua"]
# Interface\\<file> (listed as ..\\<file> in GlueXML.toc, like LoginUI.lua): the launcher writes its own loose copy
# (TemucraftCharSummary.lua: spec, professions, gold and unread mail for the character select tooltips)
ROOT_GLUE_FILES = ["TemucraftScenes.lua", "TemucraftCharSummary.lua"]


# Run before packing (unless --no-gen) when the release folder is there: they read the client's own DBCs / Ryan's
# portraits and rewrite their files in client/ (the same files are committed, so a build without the release folder
# packs those).
GENERATORS = ["gen_name_filters.py", "gen_racials.py", "gen_race_portraits.py"]


def run_generators(release, tools):
    import subprocess
    if not os.path.isdir(release) or not os.path.isdir(tools):
        print("generators skipped (no %s): packing the committed data files" % release)
        return
    dev = os.path.join(os.path.dirname(os.path.abspath(release)), "_dev")
    extra = {"gen_name_filters.py": ["--server-dbc", os.path.join(dev, "server-dbc", "dbc")],
             "gen_racials.py": ["--dbc", os.path.join(dev, "racial-bonuses-client", "DBFilesClient")],
             "gen_race_portraits.py": ["--src", os.path.join(dev, "race-portraits-130")]}
    for g in GENERATORS:
        subprocess.run([sys.executable, "-B", os.path.join(HERE, g), "--release", release, "--tools", tools] + extra[g], check=True)


def insert_before(text, marker, lines):
    rows = text.replace("\r\n", "\n").split("\n")
    rows = [r for r in rows if r.strip() not in lines]
    at = next((i for i, r in enumerate(rows) if r.strip().lower().startswith(marker)), len(rows))
    return "\r\n".join(rows[:at] + lines + rows[at:])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(HERE, "out"))
    ap.add_argument("--stormlib", default=os.environ.get("STORMLIB", os.path.expanduser("~/StormLib/b/libstorm.so")))
    ap.add_argument("--release", default=os.path.normpath(os.path.join(HERE, "..", "..", "..", "..", "5) Release")))
    ap.add_argument("--tools", default=os.path.normpath(os.path.join(HERE, "..", "..", "..", "..", "_tools")))
    ap.add_argument("--no-gen", action="store_true", help="pack the committed data files, don't run GENERATORS")
    a = ap.parse_args()
    if not a.no_gen:
        run_generators(a.release, a.tools)
    version = open(os.path.join(HERE, "VERSION")).read().strip()

    files = {}
    def add(name, data): files[name] = data if isinstance(data, bytes) else data.encode("utf-8")
    add("Interface\\FrameXML\\FrameXML.toc",
        insert_before(open(os.path.join(HERE, "base", "FrameXML.toc"), encoding="latin-1").read(), "## add new modules above", FRAME_FILES))
    add("Interface\\GlueXML\\GlueXML.toc",
        insert_before(open(os.path.join(HERE, "base", "GlueXML.toc"), encoding="latin-1").read(), "## this always runs last",
                      GLUE_FILES + GLUE_FILES_ELSEWHERE + ["..\\" + f for f in ROOT_GLUE_FILES]))
    for f in FRAME_FILES:
        add("Interface\\FrameXML\\" + f, open(os.path.join(HERE, "Interface", "FrameXML", *f.split("\\"))).read().replace("@VERSION@", version))
    for f in ART_FILES:
        add("Interface\\FrameXML\\" + f, open(os.path.join(HERE, "Interface", "FrameXML", *f.split("\\")), "rb").read())
    portraits = os.path.join(HERE, "Interface", "Glues", "CharacterCreate")
    if os.path.isdir(portraits):
        for f in sorted(os.listdir(portraits)):
            if f.startswith("TemucraftRace_") and f.lower().endswith(".blp"):
                add("Interface\\Glues\\CharacterCreate\\" + f, open(os.path.join(portraits, f), "rb").read())
    for f in GLUE_ART_FILES:
        add("Interface\\Glues\\" + f, open(os.path.join(HERE, "Interface", "Glues", *f.split("\\")), "rb").read())
    for f in GLUE_FILES:
        add("Interface\\GlueXML\\" + f, open(os.path.join(HERE, "Interface", "GlueXML", f)).read().replace("@VERSION@", version))
    for f in ROOT_GLUE_FILES:
        add("Interface\\" + f, open(os.path.join(HERE, "Interface", f)).read())

    L = ctypes.CDLL(a.stormlib); v = ctypes.c_void_p
    L.SFileCreateArchive.argtypes = [ctypes.c_char_p, ctypes.c_uint, ctypes.c_uint, ctypes.POINTER(v)]
    L.SFileAddFileEx.argtypes = [v, ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint, ctypes.c_uint, ctypes.c_uint]
    L.SFileCloseArchive.argtypes = [v]
    os.makedirs(a.out, exist_ok=True)
    mpq = os.path.join(a.out, "patch-^.MPQ")
    if os.path.exists(mpq): os.remove(mpq)
    h = v()
    # MPQ v1 with a listfile and attributes, like the client's own patches
    if not L.SFileCreateArchive(mpq.encode(), 0x00100000 | 0x00200000, 64, ctypes.byref(h)):
        sys.exit("could not create " + mpq)
    with tempfile.TemporaryDirectory() as tmp:
        for name, data in files.items():
            p = os.path.join(tmp, name.replace("\\", "_"))
            open(p, "wb").write(data)
            if not L.SFileAddFileEx(h, p.encode(), name.encode(), 0x80000200, 0x02, 0x02):
                sys.exit("could not add " + name)
    L.SFileCloseArchive(h)
    print(f"{mpq}: {len(files)} files, Temucraft {version}")


if __name__ == "__main__":
    main()

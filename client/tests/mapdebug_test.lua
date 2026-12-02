-- Stub tests for the world map Debug panel's logic (no client): lua5.1 client/tests/mapdebug_test.lua (from the module folder)
-- Uses the generated TemucraftMapDebugData.lua (the release DBCs) and the Adventure Guide data (level ranges).
local dir = string.match(arg and arg[0] or "", "^(.*)[/\\]tests[/\\]") or "client";
dofile(dir.."/Interface/FrameXML/Temucraft/TemucraftMapDebugData.lua");
dofile(dir.."/Interface/FrameXML/Temucraft/TemucraftAdventureGuideData.lua");
dofile(dir.."/Interface/FrameXML/Temucraft/TemucraftMapDebug.lua");
local L = TemucraftMapDebugLogic;
local failed = 0;
local function check(name, ok) if ( not ok ) then failed = failed + 1; print("FAIL "..name); else print("ok   "..name); end end
local function near(a, b, eps) return a and b and math.abs(a - b) <= (eps or 0.01); end

-- the data
local D = TEMUCRAFT_MAP_DEBUG;
check("data loaded", D and next(D.maps) and next(D.areas) and next(D.mapNames) and next(D.floors));
check("Elwynn row", D.maps[30] and D.maps[30][1] == 0 and D.maps[30][2] == 12 and D.maps[30][3] == "Elwynn");
check("map names", D.mapNames[0] == "Eastern Kingdoms" and D.mapNames[1] == "Kalimdor");
check("zone map", D.zoneMap[12] == 0 and D.zoneMap[14] == 1);

-- finding the map on show
local id, row = L.FindMap("Elwynn", 30);
check("find by file and id", id == 30 and row[2] == 12);
check("find by file, id off by one", (L.FindMap("Elwynn", 29)) == 30 and (L.FindMap("Elwynn", 31)) == 30);
check("find by file only", (L.FindMap("Durotar")) == 4);
check("unknown file", L.FindMap("NoSuchMap", 1) == nil and L.FindMap(nil) == nil);
check("shared file name picks the id", (L.FindMap("TheArgentColiseum", 543)) == 543 and (L.FindMap("TheArgentColiseum", 542)) == 542);

-- world coordinates (Durotar: Orgrimmar's gate at about 45, 10 is near world X 1450, Y -4340)
local b = L.Bounds(D.maps[4], 0);
local wx, wy = L.ToWorld(b, 0.45, 0.10);
check("to world", near(wx, 1455.83, 0.1) and near(wy, -4341.875, 0.1));
local x, y = L.FromWorld(b, wx, wy);
check("from world round trip", near(x, 0.45, 1e-6) and near(y, 0.10, 1e-6));
check("corners", (function() local a, c = L.ToWorld(b, 0, 0); return a == b[3] and c == b[1]; end)());
check("no bounds", L.Bounds(nil, 0) == nil and L.ToWorld(nil, 0.5, 0.5) == nil and L.FromWorld(nil, 1, 1) == nil);
check("dungeon floor bounds", (function() local f = L.Bounds({ 574, 206, "UtgardeKeep", 0, 0, 0, 0 }, 1); return f and near(f[1], 424.175) and near(f[4], 25.667); end)());
check("missing floor", L.Bounds({ 574, 206, "UtgardeKeep", 0, 0, 0, 0 }, 9) == nil);
check("zero-size row has no bounds", L.Bounds({ 574, 206, "UtgardeKeep", 0, 0, 0, 0 }, 0) == nil);

-- the target under the cursor
local t = L.Target({ row = D.maps[30], level = 0 }, 0.4212, 0.6533);
check("zone target", t and t.zoneId == 12 and t.zoneName == "Elwynn Forest" and near(t.zx, 0.4212, 1e-9) and t.mapId == 0 and t.worldX);
check("off the map", L.Target({ row = D.maps[30], level = 0 }, 1.2, 0.5) == nil and L.Target({ level = 0 }, 0.5, 0.5) == nil);
-- a point in Elwynn on the Eastern Kingdoms map: the zone's own coordinates
local ew, ey = L.ToWorld(L.Bounds(D.maps[30], 0), 0.5, 0.5);
local ax, ay = L.FromWorld(L.Bounds(D.maps[14], 0), ew, ey);
local ct = L.Target({ row = D.maps[14], level = 0, highlight = "Elwynn" }, ax, ay);
check("continent target in a zone", ct and ct.zoneId == 12 and near(ct.zx, 0.5, 1e-4) and near(ct.zy, 0.5, 1e-4));
local nt = L.Target({ row = D.maps[14], level = 0 }, ax, ay);
check("continent without a zone", nt and nt.zoneId == nil and nt.worldX and L.GoCommand(nt) == nil);
local kt = L.Target({ row = D.maps[14], level = 0, highlight = "Durotar" }, ax, ay);
check("zone on another continent ignored", kt and kt.zoneId == nil);
local dt = L.Target({ row = { 574, 206, "UtgardeKeep", 0, 0, 0, 0 }, level = 1 }, 0.5, 0.5);
check("dungeon floor: world only", dt and dt.worldX and dt.zoneId == nil);

-- commands and copy text
check("go command", L.GoCommand(t) == ".go zonexy 42.12 65.33 12");
local text = L.CopyText(t);
check("copy text", text and string.find(text, "Elwynn Forest 42.12, 65.33", 1, true) == 1
	and string.find(text, "\n.go zonexy 42.12 65.33 12\nWorld X ", 1, true) and string.find(text, " map 0$"));
check("copy text without a zone", L.CopyText(nt) and string.find(L.CopyText(nt), "^World X"));
check("copy nothing", L.CopyText(nil) == nil);

-- clicks
check("plain right-click is the map's", L.ClickAction("RightButton", false, false, false) == nil);
check("shift copies", L.ClickAction("RightButton", true, false, false) == "copy");
check("alt waypoint", L.ClickAction("RightButton", false, true, false) == "waypoint");
check("ctrl teleports", L.ClickAction("RightButton", false, false, true) == "teleport");
check("two modifiers ignored", L.ClickAction("RightButton", true, false, true) == nil);
check("left button ignored", L.ClickAction("LeftButton", true, false, false) == nil);

-- names to ids
check("zone id", L.ZoneId("Elwynn Forest") == 12 and L.ZoneId("Durotar", 1) == 14);
check("zone id on the wrong map", L.ZoneId("Durotar", 0) == nil);
check("zone id cached", L.ZoneId("Elwynn Forest") == 12);
check("subzone id", L.SubZoneId("Goldshire", 12) == 87);
check("subzone outside the zone", L.SubZoneId("Goldshire", 14) == nil);
check("no names", L.ZoneId("") == nil and L.SubZoneId(nil, 12) == nil and L.SubZoneId("Goldshire", nil) == nil);
check("map id", L.MapId("Kalimdor") == 1 and L.MapId("") == nil);
check("in zone", L.InZone(87, 12) and not L.InZone(87, 14));

-- level ranges (Adventure Guide data)
check("zone levels", L.LevelRange("Elwynn Forest") == "1-14");
check("instance levels", L.LevelRange("Ragefire Chasm") == "15-16");
check("unknown levels", L.LevelRange("Nowhere") == nil and L.LevelRange(nil) == nil);

-- minimap pin (x east, y north)
local dx, dy, dist, edge = L.MinimapOffset(0, 0, 50, 0, 200, 140, 0, false);
check("north is up", near(dx, 0) and near(dy, 35) and near(dist, 50) and not edge);
dx, dy = L.MinimapOffset(0, 0, 0, 50, 200, 140, 0, false);
check("world Y is west", near(dx, -35) and near(dy, 0));
dx, dy, dist, edge = L.MinimapOffset(0, 0, 1000, 0, 200, 140, 0, false);
check("far: on the edge", near(dx, 0) and near(dy, 70) and edge and near(dist, 1000));
dx, dy = L.MinimapOffset(0, 0, 0, 50, 200, 140, math.pi / 2, true);
check("rotating minimap: facing west puts west up", near(dx, 0, 1e-6) and near(dy, 35, 1e-6));
dx, dy = L.MinimapOffset(0, 0, 0, 50, 200, 140, math.pi / 2, false);
check("fixed minimap ignores facing", near(dx, -35) and near(dy, 0));
check("minimap yards", near(L.MinimapYards(0, false), 466.667, 0.001) and L.MinimapYards(5, true) == 50 and L.MinimapYards(nil, false) == L.MinimapYards(0, false));

---------------------------------------------------------------------------------------------------------------------
-- on the WoW API mock: the checkbox, the panel and the clicks
---------------------------------------------------------------------------------------------------------------------
local M = dofile(dir.."/tests/wowmock.lua");
M.dir = dir;
local function newUI(stored)
	local env = M.new();
	local ui = { env = env, zoomOuts = 0, store = { ["ui.mapdebug"] = stored }, shift = false, alt = false, ctrl = false, cursor = { 0, 0 } };
	-- the map's own click (WorldMapFrame.lua): right-click zooms out
	env.WorldMapButton_OnClick = function(self, button) if ( button == "RightButton" ) then ui.zoomOuts = ui.zoomOuts + 1; end end;
	env.TemucraftStore_Get = function(scope, key) return scope == "A" and ui.store[key] or nil; end;
	env.TemucraftStore_Set = function(scope, key, v) if ( scope == "A" ) then ui.store[key] = v; end end;
	env.TemucraftStore_OnReady = function(fn) fn(); end;
	env.IsShiftKeyDown = function() return ui.shift and 1 or nil; end;
	env.IsAltKeyDown = function() return ui.alt and 1 or nil; end;
	env.IsControlKeyDown = function() return ui.ctrl and 1 or nil; end;
	env.GetCursorPosition = function() return ui.cursor[1], ui.cursor[2]; end;
	env.GetMapInfo = function() return "Elwynn"; end;
	local map = env.CreateFrame("Frame", "WorldMapFrame", env.UIParent);
	local button = env.CreateFrame("Button", "WorldMapButton", map);
	local detail = env.CreateFrame("Frame", "WorldMapDetailFrame", map);
	for _, f in ipairs({ button, detail }) do
		f:SetWidth(1002); f:SetHeight(668); f.rect = { left = 0, right = 1002, bottom = 0, top = 668 };
	end
	env.CreateFrame("Frame", "Minimap", env.UIParent):SetWidth(140);
	M.load(env, dir.."/Interface/FrameXML/Temucraft/TemucraftMapDebugData.lua");
	M.load(env, dir.."/Interface/FrameXML/Temucraft/TemucraftAdventureGuideData.lua");
	M.load(env, dir.."/Interface/FrameXML/Temucraft/TemucraftMapDebug.lua");
	env.__loggedIn = true;
	M.fire(env, "PLAYER_LOGIN");
	M.tick(env, 3);
	return ui, env;
end
local function click(ui, shift, alt, ctrl)
	ui.shift, ui.alt, ui.ctrl = shift, alt, ctrl;
	ui.env.WorldMapButton_OnClick(ui.env.WorldMapButton, "RightButton");
	ui.shift, ui.alt, ui.ctrl = false, false, false;
end

local ui, env = newUI(nil);
local cb, panel = rawget(env, "TemucraftMapDebugCheck"), rawget(env, "TemucraftMapDebugPanel");
check("mock: checkbox and panel made", cb and panel and not panel:IsShown() and not cb:GetChecked());
click(ui, true, false, false);
check("mock: unticked, shift+right-click still zooms out", ui.zoomOuts == 1 and rawget(env, "TemucraftMapDebugCopy") == nil);
cb:Click();
check("mock: ticking shows the panel and saves it", panel:IsShown() and ui.store["ui.mapdebug"] == "1");
ui.cursor = { 0.4212 * 1002, 668 - 0.6533 * 668 };
M.tick(env, 3);
local ptext;
for _, f in ipairs(env.__frames) do if ( f.kind == "FontString" and f.parent == panel ) then ptext = f:GetText(); end end
check("mock: panel shows map, zone and levels", ptext and string.find(ptext, "0 Eastern Kingdoms", 1, true)
	and string.find(ptext, "12 Elwynn Forest", 1, true) and string.find(ptext, "Levels|r 1-14", 1, true));
check("mock: panel shows cursor and world", ptext and string.find(ptext, "42.120, 65.330", 1, true) and string.find(ptext, "World X", 1, true));
check("mock: panel shows the player's subzone id", ptext and string.find(ptext, "/ 24 Northshire Abbey", 1, true));
check("mock: panel shows the legend", ptext and string.find(ptext, "teleport there (GM only)", 1, true));
click(ui, false, false, false);
check("mock: plain right-click zooms out", ui.zoomOuts == 2);
click(ui, true, false, false);
local copy, box = rawget(env, "TemucraftMapDebugCopy"), rawget(env, "TemucraftMapDebugCopyBox");
check("mock: shift+right-click opens the copy box", ui.zoomOuts == 2 and copy and copy:IsShown() and box
	and string.find(box:GetText(), "Elwynn Forest 42.12, 65.33\n.go zonexy 42.12 65.33 12\n", 1, true) == 1 and box:HasFocus());
box:SetText("typed");
check("mock: the copy box is read only", string.find(box:GetText(), ".go zonexy", 1, true));
click(ui, false, true, false);
local pin, mini = rawget(env, "TemucraftMapDebugPin"), rawget(env, "TemucraftMapDebugMiniPin");
M.tick(env, 3);
check("mock: alt+right-click sets a waypoint", ui.zoomOuts == 2 and pin and pin:IsShown() and mini and mini:IsShown());
pin:Click();
M.tick(env, 3);
check("mock: clicking the pin removes it", not pin:IsShown() and not mini:IsShown());
click(ui, false, false, true);
local sent = env.__sent[#env.__sent];
check("mock: ctrl+right-click sends .go zonexy", ui.zoomOuts == 2 and sent and sent[1] == "CHAT" and sent[2] == ".go zonexy 42.12 65.33 12" and sent[3] == "SAY");
cb:Click();
check("mock: unticking hides the panel and saves it", not panel:IsShown() and ui.store["ui.mapdebug"] == "");
check("mock: no Lua errors", #M.errors(env, 0) == 0);
for _, e in ipairs(M.errors(env, 0)) do print(e); end

local ui2, env2 = newUI("1");
check("mock: saved tick comes back at login", rawget(env2, "TemucraftMapDebugCheck"):GetChecked() and rawget(env2, "TemucraftMapDebugPanel"):IsShown());
check("mock: no Lua errors (second login)", #M.errors(env2, 0) == 0);

if ( failed > 0 ) then print(failed.." failed"); os.exit(1); end
print("all passed");

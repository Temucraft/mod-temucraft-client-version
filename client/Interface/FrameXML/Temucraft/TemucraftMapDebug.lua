-- Temucraft: the world map's Debug checkbox (works with the stock map, Leatrix Maps and Questie).
-- Ticked, a small panel on the map shows the map and zone ids and names, the cursor's coordinates with more decimals
-- and in world yards (WorldMapArea.dbc / DungeonMap.dbc bounds, TemucraftMapDebugData.lua), the player's zone and
-- subzone ids, the zone's level range (the Adventure Guide data) and the instance. While it is ticked:
--   Shift+right-click: copy the coordinates (3.3.5 has no clipboard: a box opens with the text selected, Ctrl+C)
--   Alt+right-click:   a waypoint pin on the world map and the minimap (click the map pin to remove it)
--   Ctrl+right-click:  teleport there with ".go zonexy x y zoneId" (GM only: the server refuses everyone else)
-- A right-click without a modifier still zooms out. The checkbox is kept per account (TemucraftStore "A", ui.mapdebug).

TemucraftMapDebugLogic = {};
local L = TemucraftMapDebugLogic;
L.STORE_KEY = "ui.mapdebug";
-- minimap diameter in yards per zoom level (Minimap:GetZoom() 0..5), outdoors and indoors (3.3.5)
L.MINIMAP_YARDS = {
	outdoor = { 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 },
	indoor = { 300, 240, 180, 120, 80, 50 },
};

local floor, format = math.floor, string.format;

function L.Data()
	return TEMUCRAFT_MAP_DEBUG or { maps = {}, floors = {}, areas = {}, zoneMap = {}, mapNames = {} };
end

function L.Round(v, decimals)
	local m = 10 ^ (decimals or 0);
	return floor(v * m + 0.5) / m;
end

-- the WorldMapArea row of the map on show: by its file name (GetMapInfo); when two rows share it, the one whose id
-- is GetCurrentMapAreaID's (or next to it)
local byFile;
local cache = {};
function L.FindMap(fileName, areaId)
	if ( not fileName ) then return nil; end
	if ( not byFile ) then
		byFile = {};
		for id, row in pairs(L.Data().maps) do
			local list = byFile[row[3]];
			if ( not list ) then list = {}; byFile[row[3]] = list; end
			table.insert(list, id);
		end
		for _, list in pairs(byFile) do table.sort(list); end
	end
	local list = byFile[fileName];
	if ( not list ) then return nil; end
	local maps = L.Data().maps;
	if ( areaId ) then
		for _, want in ipairs({ areaId, areaId + 1, areaId - 1 }) do
			for _, id in ipairs(list) do
				if ( id == want ) then return id, maps[id]; end
			end
		end
	end
	return list[1], maps[list[1]];
end
function L.ResetIndex() byFile = nil; cache = {}; end

-- left, right (world Y at the map's left / right edge), top, bottom (world X at its top / bottom edge)
function L.Bounds(row, dungeonLevel)
	if ( not row ) then return nil; end
	if ( dungeonLevel and dungeonLevel > 0 ) then
		local floors = L.Data().floors[row[1]];
		local b = floors and floors[dungeonLevel];
		if ( b ) then return { b[1], b[2], b[3], b[4] }; end
		return nil;
	end
	if ( row[4] == row[5] or row[6] == row[7] ) then return nil; end
	return { row[4], row[5], row[6], row[7] };
end

-- map position (0..1, 0..1) to world X, Y
function L.ToWorld(b, x, y)
	if ( not b or not x or not y ) then return nil; end
	return b[3] + y * (b[4] - b[3]), b[1] + x * (b[2] - b[1]);
end

-- world X, Y to map position (0..1, 0..1)
function L.FromWorld(b, wx, wy)
	if ( not b or not wx or not wy or b[2] == b[1] or b[4] == b[3] ) then return nil; end
	return (wy - b[1]) / (b[2] - b[1]), (wx - b[3]) / (b[4] - b[3]);
end

function L.AreaName(id)
	local a = id and L.Data().areas[id];
	return a and a[2];
end

-- name lookups are cached (the panel asks ten times a second)
local function Cached(key, fn, ...)
	local v = cache[key];
	if ( v == nil ) then v = fn(...) or false; cache[key] = v; end
	return v or nil;
end

-- a map's id from its name (GetInstanceInfo), the lowest when names repeat
local function FindMapId(name)
	local best;
	for id, n in pairs(L.Data().mapNames) do
		if ( n == name and (not best or id < best) ) then best = id; end
	end
	return best;
end
function L.MapId(name)
	if ( not name or name == "" ) then return nil; end
	return Cached("m:"..name, FindMapId, name);
end

-- a top-level zone's id from its name (GetRealZoneText), on mapId when given
local FindZoneId;
function L.ZoneId(name, mapId)
	if ( not name or name == "" ) then return nil; end
	return Cached("z:"..name..":"..tostring(mapId), FindZoneId, name, mapId);
end
function FindZoneId(name, mapId)
	local d = L.Data();
	local best;
	for id, a in pairs(d.areas) do
		if ( a[1] == 0 and a[2] == name ) then
			if ( not mapId or d.zoneMap[id] == mapId ) then
				if ( not best or id < best ) then best = id; end
			end
		end
	end
	return best;
end

-- whether area id lies in zone id (through its parents)
function L.InZone(id, zoneId)
	local areas = L.Data().areas;
	for _ = 1, 10 do
		if ( id == zoneId ) then return true; end
		local a = areas[id];
		if ( not a or a[1] == 0 ) then return false; end
		id = a[1];
	end
	return false;
end

-- a subzone's id from its name (GetSubZoneText), inside zone id
local FindSubZoneId;
function L.SubZoneId(name, zoneId)
	if ( not name or name == "" or not zoneId ) then return nil; end
	return Cached("s:"..name..":"..zoneId, FindSubZoneId, name, zoneId);
end
function FindSubZoneId(name, zoneId)
	local best;
	for id, a in pairs(L.Data().areas) do
		if ( a[2] == name and id ~= zoneId and L.InZone(id, zoneId) ) then
			if ( not best or id < best ) then best = id; end
		end
	end
	return best;
end

-- "min-max" for a zone (the Adventure Guide's zone list) or an instance (its instance list), or nil
function L.LevelRange(name)
	local guide = TEMUCRAFT_ADVENTURE_GUIDE;
	if ( not name or not guide ) then return nil; end
	for _, z in ipairs(guide.zones or {}) do
		if ( z[1] == name ) then return z[2].."-"..z[3]; end
	end
	for _, inst in ipairs(guide.instances or {}) do
		if ( inst.name == name and inst.min ) then return inst.min.."-"..(inst.max or inst.min); end
	end
	return nil;
end

-- what a click does: "copy", "waypoint", "teleport" or nil (right button with exactly one modifier)
function L.ClickAction(button, shift, alt, ctrl)
	if ( button ~= "RightButton" ) then return nil; end
	local n = (shift and 1 or 0) + (alt and 1 or 0) + (ctrl and 1 or 0);
	if ( n ~= 1 ) then return nil; end
	if ( shift ) then return "copy"; end
	if ( alt ) then return "waypoint"; end
	return "teleport";
end

-- the place under the cursor. view: { row, id, level, highlight (the zone file under the cursor on a continent) },
-- x, y: 0..1 on the map. Returns { mapId, worldX, worldY, zoneId, zoneName, zx, zy (0..1 in that zone) } or nil
function L.Target(view, x, y)
	if ( not view or not view.row or not x or not y or x < 0 or x > 1 or y < 0 or y > 1 ) then return nil; end
	local row, level = view.row, view.level or 0;
	local t = { mapId = row[1] };
	t.worldX, t.worldY = L.ToWorld(L.Bounds(row, level), x, y);
	if ( level > 0 ) then
		return t;   -- a dungeon floor: no zone coordinates (.go zonexy does not take instance maps)
	end
	if ( row[2] ~= 0 ) then
		t.zoneId, t.zx, t.zy = row[2], x, y;
	elseif ( view.highlight and t.worldX ) then
		-- a continent: the zone under the cursor, in its own coordinates
		local _, zrow = L.FindMap(view.highlight);
		if ( zrow and zrow[1] == row[1] and zrow[2] ~= 0 ) then
			local zx, zy = L.FromWorld(L.Bounds(zrow, 0), t.worldX, t.worldY);
			if ( zx and zx >= 0 and zx <= 1 and zy >= 0 and zy <= 1 ) then
				t.zoneId, t.zx, t.zy = zrow[2], zx, zy;
			end
		end
	end
	if ( t.zoneId ) then t.zoneName = L.AreaName(t.zoneId); end
	return t;
end

function L.GoCommand(t)
	if ( not t or not t.zoneId ) then return nil; end
	return format(".go zonexy %.2f %.2f %d", L.Round(t.zx * 100, 2), L.Round(t.zy * 100, 2), t.zoneId);
end

-- the copy box's text
function L.CopyText(t)
	if ( not t ) then return nil; end
	local lines = {};
	if ( t.zoneId ) then
		table.insert(lines, format("%s %.2f, %.2f", t.zoneName or ("Zone "..t.zoneId), L.Round(t.zx * 100, 2), L.Round(t.zy * 100, 2)));
		table.insert(lines, L.GoCommand(t));
	end
	if ( t.worldX ) then
		table.insert(lines, format("World X %.2f Y %.2f map %d", t.worldX, t.worldY, t.mapId));
	end
	if ( #lines == 0 ) then return nil; end
	return table.concat(lines, "\n");
end

-- the minimap pin's offset in pixels from the minimap's centre (x east, y north), clamped to the edge, and the
-- distance in yards. facing: GetPlayerFacing() (radians, counterclockwise from north), rotate: rotating minimap
function L.MinimapOffset(px, py, wx, wy, yards, size, facing, rotate)
	local east, north = py - wy, wx - px;   -- world Y grows to the west
	local dist = math.sqrt(east * east + north * north);
	if ( rotate and facing ) then
		local c, s = math.cos(facing), math.sin(facing);
		east, north = east * c + north * s, -east * s + north * c;
	end
	local scale = size / yards;
	local dx, dy = east * scale, north * scale;
	local radius = size / 2;
	local r = math.sqrt(dx * dx + dy * dy);
	local edge = false;
	if ( r > radius and r > 0 ) then dx, dy, edge = dx * radius / r, dy * radius / r, true; end
	return dx, dy, dist, edge;
end

function L.MinimapYards(zoom, indoor)
	local list = indoor and L.MINIMAP_YARDS.indoor or L.MINIMAP_YARDS.outdoor;
	return list[(zoom or 0) + 1] or list[1];
end

if ( not CreateFrame ) then return; end   -- tests load only the logic

local GOLD, GREY, END = "|cffffd100", "|cff999999", "|r";
local enabled = false;
local waypoint;   -- { mapId, worldX, worldY, name }
local check, panel, text, copyFrame, mapPin, miniPin;

local function Host() return WorldMapScrollFrame or WorldMapButton; end

local function Detail() return WorldMapDetailFrame or WorldMapButton; end

-- the cursor on the map, 0..1 (also right when Leatrix Maps zooms and pans the map)
local function CursorOnMap()
	local f = Detail();
	if ( not f or not f.GetCenter ) then return nil; end
	local cx, cy = f:GetCenter();
	local w, h = f:GetWidth(), f:GetHeight();
	if ( not cx or not w or w == 0 or not h or h == 0 ) then return nil; end
	local scale = f:GetEffectiveScale();
	local mx, my = GetCursorPosition();
	local x = (mx / scale - (cx - w / 2)) / w;
	local y = ((cy + h / 2) - my / scale) / h;
	if ( x < 0 or x > 1 or y < 0 or y > 1 ) then return nil; end
	return x, y;
end

local function View()
	local fileName = GetMapInfo();
	local areaId = GetCurrentMapAreaID and GetCurrentMapAreaID();
	local id, row = L.FindMap(fileName, areaId);
	return { file = fileName, rawId = areaId, id = id, row = row, level = GetCurrentMapDungeonLevel and GetCurrentMapDungeonLevel() or 0 };
end

local function ViewName()
	local cont, zone = GetCurrentMapContinent(), GetCurrentMapZone();
	if ( cont and cont > 0 and zone and zone > 0 ) then return (select(zone, GetMapZones(cont))); end
	if ( cont and cont > 0 ) then return (select(cont, GetMapContinents())); end
	return nil;
end

local function TargetUnderCursor()
	local x, y = CursorOnMap();
	if ( not x ) then return nil; end
	local view = View();
	if ( view.row and view.row[2] == 0 and view.level == 0 and UpdateMapHighlight ) then
		local _, file = UpdateMapHighlight(x, y);
		view.highlight = file;
	end
	return L.Target(view, x, y), view, x, y;
end

-- the player's world position, from whatever map is on show
local function PlayerWorld()
	local px, py = GetPlayerMapPosition("player");
	if ( not px or (px == 0 and py == 0) ) then return nil; end
	local view = View();
	local wx, wy = L.ToWorld(L.Bounds(view.row, view.level), px, py);
	if ( not wx ) then return nil; end
	return view.row[1], wx, wy, px, py;
end

---------------------------------------------------------------------------------------------------------------------
-- the panel
---------------------------------------------------------------------------------------------------------------------
local function Label(k, v) return GOLD..k..":"..END.." "..(v or GREY.."n/a"..END); end

local function Update()
	local lines = {};
	local view = View();
	local row = view.row;
	local mapId = row and row[1];
	local mapName = mapId and L.Data().mapNames[mapId];
	local fileInfo = (view.file or "?")..", WorldMapArea "..(view.id or "?");
	if ( view.rawId and view.rawId ~= view.id ) then fileInfo = fileInfo.." (client "..view.rawId..")"; end
	if ( view.level > 0 ) then fileInfo = fileInfo..", floor "..view.level; end
	table.insert(lines, Label("Map", (mapId and (mapId.." "..(mapName or "")) or nil)));
	table.insert(lines, GREY..fileInfo..END);
	local zoneId = row and row[2] ~= 0 and row[2] or nil;
	local zoneName = (zoneId and L.AreaName(zoneId)) or ViewName();
	local range = L.LevelRange(zoneName) or L.LevelRange(ViewName());
	table.insert(lines, Label("Zone", (zoneId and (zoneId.." ") or "")..(zoneName or "")..(range and ("  "..GOLD.."Levels"..END.." "..range) or "")));

	local t, cview, cx, cy = TargetUnderCursor();
	if ( cx ) then
		local s = format("%.3f, %.3f", cx * 100, cy * 100);
		if ( t and t.worldX ) then s = s..format("   World X %.1f  Y %.1f", t.worldX, t.worldY); end
		table.insert(lines, Label("Cursor", s));
		if ( cview.highlight ) then
			table.insert(lines, Label("Under cursor", t and t.zoneId and (t.zoneId.." "..(t.zoneName or "")..format(" (%.2f, %.2f)", t.zx * 100, t.zy * 100)) or cview.highlight));
		elseif ( zoneId ) then
			table.insert(lines, Label("Under cursor", GREY.."subzone not known to the client map"..END));
		end
	else
		table.insert(lines, Label("Cursor", GREY.."off the map"..END));
	end
	if ( not (row and L.Bounds(row, view.level)) ) then
		table.insert(lines, GREY.."No WorldMapArea bounds for this map: no world X/Y"..END);
	end

	local realZone, subZone = GetRealZoneText(), GetSubZoneText();
	local iname, itype, _, diffName, maxPlayers = GetInstanceInfo();
	local imap = L.MapId(iname);
	local pZoneId = L.ZoneId(realZone, imap) or L.ZoneId(realZone);
	local pSubId = L.SubZoneId(subZone, pZoneId);
	local ps = (pZoneId and (pZoneId.." ") or "")..(realZone or "");
	if ( subZone and subZone ~= "" ) then ps = ps.." / "..(pSubId and (pSubId.." ") or "")..subZone; end
	local prange = L.LevelRange(realZone);
	if ( prange ) then ps = ps.."  "..GOLD.."Levels"..END.." "..prange; end
	table.insert(lines, Label("Player", ps));
	local _, pwx, pwy, ppx, ppy = PlayerWorld();
	if ( ppx ) then
		table.insert(lines, Label("Player here", format("%.3f, %.3f   World X %.1f  Y %.1f", ppx * 100, ppy * 100, pwx, pwy)));
	else
		local px, py = GetPlayerMapPosition("player");
		if ( px and (px ~= 0 or py ~= 0) ) then
			table.insert(lines, Label("Player here", format("%.3f, %.3f", px * 100, py * 100)));
		end
	end

	if ( itype and itype ~= "none" ) then
		local s = (imap and (imap.." ") or "")..(iname or "?").." ("..itype..((diffName and diffName ~= "") and (", "..diffName) or "")
			..((maxPlayers and maxPlayers > 0) and (", "..maxPlayers.." players") or "")..")";
		local irange = L.LevelRange(iname);
		if ( irange ) then s = s.."  "..GOLD.."Levels"..END.." "..irange; end
		table.insert(lines, Label("Instance", s));
	else
		table.insert(lines, Label("Instance", "none (open world)"));
	end
	table.insert(lines, Label("Phase", GREY.."the 3.3.5 client does not show it (GMs: .gps)"..END));
	if ( waypoint ) then
		local s = waypoint.name or format("X %.1f Y %.1f", waypoint.worldX, waypoint.worldY);
		local pm, wx, wy = PlayerWorld();
		if ( pm == waypoint.mapId ) then
			s = s..format(", %d yd", floor(math.sqrt((wx - waypoint.worldX) ^ 2 + (wy - waypoint.worldY) ^ 2) + 0.5));
		end
		table.insert(lines, Label("Waypoint", s));
	end
	table.insert(lines, " ");
	table.insert(lines, GOLD.."Shift+right-click"..END..": copy coordinates");
	table.insert(lines, GOLD.."Alt+right-click"..END..": set a waypoint (click the pin to remove)");
	table.insert(lines, GOLD.."Ctrl+right-click"..END..": teleport there (GM only)");
	table.insert(lines, GOLD.."Right-click"..END..": zoom out");
	text:SetText(table.concat(lines, "\n"));
	panel:SetHeight(text:GetHeight() + 16);
end

---------------------------------------------------------------------------------------------------------------------
-- copy box, waypoint pins, teleport
---------------------------------------------------------------------------------------------------------------------
local function ShowCopy(s)
	if ( not copyFrame ) then
		copyFrame = CreateFrame("Frame", "TemucraftMapDebugCopy", UIParent);
		copyFrame:SetFrameStrata("FULLSCREEN_DIALOG");
		copyFrame:SetToplevel(true);
		copyFrame:SetWidth(360);
		copyFrame:SetHeight(110);
		copyFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 120);
		copyFrame:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } });
		copyFrame:EnableMouse(true);
		local title = copyFrame:CreateFontString(nil, "ARTWORK", "GameFontNormal");
		title:SetPoint("TOP", copyFrame, "TOP", 0, -12);
		title:SetText("Ctrl+C to copy, Esc to close");
		local close = CreateFrame("Button", nil, copyFrame, "UIPanelCloseButton");
		close:SetPoint("TOPRIGHT", copyFrame, "TOPRIGHT", -2, -2);
		local box = CreateFrame("EditBox", "TemucraftMapDebugCopyBox", copyFrame);
		box:SetMultiLine(true);
		box:SetAutoFocus(true);
		box:SetFontObject(ChatFontNormal);
		box:SetWidth(320);
		box:SetHeight(60);
		box:SetPoint("TOPLEFT", copyFrame, "TOPLEFT", 20, -34);
		box:SetScript("OnEscapePressed", function() copyFrame:Hide(); end);
		box:SetScript("OnTextChanged", function(self)
			-- read only: typing puts the text back
			if ( self:GetText() ~= (copyFrame.value or "") ) then self:SetText(copyFrame.value or ""); self:HighlightText(); end
		end);
		box:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0); end);
		box:SetScript("OnEditFocusGained", function(self) self:HighlightText(); end);
		copyFrame:SetScript("OnHide", function() box:ClearFocus(); end);
		copyFrame.box = box;
	end
	copyFrame.value = s;
	copyFrame:Show();
	copyFrame.box:SetText(s);
	copyFrame.box:SetFocus();
	copyFrame.box:HighlightText();
end

local function ClearWaypoint()
	waypoint = nil;
	if ( mapPin ) then mapPin:Hide(); end
	if ( miniPin ) then miniPin:Hide(); end
end

local function PlaceMapPin()
	if ( not mapPin ) then return; end
	if ( not waypoint or not WorldMapFrame:IsShown() ) then mapPin:Hide(); return; end
	local view = View();
	if ( not view.row or view.row[1] ~= waypoint.mapId ) then mapPin:Hide(); return; end
	local x, y = L.FromWorld(L.Bounds(view.row, view.level), waypoint.worldX, waypoint.worldY);
	if ( not x or x < 0 or x > 1 or y < 0 or y > 1 ) then mapPin:Hide(); return; end
	local f = Detail();
	mapPin:ClearAllPoints();
	mapPin:SetPoint("CENTER", f, "TOPLEFT", x * f:GetWidth(), -y * f:GetHeight());
	mapPin:Show();
end

local function PinTooltip(self)
	if ( not waypoint ) then return; end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT");
	GameTooltip:AddLine(waypoint.name or "Waypoint", 1, 1, 1);
	local pm, wx, wy = PlayerWorld();
	if ( pm == waypoint.mapId ) then
		GameTooltip:AddLine(floor(math.sqrt((wx - waypoint.worldX) ^ 2 + (wy - waypoint.worldY) ^ 2) + 0.5).." yards", 0.8, 0.8, 0.8);
	end
	if ( self == mapPin ) then GameTooltip:AddLine("Click to remove", 0.6, 0.6, 0.6); end
	GameTooltip:Show();
end

local function MakePins()
	if ( mapPin ) then return; end
	mapPin = CreateFrame("Button", "TemucraftMapDebugPin", WorldMapButton);
	mapPin:SetWidth(16);
	mapPin:SetHeight(16);
	mapPin:SetFrameLevel(WorldMapButton:GetFrameLevel() + 15);
	local tex = mapPin:CreateTexture(nil, "OVERLAY");
	tex:SetAllPoints();
	tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1");
	mapPin:RegisterForClicks("LeftButtonUp");
	mapPin:SetScript("OnClick", ClearWaypoint);
	mapPin:SetScript("OnEnter", PinTooltip);
	mapPin:SetScript("OnLeave", function() GameTooltip:Hide(); end);
	mapPin:Hide();

	miniPin = CreateFrame("Frame", "TemucraftMapDebugMiniPin", Minimap);
	miniPin:SetWidth(12);
	miniPin:SetHeight(12);
	miniPin:SetFrameLevel(Minimap:GetFrameLevel() + 5);
	local mtex = miniPin:CreateTexture(nil, "OVERLAY");
	mtex:SetAllPoints();
	mtex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1");
	miniPin.tex = mtex;
	miniPin:EnableMouse(true);
	miniPin:SetScript("OnEnter", PinTooltip);
	miniPin:SetScript("OnLeave", function() GameTooltip:Hide(); end);
	miniPin:Hide();
	local elapsedSince = 0;
	miniPin.ticker = CreateFrame("Frame");
	miniPin.ticker:SetScript("OnUpdate", function(self, elapsed)
		elapsedSince = elapsedSince + elapsed;
		if ( elapsedSince < 0.05 ) then return; end
		elapsedSince = 0;
		if ( not waypoint ) then miniPin:Hide(); return; end
		local pm, px, py = PlayerWorld();
		if ( pm ~= waypoint.mapId ) then miniPin:Hide(); return; end
		local zoom = Minimap:GetZoom();
		local indoorZoom, outdoorZoom = tonumber(GetCVar("minimapInsideZoom")), tonumber(GetCVar("minimapZoom"));
		local indoor = indoorZoom ~= outdoorZoom and zoom == indoorZoom;
		local dx, dy, dist, edge = L.MinimapOffset(px, py, waypoint.worldX, waypoint.worldY, L.MinimapYards(zoom, indoor),
			Minimap:GetWidth(), GetPlayerFacing and GetPlayerFacing(), GetCVar("rotateMinimap") == "1");
		if ( dist < 3 ) then
			DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Temucraft:|r you reached your waypoint.");
			ClearWaypoint();
			return;
		end
		miniPin:ClearAllPoints();
		miniPin:SetPoint("CENTER", Minimap, "CENTER", dx, dy);
		miniPin:SetAlpha(edge and 0.6 or 1);
		miniPin:Show();
	end);
end

local function SetWaypoint(t)
	if ( not t or not t.worldX ) then
		UIErrorsFrame:AddMessage("No world coordinates for this map.", 1.0, 0.1, 0.1, 1.0);
		return;
	end
	MakePins();
	local name = t.zoneId and format("%s %.2f, %.2f", t.zoneName or ("Zone "..t.zoneId), t.zx * 100, t.zy * 100)
		or format("X %.1f Y %.1f", t.worldX, t.worldY);
	waypoint = { mapId = t.mapId, worldX = t.worldX, worldY = t.worldY, name = name };
	DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Temucraft:|r waypoint set: "..name);
	PlaceMapPin();
end

local function Teleport(t)
	local cmd = L.GoCommand(t);
	if ( not cmd ) then
		UIErrorsFrame:AddMessage("Teleport needs a zone map (not a continent edge or a dungeon floor).", 1.0, 0.1, 0.1, 1.0);
		return;
	end
	SendChatMessage(cmd, "SAY");   -- the server runs it for GMs; for everyone else it answers with an error
end

-- right-click with a modifier while Debug is ticked; everything else goes to the map's own click
local OrigClick = WorldMapButton_OnClick;
function WorldMapButton_OnClick(button, mouseButton, ...)
	if ( enabled ) then
		local action = L.ClickAction(mouseButton, IsShiftKeyDown(), IsAltKeyDown(), IsControlKeyDown());
		if ( action ) then
			local t = TargetUnderCursor();
			if ( action == "copy" ) then
				local s = L.CopyText(t);
				if ( s ) then ShowCopy(s); end
			elseif ( action == "waypoint" ) then
				SetWaypoint(t);
			else
				Teleport(t);
			end
			return;
		end
	end
	if ( OrigClick ) then return OrigClick(button, mouseButton, ...); end
end

---------------------------------------------------------------------------------------------------------------------
-- the checkbox
---------------------------------------------------------------------------------------------------------------------
local function SetEnabled(on, save)
	enabled = on and true or false;
	if ( check ) then check:SetChecked(enabled); end
	if ( panel ) then if ( enabled ) then panel:Show(); else panel:Hide(); end end
	if ( save and TemucraftStore_Set ) then TemucraftStore_Set("A", L.STORE_KEY, enabled and "1" or ""); end
end

local function Build()
	if ( check or not WorldMapFrame or not WorldMapButton ) then return; end
	local host = Host();
	check = CreateFrame("CheckButton", "TemucraftMapDebugCheck", WorldMapFrame, "UICheckButtonTemplate");
	check:SetWidth(22);
	check:SetHeight(22);
	check:SetPoint("TOPRIGHT", host, "TOPRIGHT", -64, -4);
	check:SetFrameLevel(WorldMapButton:GetFrameLevel() + 20);
	local label = _G["TemucraftMapDebugCheckText"];
	if ( label ) then
		label:SetText("Debug");
		label:ClearAllPoints();
		label:SetPoint("LEFT", check, "RIGHT", 0, 1);
	end
	check:SetScript("OnClick", function(self) SetEnabled(self:GetChecked(), true); end);
	check:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT");
		GameTooltip:AddLine("Map debug", 1, 1, 1);
		GameTooltip:AddLine("Map and zone ids, exact coordinates and click actions.", 0.8, 0.8, 0.8, 1);
		GameTooltip:Show();
	end);
	check:SetScript("OnLeave", function() GameTooltip:Hide(); end);

	panel = CreateFrame("Frame", "TemucraftMapDebugPanel", WorldMapFrame);
	panel:SetWidth(310);
	panel:SetHeight(120);
	panel:SetPoint("TOPRIGHT", host, "TOPRIGHT", -6, -30);
	panel:SetFrameLevel(WorldMapButton:GetFrameLevel() + 20);
	panel:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } });
	panel:SetBackdropColor(0, 0, 0, 0.8);
	panel:SetBackdropBorderColor(0.6, 0.6, 0.6, 1);
	panel:EnableMouse(false);   -- clicks go through to the map
	text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
	text:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -8);
	text:SetWidth(294);
	text:SetJustifyH("LEFT");
	text:SetJustifyV("TOP");
	local since = 1;
	panel:SetScript("OnUpdate", function(self, elapsed)
		since = since + elapsed;
		if ( since < 0.1 ) then return; end
		since = 0;
		Update();
		PlaceMapPin();
	end);
	panel:Hide();
	WorldMapFrame:HookScript("OnShow", PlaceMapPin);
	SetEnabled(enabled, false);
end

local events = CreateFrame("Frame");
events:RegisterEvent("PLAYER_LOGIN");
events:RegisterEvent("WORLD_MAP_UPDATE");
events:SetScript("OnEvent", function(self, event)
	if ( event == "PLAYER_LOGIN" ) then
		Build();
		if ( TemucraftStore_OnReady ) then
			TemucraftStore_OnReady(function() SetEnabled(TemucraftStore_Get("A", L.STORE_KEY) == "1", false); end);
		end
	elseif ( event == "WORLD_MAP_UPDATE" ) then
		PlaceMapPin();
	end
end);

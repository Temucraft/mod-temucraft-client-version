-- Stub tests for the DragonUI step-aside switch (no client): lua5.1 client/tests/dragonui_test.lua (from the module folder)
local dir = string.match(arg and arg[0] or "", "^(.*)[/\\]tests[/\\]") or "client";
local file = dir.."/Interface/FrameXML/Temucraft/TemucraftDragonUI.lua";
local failed = 0;
local function check(name, ok) if ( not ok ) then failed = failed + 1; print("FAIL "..name); else print("ok   "..name); end end

-- the logic alone
dofile(file);
local D = TemucraftDragonUILogic;
local function enabled(set) return function(module) return set[module] == true; end; end
local all = { characterpanel = true, micromenu = true, spellbook = true, talents = true, questdialog = true, addonmanager = true };
local owned = D.Resolve(true, enabled(all));
check("every overlapping piece taken", owned.char and owned.currency and owned.micro and owned.book and owned.talents and owned.gossip and owned.addons);
check("unique windows stay ours", not owned.rep and not owned.guild and not owned.gbank and not owned.menu and not owned.taxi and not owned.collections);
check("DragonUI not running: nothing taken", next(D.Resolve(false, enabled(all))) == nil);
owned = D.Resolve(true, enabled({ talents = true }));
check("one module off: ours back", owned.talents and not owned.book and not owned.char);
check("character panel covers currency too", D.Resolve(true, enabled({ characterpanel = true })).currency == true);
check("a module that errors counts as off", next(D.Resolve(true, function() error("boom"); end)) == nil);
check("note names the module", D.Note("book", { book = true }) == "DragonUI's Spellbook" and D.Note("book", {}) == nil and D.Note("rep", { rep = true }) == nil);

check("map: no note without Leatrix Maps or with DragonUI's map off", D.MapWarning(true, true, false, true) == nil and D.MapWarning(true, false, true, true) == nil and D.MapWarning(false, true, true, true) == nil);
check("map: note when both are on", D.MapWarning(true, true, true, true) ~= nil and D.MapWarning(true, true, true, false) ~= nil
	and D.MapWarning(true, true, true, true) ~= D.MapWarning(true, true, true, false));
check("questie tracker: off once beside DragonUI's", D.QuestieTrackerOff(true, true, { trackerEnabled = true }) == true);
check("questie tracker: player's choice kept after that", D.QuestieTrackerOff(true, true, { trackerEnabled = true, temucraftTracker = true }) == false);
check("questie tracker: left alone without DragonUI's tracker", D.QuestieTrackerOff(true, false, { trackerEnabled = true }) == false
	and D.QuestieTrackerOff(false, true, { trackerEnabled = true }) == false and D.QuestieTrackerOff(true, true, nil) == false);

-- the built-in DragonUI (the server's copy, "## X-Temucraft-Builtin: 1")
check("built-in: both folders, only with the marker", D.IsBuiltIn("DragonUI", "1") and D.IsBuiltIn("DragonUI_Options", "1")
	and not D.IsBuiltIn("DragonUI", nil) and not D.IsBuiltIn("DragonUI", "0") and not D.IsBuiltIn("Questie", "1"));
check("other copy: DragonUI's title in another folder", D.IsOtherCopy("DragonUI-main", "|cff1784d1DragonUI|r")
	and D.IsOtherCopy("DragonUI_Options-main", "|cff1784d1DragonUI|r |cffffffffOptions|r")
	and not D.IsOtherCopy("DragonUI", "|cff1784d1DragonUI|r") and not D.IsOtherCopy("DragonUI_AddOnSkins", "DragonUI AddOnSkins")
	and not D.IsOtherCopy("Questie", "Questie") and not D.IsOtherCopy(nil, "DragonUI"));
local on, off = D.LoginFix(true, { { name = "DragonUI", enabled = false, title = "DragonUI" }, { name = "DragonUI_Options", enabled = true },
	{ name = "DragonUI-main", enabled = true, title = "|cff1784d1DragonUI|r" }, { name = "Old-DragonUI", enabled = false, title = "DragonUI" },
	{ name = "Questie", enabled = false, title = "Questie" } });
check("login fix: the built-in back on, an enabled other copy off", #on == 1 and on[1] == "DragonUI" and #off == 1 and off[1] == "DragonUI-main");
on, off = D.LoginFix(false, { { name = "DragonUI", enabled = false }, { name = "DragonUI-main", enabled = true, title = "DragonUI" } });
check("login fix: a GitHub copy (no marker) is left alone", #on == 0 and #off == 0);

-- our AddOns list: a locked row
dofile(dir.."/Interface/FrameXML/Temucraft/TemucraftAddOns.lua");
local AL = TemucraftAddOnsLogic;
check("AddOns list: the built-in DragonUI says so", AL.Status({ locked = true, loaded = true, enabled = true }) == "Part of the interface"
	and select(2, AL.Status({ locked = true, loaded = false, enabled = false })) == "warn"
	and AL.Status({ locked = true, demand = true, enabled = true }) == "Part of the interface"
	and AL.Status({ loaded = true, enabled = true }) == "Loaded");

-- the character screen's AddOns list
dofile(dir.."/Interface/GlueXML/TemucraftGlueAddOns.lua");
local G = TemucraftGlueAddOnsLogic;
check("glue: locked with the marker, or by name when it can't be read", G.IsLocked("DragonUI", "1") and G.IsLocked("DragonUI_Options", false)
	and not G.IsLocked("DragonUI", nil) and not G.IsLocked("Questie", false));
check("glue: a locked row stays on", G.EnableValue(true, nil) == 1 and G.EnableValue(false, nil) == nil and G.EnableValue(false, 1) == 1);
do   -- the hooks on the client's AddonList (stub entries)
	local names, passed = { "Questie", "DragonUI" }, {};
	local function Button(id)
		local b = { id = id, enabled = true, checked = nil, shown = true };
		function b:GetID() return self.id; end
		function b:IsShown() return self.shown; end
		function b:SetChecked(v) self.checked = v; end
		function b:Disable() self.enabled = false; end
		function b:Enable() self.enabled = true; end
		function b:SetText(t) self.text = t; end
		return b;
	end
	MAX_ADDONS_DISPLAYED = 2;
	for i = 1, 2 do _G["AddonListEntry"..i] = Button(i); _G["AddonListEntry"..i.."Enabled"] = Button(i); _G["AddonListEntry"..i.."Status"] = Button(i); end
	GetAddOnInfo = function(i) return names[i]; end
	AddonList_Update = function() end
	AddonList_Enable = function(index, enabled) passed[index] = enabled; end
	dofile(dir.."/Interface/GlueXML/TemucraftGlueAddOns.lua");   -- no GetAddOnMetadata: by name
	AddonList_Update();
	check("glue: DragonUI's row greyed and on, the others untouched", AddonListEntry2Enabled.enabled == false and AddonListEntry2Enabled.checked == 1
		and AddonListEntry2Status.text == G.STATUS and AddonListEntry1Enabled.enabled == true and AddonListEntry1Status.text == nil);
	AddonList_Enable(2, nil); AddonList_Enable(1, nil);
	check("glue: unticking DragonUI keeps it on, others go off", passed[2] == 1 and passed[1] == nil);
	GetAddOnMetadata = function() return nil; end   -- a GitHub copy: no marker
	AddonList_Update();
	check("glue: GitHub copy not locked where the marker can be read", AddonListEntry2Enabled.enabled == true);
	GetAddOnInfo, AddonList_Update, AddonList_Enable, GetAddOnMetadata, MAX_ADDONS_DISPLAYED = nil, nil, nil, nil, nil;
	for i = 1, 2 do _G["AddonListEntry"..i], _G["AddonListEntry"..i.."Enabled"], _G["AddonListEntry"..i.."Status"] = nil, nil, nil; end
end

-- the switch in the client: a stub frame, DragonUI's addon table and PLAYER_LOGIN
local function Load(dragonLoaded, modules, skipLogin)
	local frames = {};
	CreateFrame = function()
		local f = { scripts = {}, events = {} };
		function f:RegisterEvent(e) self.events[e] = true; end
		function f:UnregisterEvent(e) self.events[e] = nil; end
		function f:SetScript(k, fn) self.scripts[k] = fn; end
		function f:Hide() end
		function f:Show() end
		table.insert(frames, f);
		return f;
	end
	DEFAULT_CHAT_FRAME = { lines = {}, AddMessage = function(self, t) table.insert(self.lines, t); end };
	local loggedIn = false;
	IsLoggedIn = function() return loggedIn; end
	IsAddOnLoaded = function(name) return dragonLoaded and name == "DragonUI"; end
	DragonUI = dragonLoaded and { db = { profile = { modules = {} } } } or nil;
	if ( DragonUI ) then
		for k, v in pairs(modules) do DragonUI.db.profile.modules[k] = { enabled = v }; end
		function DragonUI:IsModuleEnabled(name) local c = self.db.profile.modules[name]; return c and c.enabled or false; end
	end
	dofile(file);
	local fired = 0;
	TemucraftDragonUI_OnChange(function() fired = fired + 1; end);
	loggedIn = true;
	if ( skipLogin ) then return fired; end
	for _, f in ipairs(frames) do
		if ( f.events.PLAYER_LOGIN and f.scripts.OnEvent ) then f.scripts.OnEvent(f, "PLAYER_LOGIN"); end
	end
	return fired;
end

local fired = Load(true, { characterpanel = true, spellbook = true, talents = false, micromenu = true });
check("login tells the windows once", fired == 1);
check("loaded", TemucraftDragonUI_IsLoaded() == true);
check("character panel and spellbook taken", TemucraftDragonUI_Owns("char") and TemucraftDragonUI_Owns("book") and TemucraftDragonUI_Owns("micro"));
check("talents module off: our talents stay", not TemucraftDragonUI_Owns("talents"));
check("gossip: DragonUI's module not in its profile counts as off", not TemucraftDragonUI_Owns("gossip"));
check("note for the options page", TemucraftDragonUI_Note("char") == "DragonUI's Character Panel" and TemucraftDragonUI_Note("talents") == nil);
check("the player's saved choice is not written", DragonUI.db.profile.modules.talents.enabled == false);

Questie = { db = { profile = { trackerEnabled = true } } };
Load(true, { questtracker = true });
check("login: Questie's tracker off beside DragonUI's, once", Questie.db.profile.trackerEnabled == false and Questie.db.profile.temucraftTracker == true
	and #DEFAULT_CHAT_FRAME.lines == 1);
Questie.db.profile.trackerEnabled = true;
Load(true, { questtracker = true });
check("login: turned back on by the player, stays on", Questie.db.profile.trackerEnabled == true and #DEFAULT_CHAT_FRAME.lines == 0);
Questie = nil;

-- the login check in the client: the built-in copy turned back on, another copy off
do
	local list = { { "DragonUI", "|cff1784d1DragonUI|r", false }, { "DragonUI_Options", "Options", true }, { "DragonUI-main", "DragonUI", true } };
	local enabledNow, disabledNow, marker = {}, {}, "1";
	GetNumAddOns = function() return #list; end
	GetAddOnInfo = function(i) if ( type(i) == "string" ) then for n, a in ipairs(list) do if ( a[1] == i ) then i = n; end end end
		local a = list[i]; if ( a ) then return a[1], a[2], "", a[3]; end end
	GetAddOnMetadata = function(name, field) if ( name == "DragonUI" and field == "X-Temucraft-Builtin" ) then return marker; end end
	EnableAddOn = function(n) table.insert(enabledNow, n); end
	DisableAddOn = function(n) table.insert(disabledNow, n); end
	Load(true, {});
	check("client: built-in DragonUI known", TemucraftDragonUI_IsBuiltIn("DragonUI") and TemucraftDragonUI_IsBuiltIn(2) and not TemucraftDragonUI_IsBuiltIn("DragonUI-main"));
	check("client login: back on and other copy off, two chat lines", enabledNow[1] == "DragonUI" and #enabledNow == 1
		and disabledNow[1] == "DragonUI-main" and #disabledNow == 1 and #DEFAULT_CHAT_FRAME.lines == 2);
	enabledNow, disabledNow, marker = {}, {}, nil;
	Load(true, {});
	check("client login: GitHub copy (no marker) untouched", #enabledNow == 0 and #disabledNow == 0 and not TemucraftDragonUI_IsBuiltIn("DragonUI")
		and #DEFAULT_CHAT_FRAME.lines == 0);
	GetNumAddOns, GetAddOnInfo, GetAddOnMetadata, EnableAddOn, DisableAddOn = nil, nil, nil, nil, nil;
end

Load(false, {});
check("DragonUI off (after /reload): every window ours again", not TemucraftDragonUI_IsLoaded() and not TemucraftDragonUI_Owns("char")
	and not TemucraftDragonUI_Owns("book") and TemucraftDragonUI_Note("char") == nil);

-- asked before our PLAYER_LOGIN ran (another frame's came first): read at once
fired = Load(true, { questdialog = true }, true);
check("nothing told before anyone asks", fired == 0);
check("gossip taken", TemucraftDragonUI_Owns("gossip"));

if ( failed > 0 ) then print(failed.." failed"); os.exit(1); end
print("all passed");

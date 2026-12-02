-- Temucraft Settings: one window for every choice the server lets a player make (rates, prompts, Arachnophobia Mode,
-- reagents, scaling and personal difficulty ...), in the look of our Options window: the categories on the left, on
-- the right white sub-headers and rows (gold label, control on the right: checkbox, < value > selector, slider with
-- its value, or a button). A change is sent at once and a short chat line says what it is now.
-- The server half is mod-temucraft-player-settings (addon prefix TSET, whispered to yourself; every module's choices
-- are in its list, see its README):
--   client -> server  HELLO~<protocol>  LIST  SET~<id>~<value>  RESET~<id>
--   server -> client  BEGIN~<version>~<count>, C~<id>~<category>~<group>~<type>~<value>~<locked>~<since>~<min>~<max>~
--                     <step>~<source>~<has default>~<label>, T~<id>~<tooltip>, O~<id>~<index>~<name>, END~<version>,
--                     V~<id>~<value>~<source>~<locked>, OK~<id>, ERR~<id>~<reason>, OPEN, DENIED
-- Choices the server doesn't let you change are shown greyed with "The server decides". The text commands still work
-- (.temucraft settings menu is the text window).
-- New choices: the window remembers the highest settings version it showed (TemucraftStore, account: ui.settings.seen).
-- When the server's version is higher (a choice was added or changed), the window opens by itself after login, after
-- the other first-login prompts (TemucraftFirstLogin), with those choices marked "New". That is for the Sandbox
-- experience (TemucraftExperience.lua); with World of Warcraft (the default) one chat line says new settings are
-- there instead, once per version (ui.settings.told), and the window opens only when asked for.
-- At the top of the window: "Experience: World of Warcraft / Sandbox" (switch it here at any time).
-- Open it: Esc > Temucraft Settings, Options > Gameplay > Temucraft, /tsettings, or .temucraft settings.
--   TemucraftSettings_Open(category)   TemucraftSettings_Toggle()
TemucraftSettingsLogic = {};
local L = TemucraftSettingsLogic;

L.PREFIX = "TSET";
L.PROTOCOL = 1;
L.SEEN_KEY = "ui.settings.seen";
L.TOLD_KEY = "ui.settings.told";
L.TELL_LINE = "|cff66ccff[Temucraft]|r New Temucraft settings are available: |cffffffff/tsettings|r";
L.TYPES = { [0] = "bool", [1] = "enum", [2] = "number", [3] = "action" };
L.CATEGORIES = {
	{ key = "gameplay", text = "Gameplay" },
	{ key = "combat", text = "Combat" },
	{ key = "accessibility", text = "Accessibility" },
	{ key = "scaling", text = "Scaling and difficulty" },
	{ key = "prompts", text = "Prompts" },
	{ key = "experience", text = "Experience" },
	{ key = "rest", text = "Rest and regeneration" },
};
L.SOURCES = { character = "this character", account = "account", server = "server" };

-- choices kept by the client itself (not on the server): { id, category, group, label, tip, type, get(), set(v) }
L.LOCAL = {};

function L.NewState()
	return { choices = {}, byId = {}, version = 0, loaded = false, incoming = nil };
end

local function Split(message)
	local out, start = {}, 1;
	while ( true ) do
		local at = string.find(message, "~", start, true);
		if ( not at ) then table.insert(out, string.sub(message, start)); break; end
		table.insert(out, string.sub(message, start, at - 1));
		start = at + 1;
	end
	return out;
end
L.Split = Split;

-- one server message into the state; returns what happened: "list" (a full list is in), "value", id ("V"), "ok", id,
-- "err", id, reason, "open", "denied", or nil
function L.Parse(state, message)
	local a = Split(message or "");
	local kind = a[1];
	if ( kind == "BEGIN" ) then
		state.incoming = { choices = {}, byId = {}, version = tonumber(a[2]) or 0 };
	elseif ( kind == "C" and state.incoming and #a >= 14 ) then
		local c = { id = a[2], category = a[3], group = a[4], type = L.TYPES[tonumber(a[5]) or 0] or "bool",
			value = tonumber(a[6]) or 0, locked = a[7] == "1", since = tonumber(a[8]) or 1, min = tonumber(a[9]) or 0,
			max = tonumber(a[10]) or 1, step = tonumber(a[11]) or 1, source = a[12], hasDefault = a[13] == "1",
			label = table.concat(a, "~", 14), options = {} };
		if ( c.step <= 0 ) then c.step = 0.01; end
		table.insert(state.incoming.choices, c);
		state.incoming.byId[c.id] = c;
	elseif ( kind == "T" and state.incoming and a[2] ) then
		local c = state.incoming.byId[a[2]];
		if ( c ) then c.tip = table.concat(a, "~", 3); end
	elseif ( kind == "O" and state.incoming and a[2] ) then
		local c = state.incoming.byId[a[2]];
		local i = tonumber(a[3]);
		if ( c and i ) then c.options[i + 1] = table.concat(a, "~", 4); end
	elseif ( kind == "END" and state.incoming ) then
		state.choices, state.byId = state.incoming.choices, state.incoming.byId;
		state.version = tonumber(a[2]) or state.incoming.version;
		state.incoming = nil;
		state.loaded = true;
		return "list";
	elseif ( kind == "V" and a[2] ) then
		local c = state.byId[a[2]];
		if ( c ) then
			c.value = tonumber(a[3]) or c.value;
			c.source = a[4] or c.source;
			c.locked = a[5] == "1";
		end
		return "value", a[2];
	elseif ( kind == "OK" ) then
		return "ok", a[2];
	elseif ( kind == "ERR" ) then
		return "err", a[2], table.concat(a, "~", 3);
	elseif ( kind == "OPEN" ) then
		return "open";
	elseif ( kind == "DENIED" ) then
		state.loaded, state.denied = true, true;
		return "denied";
	end
	return nil;
end

local function CategoryRank(key)
	for i, c in ipairs(L.CATEGORIES) do if ( c.key == key ) then return i; end end
	return 100;
end
function L.CategoryText(key)
	for _, c in ipairs(L.CATEGORIES) do if ( c.key == key ) then return c.text; end end
	key = tostring(key or "");
	return string.upper(string.sub(key, 1, 1))..string.sub(key, 2);
end

-- the pages: { { key, text, groups = { { header or nil, choices = { ... } } } } } in the window's order; inside a
-- page the choices without a group first, then each group (in the order of its first choice), each sorted by `order`
-- as the server sent them (the server's list order breaks ties)
function L.Pages(state, extra)
	local all = {};
	for i, c in ipairs(state.choices) do c.seq = i; table.insert(all, c); end
	for i, c in ipairs(extra or {}) do c.seq = 1000 + i; table.insert(all, c); end
	local pages, byKey = {}, {};
	for _, c in ipairs(all) do
		local p = byKey[c.category];
		if ( not p ) then
			p = { key = c.category, text = L.CategoryText(c.category), groups = {}, byGroup = {} };
			byKey[c.category] = p;
			table.insert(pages, p);
		end
		local gkey = c.group or "";
		local g = p.byGroup[gkey];
		if ( not g ) then
			g = { header = (gkey ~= "") and gkey or nil, choices = {}, first = c.seq };
			p.byGroup[gkey] = g;
			table.insert(p.groups, g);
		end
		table.insert(g.choices, c);
	end
	table.sort(pages, function(a, b)
		local ra, rb = CategoryRank(a.key), CategoryRank(b.key);
		if ( ra ~= rb ) then return ra < rb; end
		return a.text < b.text;
	end);
	for _, p in ipairs(pages) do
		table.sort(p.groups, function(a, b)
			if ( (a.header == nil) ~= (b.header == nil) ) then return a.header == nil; end
			return a.first < b.first;
		end);
		p.byGroup = nil;
	end
	return pages;
end

-- "New": added or changed after the version this account saw last
function L.IsNew(c, seen) return (c.since or 0) > (seen or 0); end
function L.PageHasNew(page, seen)
	for _, g in ipairs(page.groups) do
		for _, c in ipairs(g.choices) do if ( not c.client and L.IsNew(c, seen) ) then return true; end end
	end
	return false;
end
-- the window should open by itself: the server has choices newer than the ones this account saw
function L.ShouldOpen(state, seen)
	return state.loaded and not state.denied and #state.choices > 0 and (state.version or 0) > (seen or 0);
end

-- what to do after login when the server's list is in: "open" (the window opens by itself), "tell" (one chat line),
-- or nil. experience: "wow", "sandbox", or nil without TemucraftExperience.lua (then it opens, as before). told: the
-- highest version the chat line was shown for.
function L.AutoAction(state, seen, told, experience)
	if ( not L.ShouldOpen(state, seen) ) then return nil; end
	if ( experience == nil or experience == "sandbox" ) then return "open"; end
	if ( (state.version or 0) > (told or 0) ) then return "tell"; end
	return nil;
end

function L.Snap(v, min, max, step)
	v = tonumber(v) or min;
	if ( step and step > 0 ) then v = min + math.floor((v - min) / step + 0.5) * step; end
	if ( v < min ) then v = min; elseif ( v > max ) then v = max; end
	return tonumber(string.format("%.4f", v));
end

function L.Number(v)
	local text = string.format("%.2f", tonumber(v) or 0);
	text = string.gsub(text, "0+$", "");
	text = string.gsub(text, "%.$", "");
	return text;
end

-- a value for typing ("1,5" works too): the number, or nil
function L.ParseNumber(text)
	text = string.gsub(tostring(text or ""), ",", ".");
	text = string.match(text, "^%s*(.-)%s*$");
	return tonumber(text);
end

function L.ValueText(c, v)
	v = v or c.value;
	if ( c.type == "bool" ) then return (v and v >= 0.5) and "on" or "off"; end
	if ( c.type == "enum" ) then return c.options[math.floor((v or 0) + 0.5) + 1] or L.Number(v); end
	if ( c.type == "action" ) then return "done"; end
	return L.Number(v);
end

-- the chat line after a change
function L.ChatLine(c)
	return "|cff66ccff[Temucraft]|r "..(c.label or c.id)..": |cffffffff"..L.ValueText(c).."|r";
end

-- what to send for a change, or nil when it isn't allowed here
function L.SetMessage(c, v)
	if ( not c or c.locked ) then return nil; end
	if ( c.type == "number" ) then v = L.Snap(v, c.min, c.max, c.step); end
	if ( c.type == "bool" ) then v = (v and v ~= 0 and v ~= false) and 1 or 0; end
	if ( v == true ) then v = 1; elseif ( v == false ) then v = 0; end
	return "SET~"..c.id.."~"..L.Number(v);
end

function L.SourceText(c)
	if ( c.locked ) then return "The server decides"; end
	return L.SOURCES[c.source or ""] or "";
end

-- the client's own choices (kept here, not on the server): the new-player tutorial
table.insert(L.LOCAL, { id = "client.tutorials", client = true, category = "gameplay", group = "Help", order = 0, since = 0,
	label = "Tutorials", type = "bool", hasDefault = true, defaultValue = 1, options = {},
	tip = "The new-player tutorial for new characters, and the game's tutorial tips.",
	get = function() return ((not TemucraftTutorial_IsEnabled) or TemucraftTutorial_IsEnabled()) and 1 or 0; end,
	set = function(v)
		if ( SetCVar ) then SetCVar("showTutorials", v >= 0.5 and "1" or "0"); end
		if ( TemucraftTutorial_SetEnabled ) then TemucraftTutorial_SetEnabled(v >= 0.5); end
	end });

if ( not CreateFrame ) then return; end   -- tests load only the logic

local state = L.NewState();
L.state = state;
local pending = {};      -- id -> true: our own change, say it in chat when the server answers
local seenAtOpen;        -- the version seen before this session's window: choices above it are "New"

local function Send(text) SendAddonMessage(L.PREFIX, text, "WHISPER", UnitName("player")); end
local function Say(text) DEFAULT_CHAT_FRAME:AddMessage(text); end
local function Seen()
	local v = TemucraftStore_Get and TemucraftStore_Get("A", L.SEEN_KEY);
	return tonumber(v) or 0;
end
local function MarkSeen()
	if ( state.loaded and state.version > Seen() and TemucraftStore_Set and TemucraftStore_IsReady and TemucraftStore_IsReady() ) then
		TemucraftStore_Set("A", L.SEEN_KEY, tostring(state.version));
	end
end

-- [[ the window ]] --
local W, H, LIST_W = 840, 610, 210;
local TOP = 72;   -- the lists start under the Experience row
local CONTROL_X, ROW_H, SLIDER_ROW_H = 330, 26, 46;
local GOLD, GREY = { 1, 0.82, 0 }, { 0.5, 0.5, 0.5 };
local Refresh;

local f = CreateFrame("Frame", "TemucraftSettingsFrame", UIParent);
f:SetWidth(W); f:SetHeight(H);
f:SetPoint("CENTER");
f:SetFrameStrata("DIALOG");
f:SetToplevel(true);
f:EnableMouse(true);
f:SetMovable(true);
f:RegisterForDrag("LeftButton");
f:SetScript("OnDragStart", f.StartMoving);
f:SetScript("OnDragStop", f.StopMovingOrSizing);
f:SetClampedToScreen(true);
f:Hide();
tinsert(UISpecialFrames, "TemucraftSettingsFrame");
TemucraftStyle_Window(f, "Temucraft Settings");
CreateFrame("Button", nil, f, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -6, -6);

local function Solid(parent, layer, r, g, b, a)
	local t = parent:CreateTexture(nil, layer);
	t:SetTexture(r, g, b, a);
	return t;
end

local left = CreateFrame("Frame", nil, f);
left:SetPoint("TOPLEFT", 18, -TOP); left:SetPoint("BOTTOMLEFT", 18, 46); left:SetWidth(LIST_W);
TemucraftStyle_Inset(left);
local right = CreateFrame("Frame", nil, f);
right:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, 0); right:SetPoint("BOTTOMRIGHT", -18, 46);
TemucraftStyle_Inset(right);
-- the Experience row at the top (TemucraftExperience.lua): World of Warcraft / Sandbox
local expBar = CreateFrame("Frame", "TemucraftSettingsExperience", f);
expBar:SetPoint("TOPLEFT", 18, -36); expBar:SetPoint("TOPRIGHT", -18, -36); expBar:SetHeight(30);
expBar:EnableMouse(true);
local expLabel = expBar:CreateFontString(nil, "ARTWORK", "GameFontNormal");
expLabel:SetPoint("LEFT", 12, 0);
expLabel:SetText("Experience:");
local expHint = expBar:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall");
expHint:SetJustifyH("LEFT");
local pageTitle = right:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge");
pageTitle:SetPoint("TOPLEFT", 16, -12);
pageTitle:SetTextColor(1, 1, 1);
local sep = TemucraftStyle_Line(right); sep:SetPoint("TOPLEFT", 10, -44); sep:SetPoint("TOPRIGHT", -10, -44);
local defaults = CreateFrame("Button", "TemucraftSettingsDefaults", right, "UIPanelButtonTemplate");
defaults:SetWidth(96); defaults:SetHeight(22);
defaults:SetPoint("TOPRIGHT", -12, -12);
defaults:SetText(DEFAULTS or "Defaults");

local scroll = CreateFrame("ScrollFrame", "TemucraftSettingsScroll", right, "UIPanelScrollFrameTemplate");
scroll:SetPoint("TOPLEFT", 6, -50); scroll:SetPoint("BOTTOMRIGHT", -28, 6);
local child = CreateFrame("Frame", nil, scroll);
local CHILD_W = W - 18 - LIST_W - 10 - 18 - 6 - 28;
child:SetWidth(CHILD_W); child:SetHeight(10);
scroll:SetScrollChild(child);
local empty = child:CreateFontString(nil, "OVERLAY", "GameFontHighlight");
empty:SetPoint("TOPLEFT", 16, -16); empty:SetWidth(CHILD_W - 32); empty:SetJustifyH("LEFT");

local close = CreateFrame("Button", "TemucraftSettingsClose", f, "UIPanelButtonTemplate");
close:SetWidth(110); close:SetHeight(22);
close:SetPoint("BOTTOMRIGHT", -20, 16);
close:SetText(CLOSE or "Close");
close:SetScript("OnClick", function() f:Hide(); end);
local status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
status:SetPoint("BOTTOMLEFT", 24, 22); status:SetPoint("RIGHT", close, "LEFT", -12, 0);
status:SetJustifyH("LEFT");
status:SetText("Changes apply at once. Typed commands still work: .temucraft settings menu");

local function Tooltip(frame, titleFunc, textFunc)
	frame:SetScript("OnEnter", function(self)
		local text = textFunc();
		if ( not text or text == "" ) then return; end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT");
		GameTooltip:SetText(titleFunc() or "", 1, 1, 1);
		GameTooltip:AddLine(text, nil, nil, nil, 1);
		GameTooltip:Show();
	end);
	frame:SetScript("OnLeave", function() GameTooltip:Hide(); end);
end

local function ArrowButton(parent, dir)
	local b = CreateFrame("Button", nil, parent);
	b:SetWidth(24); b:SetHeight(24);
	local which = (dir < 0) and "Prev" or "Next";
	b:SetNormalTexture("Interface\\Buttons\\UI-SpellbookIcon-"..which.."Page-Up");
	b:SetPushedTexture("Interface\\Buttons\\UI-SpellbookIcon-"..which.."Page-Down");
	b:SetDisabledTexture("Interface\\Buttons\\UI-SpellbookIcon-"..which.."Page-Disabled");
	b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD");
	return b;
end

-- the Experience selector: < World of Warcraft >, the same look as a list row
local EXP_HINTS = { wow = "Server default settings. New settings are told in chat.",
	sandbox = "Your own settings. This window opens when settings are added." };
local expPrev, expNext = ArrowButton(expBar, -1), ArrowButton(expBar, 1);
expPrev:SetPoint("LEFT", expLabel, "RIGHT", 10, 0);
local expBox = CreateFrame("Button", "TemucraftSettingsExperienceBox", expBar);
expBox:SetWidth(170); expBox:SetHeight(24);
expBox:SetPoint("LEFT", expPrev, "RIGHT", 0, 0);
expBox:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
	tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } });
expBox:SetBackdropColor(0.05, 0.05, 0.05, 0.9); expBox:SetBackdropBorderColor(0.6, 0.6, 0.6);
local expText = expBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
expText:SetPoint("LEFT", 8, 0); expText:SetPoint("RIGHT", -8, 0);
expBox:SetFontString(expText);
expNext:SetPoint("LEFT", expBox, "RIGHT", 0, 0);
expHint:SetPoint("LEFT", expNext, "RIGHT", 8, 0); expHint:SetPoint("RIGHT", expBar, "RIGHT", -8, 0);
local function ExperienceNow()
	return TemucraftExperience_Get and TemucraftExperience_Get() or "wow";
end
local function UpdateExperience()
	if ( not TemucraftExperience_Set ) then expBar:Hide(); return; end
	expBar:Show();
	local v = ExperienceNow();
	local names = TemucraftExperienceLogic and TemucraftExperienceLogic.NAMES or {};
	expText:SetText(names[v] or v);
	expHint:SetText(EXP_HINTS[v] or "");
end
local function SwitchExperience()
	if ( not TemucraftExperience_Set ) then return; end
	PlaySound("igMainMenuOptionCheckBoxOn");
	TemucraftExperience_Set(ExperienceNow() == "sandbox" and "wow" or "sandbox");
	UpdateExperience();
end
expPrev:SetScript("OnClick", SwitchExperience);
expNext:SetScript("OnClick", SwitchExperience);
expBox:RegisterForClicks("LeftButtonUp", "RightButtonUp");
expBox:SetScript("OnClick", SwitchExperience);
Tooltip(expBar, function() return "Experience"; end, function()
	return "World of Warcraft: plays like the game, with the server's default settings.\n"..
		"Sandbox: choose your own settings here, with all the sliders and options.";
end);

-- a change from a row: the server's choices are sent, the client's own are set here
local function Change(c, v)
	if ( c.client ) then
		c.set(v);
		Say(L.ChatLine({ label = c.label, type = c.type, options = c.options, value = c.get() }));
		Refresh();
		return;
	end
	local msg = L.SetMessage(c, v);
	if ( not msg ) then return; end
	pending[c.id] = true;
	Send(msg);
end

local function Value(c) if ( c.client ) then return c.get(); end return c.value; end

-- [[ rows: one frame per choice id, made when first shown ]] --
local rows, headers, sliderCount = {}, {}, 0;

local function NewRow(c)
	local r = CreateFrame("Frame", nil, child);
	r:SetWidth(CHILD_W - 10); r:SetHeight(c.type == "number" and SLIDER_ROW_H or ROW_H);
	r:EnableMouse(true);
	local label = r:CreateFontString(nil, "ARTWORK", "GameFontNormal");
	if ( c.type == "number" ) then label:SetPoint("TOPLEFT", 22, -6); else label:SetPoint("LEFT", 22, 0); end
	label:SetWidth(CONTROL_X - 30); label:SetJustifyH("LEFT");
	r.label = label;
	local note = r:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall");
	note:SetJustifyH("LEFT");
	r.note = note;
	r.choiceId = c.id;
	Tooltip(r, function() return r.c and r.c.label; end, function() return r.c and r.c.tip; end);
	r:Hide();
	return r;
end

local function BoolRow(r)
	local cb = CreateFrame("CheckButton", nil, r, "UICheckButtonTemplate");
	cb:SetWidth(26); cb:SetHeight(26);
	cb:SetPoint("LEFT", CONTROL_X, 0);
	cb:SetScript("OnClick", function(self)
		PlaySound(self:GetChecked() and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff");
		Change(r.c, self:GetChecked() and 1 or 0);
	end);
	r.note:SetPoint("LEFT", cb, "RIGHT", 6, 0);
	r.widgets = { cb };
	r.Update = function() cb:SetChecked(Value(r.c) >= 0.5); end;
end

local function EnumRow(r)
	local prev, nextB = ArrowButton(r, -1), ArrowButton(r, 1);
	prev:SetPoint("LEFT", CONTROL_X - 4, 0);
	local box = CreateFrame("Button", nil, r);
	box:SetWidth(170); box:SetHeight(24);
	box:SetPoint("LEFT", prev, "RIGHT", 0, 0);
	box:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } });
	box:SetBackdropColor(0.05, 0.05, 0.05, 0.9); box:SetBackdropBorderColor(0.6, 0.6, 0.6);
	local text = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall");
	text:SetPoint("LEFT", 8, 0); text:SetPoint("RIGHT", -8, 0);
	box:SetFontString(text);
	nextB:SetPoint("LEFT", box, "RIGHT", 0, 0);
	r.note:SetPoint("LEFT", nextB, "RIGHT", 6, 0);
	local function Move(dir)
		local c = r.c;
		local n = #c.options;
		if ( n == 0 ) then return; end
		local index = math.floor(Value(c) + 0.5) + 1 + dir;
		if ( index < 1 ) then index = n; elseif ( index > n ) then index = 1; end
		PlaySound("igMainMenuOptionCheckBoxOn");
		Change(c, index - 1);
	end
	prev:SetScript("OnClick", function() Move(-1); end);
	nextB:SetScript("OnClick", function() Move(1); end);
	box:RegisterForClicks("LeftButtonUp", "RightButtonUp");
	box:SetScript("OnClick", function(self, button) Move(button == "RightButton" and -1 or 1); end);
	box.Enable = function(self) getmetatable(self).__index.Enable(self); text:SetTextColor(1, 1, 1); end;
	box.Disable = function(self) getmetatable(self).__index.Disable(self); text:SetTextColor(0.5, 0.5, 0.5); end;
	r.widgets = { prev, box, nextB };
	r.Update = function() text:SetText(L.ValueText(r.c, Value(r.c))); end;
end

local function NumberRow(r)
	sliderCount = sliderCount + 1;
	local prev, nextB = ArrowButton(r, -1), ArrowButton(r, 1);
	prev:SetPoint("TOPLEFT", CONTROL_X - 4, -16);
	local s = CreateFrame("Slider", "TemucraftSettingsSlider"..sliderCount, r);
	s:SetOrientation("HORIZONTAL");
	s:SetWidth(170); s:SetHeight(17);
	s:SetPoint("LEFT", prev, "RIGHT", 2, 0);
	s:SetBackdrop({ bgFile = "Interface\\Buttons\\UI-SliderBar-Background", edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
		tile = true, tileSize = 8, edgeSize = 8, insets = { left = 3, right = 3, top = 6, bottom = 6 } });
	s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal");
	nextB:SetPoint("LEFT", s, "RIGHT", 2, 0);
	local lowText = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall");
	lowText:SetPoint("TOPLEFT", s, "BOTTOMLEFT", 2, 1);
	local highText = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall");
	highText:SetPoint("TOPRIGHT", s, "BOTTOMRIGHT", -2, 1);
	local value = CreateFrame("EditBox", "TemucraftSettingsSlider"..sliderCount.."Value", r);
	value:SetWidth(58); value:SetHeight(16);
	value:SetPoint("BOTTOMRIGHT", nextB, "TOPRIGHT", 0, 1);
	value:SetFontObject(GameFontHighlightSmall);
	value:SetAutoFocus(false);
	value:SetJustifyH("RIGHT");
	value:SetTextInsets(4, 4, 0, 0);
	local vbg = value:CreateTexture(nil, "BACKGROUND");
	vbg:SetTexture(0, 0, 0, 0.5);
	vbg:SetAllPoints(value);
	r.label:SetWidth(CONTROL_X - 30);
	r.note:SetPoint("LEFT", nextB, "RIGHT", 6, 0);
	local updating = false;
	local function Show(v)
		if ( not value:HasFocus() ) then value:SetText(L.Number(v)); end
	end
	local function Commit(v)
		local c = r.c;
		v = L.Snap(v, c.min, c.max, c.step);
		Show(v);
		if ( math.abs(v - Value(c)) > 0.0001 ) then Change(c, v); end
	end
	s:SetScript("OnValueChanged", function(self, v)
		if ( updating ) then return; end
		Show(L.Snap(v, r.c.min, r.c.max, r.c.step));
	end);
	s:SetScript("OnMouseUp", function(self) Commit(self:GetValue()); end);
	local function Nudge(dir)
		local c = r.c;
		local v = L.Snap(Value(c) + dir * c.step, c.min, c.max, c.step);
		updating = true; s:SetValue(v); updating = false;
		PlaySound("igMainMenuOptionCheckBoxOn");
		Commit(v);
	end
	prev:SetScript("OnClick", function() Nudge(-1); end);
	nextB:SetScript("OnClick", function() Nudge(1); end);
	value:SetScript("OnEnterPressed", function(self)
		local v = L.ParseNumber(self:GetText());
		self:ClearFocus();
		if ( v ) then
			updating = true; s:SetValue(v); updating = false;
			Commit(v);
		else
			Show(Value(r.c));
		end
	end);
	value:SetScript("OnEscapePressed", function(self) self:ClearFocus(); Show(Value(r.c)); end);
	value:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0); Show(Value(r.c)); end);
	value:SetScript("OnEditFocusGained", function(self) self:HighlightText(); end);
	s.Enable = function(self) getmetatable(self).__index.Enable(self); value:SetTextColor(1, 1, 1); value:EnableMouse(true); end;
	s.Disable = function(self) getmetatable(self).__index.Disable(self); value:SetTextColor(0.5, 0.5, 0.5); value:ClearFocus(); value:EnableMouse(false); end;
	r.widgets = { prev, s, nextB };
	r.Update = function()
		local c = r.c;
		updating = true;
		s:SetMinMaxValues(c.min, c.max);
		s:SetValueStep(c.step);
		s:SetValue(Value(c));
		updating = false;
		Show(Value(c));
		lowText:SetText(L.Number(c.min)); highText:SetText(L.Number(c.max));
	end;
end

local function ActionRow(r)
	local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate");
	b:SetWidth(120); b:SetHeight(22);
	b:SetPoint("LEFT", CONTROL_X, 0);
	b:SetText("Go");
	b:SetScript("OnClick", function() PlaySound("igMainMenuOptionCheckBoxOn"); Change(r.c, 1); end);
	r.note:SetPoint("LEFT", b, "RIGHT", 6, 0);
	r.widgets = { b };
	r.Update = function() end;
end

local function RowFor(c)
	local key = c.id..":"..c.type;
	local r = rows[key];
	if ( not r ) then
		r = NewRow(c);
		if ( c.type == "bool" ) then BoolRow(r);
		elseif ( c.type == "enum" ) then EnumRow(r);
		elseif ( c.type == "number" ) then NumberRow(r);
		else ActionRow(r); end
		rows[key] = r;
	end
	r.c = c;
	return r;
end

local function UpdateRow(r)
	local c = r.c;
	local text = c.label or c.id;
	if ( not c.client and L.IsNew(c, seenAtOpen) ) then text = text.."  |cff40ff40New|r"; end
	r.label:SetText(text);
	local on = not c.locked;
	local color = on and GOLD or GREY;
	r.label:SetTextColor(color[1], color[2], color[3]);
	for _, w in ipairs(r.widgets or {}) do if ( on ) then w:Enable(); else w:Disable(); end end
	r.note:SetText(c.client and "" or L.SourceText(c));
	r.Update();
end

local function Header(text)
	local h = headers[text];
	if ( not h ) then
		h = CreateFrame("Frame", nil, child);
		h:SetWidth(CHILD_W - 10); h:SetHeight(34);
		local fs = h:CreateFontString(nil, "ARTWORK", "GameFontHighlightLarge");
		fs:SetPoint("BOTTOMLEFT", 12, 6);
		fs:SetText(text);
		local line = TemucraftStyle_Line(h);
		line:SetPoint("BOTTOMLEFT", 8, 2); line:SetPoint("BOTTOMRIGHT", -8, 2);
		headers[text] = h;
	end
	return h;
end

-- [[ the left list: the categories (soft gold bar behind the selected one, white text) ]] --
local LIST_ROW, LIST_PITCH = 20, 22;
local listButtons = {};
local current;   -- category key
local function ListButton(i)
	local b = listButtons[i];
	if ( b ) then return b; end
	b = CreateFrame("Button", nil, left);
	b:SetWidth(LIST_W - 16); b:SetHeight(LIST_ROW);
	b.selected = Solid(b, "BACKGROUND", 1, 0.82, 0, 0.16);
	b.selected:SetAllPoints(b);
	local text = b:CreateFontString(nil, "ARTWORK", "GameFontNormal");
	text:SetPoint("LEFT", 12, 0); text:SetPoint("RIGHT", -4, 0); text:SetJustifyH("LEFT");
	b.text = text;
	b.hl = Solid(b, "HIGHLIGHT", 1, 1, 1, 0.08);
	b.hl:SetAllPoints(b);
	b:SetScript("OnClick", function(self)
		PlaySound("igMainMenuOptionCheckBoxOn");
		current = self.key;
		scroll:SetVerticalScroll(0);
		Refresh();
	end);
	listButtons[i] = b;
	return b;
end

local function LocalChoices()
	local out = {};
	for _, c in ipairs(L.LOCAL) do c.value = c.get(); table.insert(out, c); end
	return out;
end

Refresh = function()
	if ( not f:IsShown() ) then return; end
	UpdateExperience();
	for _, r in pairs(rows) do r:Hide(); end
	for _, h in pairs(headers) do h:Hide(); end
	local pages = L.Pages(state, LocalChoices());
	local page;
	for _, p in ipairs(pages) do if ( p.key == current ) then page = p; end end
	if ( not page ) then page = pages[1]; current = page and page.key; end
	-- the list
	local y = 8;
	for i, p in ipairs(pages) do
		local b = ListButton(i);
		b.key = p.key;
		b.text:SetText(p.text..(L.PageHasNew(p, seenAtOpen) and "  |cff40ff40New|r" or ""));
		if ( p == page ) then b.selected:Show(); b.text:SetTextColor(1, 1, 1);
		else b.selected:Hide(); b.text:SetTextColor(1, 0.82, 0); end
		b:ClearAllPoints();
		b:SetPoint("TOPLEFT", left, "TOPLEFT", 8, -y);
		b:Show();
		y = y + LIST_PITCH;
	end
	for i = #pages + 1, #listButtons do listButtons[i]:Hide(); end
	-- the page
	if ( not state.loaded ) then
		empty:SetText("Asking the server for your settings...");
	elseif ( state.denied ) then
		empty:SetText("Your account may not change Temucraft settings on this server.");
	elseif ( #state.choices == 0 ) then
		empty:SetText("This server has no Temucraft settings for you.");
	else
		empty:SetText("");
	end
	if ( not page ) then
		pageTitle:SetText("Temucraft Settings");
		defaults:Disable();
		child:SetHeight(40);
		return;
	end
	pageTitle:SetText(page.text);
	local anyDefault = false;
	y = (empty:GetText() or "") ~= "" and 40 or 4;
	for _, g in ipairs(page.groups) do
		if ( g.header ) then
			local h = Header(g.header);
			h:ClearAllPoints(); h:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y); h:Show();
			y = y + 36;
		end
		for _, c in ipairs(g.choices) do
			local r = RowFor(c);
			UpdateRow(r);
			r:ClearAllPoints(); r:SetPoint("TOPLEFT", child, "TOPLEFT", 0, -y); r:Show();
			y = y + r:GetHeight() + 2;
			if ( c.hasDefault and not c.locked ) then anyDefault = true; end
		end
		y = y + 6;
	end
	child:SetHeight(math.max(y, 10));
	if ( anyDefault ) then defaults:Enable(); else defaults:Disable(); end
end

defaults:SetScript("OnClick", function()
	PlaySound("igMainMenuOptionCheckBoxOn");
	for _, p in ipairs(L.Pages(state, LocalChoices())) do
		if ( p.key == current ) then
			for _, g in ipairs(p.groups) do
				for _, c in ipairs(g.choices) do
					if ( c.hasDefault and not c.locked ) then
						if ( c.client ) then c.set(c.defaultValue);
						else pending[c.id] = true; Send("RESET~"..c.id); end
					end
				end
			end
		end
	end
	Refresh();
end);

f:SetScript("OnShow", function()
	if ( seenAtOpen == nil ) then seenAtOpen = Seen(); end
	if ( not state.loaded or state.denied ) then Send("LIST"); end
	MarkSeen();
	Refresh();
end);
f:SetScript("OnHide", function() MarkSeen(); end);

-- [[ the server's messages ]] --
local autoOpenAsked = false;
local function AutoAct(experience)
	local action = L.AutoAction(state, Seen(), tonumber(TemucraftStore_Get and TemucraftStore_Get("A", L.TOLD_KEY)), experience);
	if ( action == "tell" ) then
		Say(L.TELL_LINE);
		if ( TemucraftStore_Set ) then TemucraftStore_Set("A", L.TOLD_KEY, tostring(state.version)); end
	elseif ( action == "open" ) then
		local queue = TemucraftFirstLogin;
		if ( queue ) then
			queue:Add("TemucraftSettings", function() f:Show(); end, function() return f:IsShown(); end);
		else
			f:Show();
		end
	end
end
local function AutoOpen()
	if ( autoOpenAsked or not L.ShouldOpen(state, Seen()) ) then return; end
	autoOpenAsked = true;
	-- World of Warcraft or Sandbox: wait for the answer when the account is still being asked
	if ( TemucraftExperience_OnDecided ) then TemucraftExperience_OnDecided(AutoAct); else AutoAct(nil); end
end

local events = CreateFrame("Frame", "TemucraftSettingsEvents");
events:RegisterEvent("PLAYER_ENTERING_WORLD");
events:RegisterEvent("CHAT_MSG_ADDON");
local helloSent, autoTimer = false, nil;
events:SetScript("OnEvent", function(self, event, prefix, message, channel, sender)
	if ( event == "PLAYER_ENTERING_WORLD" ) then
		if ( not helloSent ) then
			helloSent = true;
			Send("HELLO~"..L.PROTOCOL);
		end
		return;
	end
	if ( prefix ~= L.PREFIX or channel ~= "WHISPER" or sender ~= UnitName("player") ) then return; end
	local what, id, reason = L.Parse(state, message);
	if ( what == "list" ) then
		if ( not autoOpenAsked ) then autoTimer = 3; self:Show(); end   -- after the other first-login prompts are queued
		Refresh();
	elseif ( what == "value" ) then
		Refresh();
	elseif ( what == "ok" ) then
		-- after V (or the whole list): the chat line says what it is now
		local c = state.byId[id or ""];
		if ( c and pending[id] ) then Say(L.ChatLine(c)); end
		pending[id or ""] = nil;
	elseif ( what == "err" ) then
		pending[id or ""] = nil;
		Say("|cff66ccff[Temucraft]|r |cffff4040"..(reason ~= "" and reason or "That can't be changed now.").."|r");
		Refresh();
	elseif ( what == "open" ) then
		f:Show();
	elseif ( what == "denied" ) then
		Refresh();
	end
end);
-- a few seconds after the list: open by itself when there is something new (the store must be in to know)
events:SetScript("OnUpdate", function(self, elapsed)
	if ( not autoTimer ) then self:Hide(); return; end
	autoTimer = autoTimer - elapsed;
	if ( autoTimer > 0 ) then return; end
	autoTimer = nil;
	self:Hide();
	if ( TemucraftStore_OnReady ) then TemucraftStore_OnReady(AutoOpen); end
end);

function TemucraftSettings_Open(category)
	if ( category ) then current = category; end
	if ( f:IsShown() ) then Refresh(); else f:Show(); end
	f:Raise();
end
function TemucraftSettings_Toggle()
	if ( f:IsShown() ) then f:Hide(); else TemucraftSettings_Open(); end
end

-- Options > Gameplay > Temucraft: a button that opens this window
if ( TemucraftOptionsLogic and TemucraftOptionsLogic.PAGES ) then
	local pages = TemucraftOptionsLogic.PAGES;
	local at = #pages + 1;
	for i, p in ipairs(pages) do if ( p.section == "Gameplay" ) then at = i + 1; end end
	table.insert(pages, at, { key = "temucraft", section = "Gameplay", title = "Temucraft", groups = { { rows = {
		{ kind = "button", label = "Temucraft Settings", text = "Open", width = 120,
			tooltip = "Every choice the server lets you make: rates, prompts, Arachnophobia Mode, reagents, scaling and difficulty.",
			click = function()
				if ( TemucraftOptionsFrame ) then TemucraftOptionsFrame:Hide(); end
				TemucraftSettings_Open();
			end },
	} } } });
end

SLASH_TEMUCRAFTSETTINGS1 = "/tsettings";
SLASH_TEMUCRAFTSETTINGS2 = "/temucraftsettings";
SlashCmdList["TEMUCRAFTSETTINGS"] = function() TemucraftSettings_Toggle(); end;

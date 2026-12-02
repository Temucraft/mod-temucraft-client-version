-- Temucraft experience: the first time an account enters the world it is asked how it wants to play.
--   World of Warcraft (the default)  plays like the game: the server's default settings. No settings window opens by
--                                    itself; when the server adds settings, one chat line says so (/tsettings).
--   Sandbox                          choose your own settings: the Temucraft Settings window opens right after, and
--                                    again by itself whenever the server adds settings.
-- Either way the DynamicScaling addon's "Choose your leveling experience!" prompt is skipped here: open world scaling
-- is a row in the Temucraft Settings window (Scaling and difficulty), so it is chosen in one place. (Without this
-- interface, for example on an older patch, the addon asks as before.)
-- Saved per account (TemucraftStore "A", ui.experience = "wow" / "sandbox"). Closing the prompt without picking is
-- World of Warcraft. Change it later at the top of the Temucraft Settings window (Esc > Temucraft Settings).
-- Accounts from before this prompt are not asked: one that opened the Temucraft Settings window before
-- (ui.settings.seen) is Sandbox, one with any other saved Temucraft value is World of Warcraft, saved silently.
-- The prompt waits its turn in the first-login queue (TemucraftFirstLogin.lua), after the starting zone.
--   TemucraftExperience_Get()            "wow", "sandbox", or nil while not decided yet
--   TemucraftExperience_Set(value)       saves it (and says it in chat)
--   TemucraftExperience_OnDecided(func)  func(value) once it is decided (at once if it is)
TemucraftExperienceLogic = {};
local L = TemucraftExperienceLogic;

L.KEY = "ui.experience";
L.SEEN_KEY = "ui.settings.seen";
L.WOW, L.SANDBOX = "wow", "sandbox";
L.NAMES = { wow = "World of Warcraft", sandbox = "Sandbox" };
L.ORDER = { "wow", "sandbox" };
L.QUEUE = "Experience";
L.WAIT = 30;   -- seconds the later first-login prompts wait for this one (the store answers in 10 at most)
-- keys that say nothing about an account having played before
L.NOT_PLAYED = { ["ui.experience"] = true };

function L.Normal(v) return (v == L.SANDBOX) and L.SANDBOX or L.WOW; end
function L.Name(v) return L.NAMES[L.Normal(v)]; end

-- what to do at login: "use", value (saved before) / "save", value (an account from before this prompt: save it
-- without asking) / "ask"
--   get(key)   the account's saved text for key, or nil
--   played     the server had other saved values for this account
function L.Decide(get, played)
	local v = get(L.KEY);
	if ( v == L.WOW or v == L.SANDBOX ) then return "use", v; end
	local seen = get(L.SEEN_KEY);
	if ( seen and seen ~= "" ) then return "save", L.SANDBOX; end
	if ( played ) then return "save", L.WOW; end
	return "ask";
end

-- the chat line after a change
function L.ChatLine(v)
	return "|cff66ccff[Temucraft]|r Experience: |cffffffff"..L.Name(v).."|r";
end

-- the cards: key, title, icon, text
L.CARDS = {
	{ key = "wow", title = "World of Warcraft", icon = "Interface\\Icons\\INV_Misc_Map_01", tag = "Recommended",
		text = "Play it like the game you know.\n\nThe server picks the settings for you. Just jump in." },
	{ key = "sandbox", title = "Sandbox", icon = "Interface\\Icons\\INV_Misc_Gear_01",
		text = "Choose your own settings.\n\nRates, scaling, difficulty and more, with all the sliders and options." },
};
L.FOOTER = "You can change this later in Esc > Temucraft Settings";

if ( not CreateFrame ) then return; end   -- tests load only the logic

local decided;       -- "wow" / "sandbox" once known
local waiting = {};
local frame, cards, selected, picked;

local function Get(key) return TemucraftStore_Get and TemucraftStore_Get("A", key); end

local function Decided(v)
	decided = L.Normal(v);
	local list = waiting;
	waiting = {};
	for _, func in ipairs(list) do pcall(func, decided); end
end

function TemucraftExperience_Get() return decided; end
function TemucraftExperience_OnDecided(func)
	if ( decided ) then func(decided); else table.insert(waiting, func); end
end
function TemucraftExperience_Set(v)
	v = L.Normal(v);
	if ( TemucraftStore_Set ) then TemucraftStore_Set("A", L.KEY, v); end
	DEFAULT_CHAT_FRAME:AddMessage(L.ChatLine(v));
	if ( decided ) then decided = v; else Decided(v); end
end

-- the scaling prompt is part of the Temucraft Settings window here
local queue = TemucraftFirstLogin;
if ( queue and queue.Skip ) then queue:Skip("DynamicScaling"); end

-- [[ the prompt ]] --
local CARD_W, CARD_H, GAP = 260, 230, 24;

local function Select(key)
	selected = key;
	for _, card in ipairs(cards) do
		local on = card.key == key;
		card:SetBackdropBorderColor(on and 1 or 0.6, on and 0.82 or 0.5, on and 0 or 0.3, 1);
		if ( on ) then card.check:Show(); card.glow:Show(); else card.check:Hide(); card.glow:Hide(); end
	end
end

local function OpenSettings()
	if ( not TemucraftSettings_Open ) then return; end
	if ( queue ) then
		queue:Add("TemucraftSettings", function() TemucraftSettings_Open(); end,
			function() return TemucraftSettingsFrame and TemucraftSettingsFrame:IsShown(); end);
	else
		TemucraftSettings_Open();
	end
end

local function Pick(key)
	if ( picked ) then return; end
	picked = true;
	key = L.Normal(key);
	TemucraftExperience_Set(key);
	if ( frame:IsShown() ) then frame:Hide(); end
	if ( key == L.SANDBOX ) then OpenSettings(); end
end

local function MakeCard(i, info)
	local card = CreateFrame("Button", "TemucraftExperienceCard"..i, frame);
	card.key = info.key;
	card:SetWidth(CARD_W); card:SetHeight(CARD_H);
	card:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } });
	card:SetBackdropColor(0, 0, 0, 0.85);
	card.glow = TemucraftStyle_Glow and TemucraftStyle_Glow(card) or card:CreateTexture(nil, "ARTWORK");
	card.glow:SetAlpha(0.35);
	local icon = card:CreateTexture(nil, "ARTWORK");
	icon:SetTexture(info.icon);
	icon:SetWidth(52); icon:SetHeight(52);
	icon:SetPoint("TOP", 0, -18);
	local title = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge");
	title:SetPoint("TOP", icon, "BOTTOM", 0, -10);
	title:SetText(info.title);
	if ( info.tag ) then
		local tag = card:CreateFontString(nil, "OVERLAY", "GameFontGreenSmall");
		tag:SetPoint("TOP", title, "BOTTOM", 0, -3);
		tag:SetText(info.tag);
	end
	local text = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight");
	text:SetPoint("TOP", title, "BOTTOM", 0, -22);
	text:SetWidth(CARD_W - 36);
	text:SetJustifyH("CENTER");
	text:SetText(info.text);
	card.check = card:CreateTexture(nil, "OVERLAY");
	card.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check");
	card.check:SetWidth(28); card.check:SetHeight(28);
	card.check:SetPoint("TOPRIGHT", -6, -6);
	local hl = card:CreateTexture(nil, "HIGHLIGHT");
	hl:SetTexture(1, 1, 1, 0.06);
	hl:SetPoint("TOPLEFT", 4, -4); hl:SetPoint("BOTTOMRIGHT", -4, 4);
	card:SetScript("OnClick", function(self)
		PlaySound("igMainMenuOptionCheckBoxOn");
		Select(self.key);
	end);
	card:SetScript("OnDoubleClick", function(self) Select(self.key); Pick(self.key); end);
	return card;
end

local function Create()
	frame = CreateFrame("Frame", "TemucraftExperienceFrame", UIParent);
	frame:SetWidth(CARD_W * 2 + GAP + 60); frame:SetHeight(CARD_H + 170);
	frame:SetPoint("CENTER", 0, 40);
	frame:SetFrameStrata("DIALOG");
	frame:SetToplevel(true);
	frame:EnableMouse(true);
	frame:SetMovable(true);
	frame:RegisterForDrag("LeftButton");
	frame:SetScript("OnDragStart", frame.StartMoving);
	frame:SetScript("OnDragStop", frame.StopMovingOrSizing);
	frame:SetClampedToScreen(true);
	if ( TemucraftStyle_Window ) then TemucraftStyle_Window(frame, "Welcome to Temucraft"); end
	local heading = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge");
	heading:SetPoint("TOP", 0, -34);
	heading:SetText("Choose your experience");
	local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton");
	close:SetPoint("TOPRIGHT", -6, -6);
	cards = {};
	for i, info in ipairs(L.CARDS) do
		local card = MakeCard(i, info);
		card:SetPoint("TOPLEFT", 30 + (i - 1) * (CARD_W + GAP), -72);
		cards[i] = card;
	end
	local footer = frame:CreateFontString(nil, "OVERLAY", "GameFontDisable");
	footer:SetPoint("TOP", cards[1], "BOTTOM", CARD_W / 2 + GAP / 2, -14);
	footer:SetText(L.FOOTER);
	local ok = CreateFrame("Button", "TemucraftExperienceContinue", frame, "UIPanelButtonTemplate");
	ok:SetWidth(140); ok:SetHeight(24);
	ok:SetPoint("BOTTOM", 0, 20);
	ok:SetText(CONTINUE or "Continue");
	ok:SetScript("OnClick", function() PlaySound("igMainMenuOptionCheckBoxOn"); Pick(selected); end);
	tinsert(UISpecialFrames, "TemucraftExperienceFrame");   -- Esc closes it (= World of Warcraft)
	frame:Hide();
	-- closed without picking: World of Warcraft (set after the Hide above, which is no answer)
	frame:SetScript("OnHide", function()
		if ( not picked ) then Pick(L.WOW); end
		if ( queue ) then queue:Done(L.QUEUE); end
	end);
end

local function ShowPrompt()
	if ( decided ) then return; end
	if ( not frame ) then Create(); end
	picked = false;
	Select(L.WOW);
	frame:Show();
	PlaySound("igQuestListOpen");
end

local function AtLogin()
	local what, v = L.Decide(Get, TemucraftStore_HasSaved and TemucraftStore_HasSaved("A", L.NOT_PLAYED));
	if ( what == "ask" ) then
		if ( queue ) then
			queue:Add(L.QUEUE, ShowPrompt, function() return frame and frame:IsShown(); end);
		else
			ShowPrompt();
		end
		return;
	end
	if ( what == "save" and TemucraftStore_Set ) then TemucraftStore_Set("A", L.KEY, v); end
	if ( queue ) then queue:Done(L.QUEUE); end
	Decided(v);
end

if ( queue ) then queue:Expect(L.QUEUE, L.WAIT); end
local entered = false;
local events = CreateFrame("Frame", "TemucraftExperienceEvents");
events:RegisterEvent("PLAYER_ENTERING_WORLD");
events:SetScript("OnEvent", function()
	if ( entered ) then return; end
	entered = true;
	if ( TemucraftStore_OnReady ) then TemucraftStore_OnReady(AtLogin); else AtLogin(); end
end);

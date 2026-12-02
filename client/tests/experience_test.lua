-- Tests for "Choose your experience" (no client): lua5.1 client/tests/experience_test.lua (from the module folder)
-- Part 1: the logic (who is asked, what the settings window does after login) and the queue's Skip. Part 2: on the
-- WoW API mock: a new account is asked once, World of Warcraft is pre-selected, closing is World of Warcraft, Sandbox
-- opens the settings window, World of Warcraft only says new settings in chat, accounts from before are not asked,
-- the Dynamic Scaling prompt is skipped, and the Experience row at the top of the settings window switches it.
local dir = string.match(arg and arg[0] or "", "^(.*)[/\\]tests[/\\]") or "client";
local failed = 0;
local function check(name, ok) if ( not ok ) then failed = failed + 1; print("FAIL "..name); else print("ok   "..name); end end

-- [[ part 1: logic ]] --
dofile(dir.."/Interface/FrameXML/Temucraft/TemucraftExperience.lua");
local E = TemucraftExperienceLogic;
local function getter(t) return function(k) return t[k]; end end
local what, v = E.Decide(getter({}), false);
check("a new account is asked", what == "ask" and v == nil);
what, v = E.Decide(getter({ ["ui.experience"] = "sandbox" }), true);
check("saved: used", what == "use" and v == "sandbox");
what, v = E.Decide(getter({ ["ui.experience"] = "wow", ["ui.settings.seen"] = "3" }), true);
check("saved wins over the old values", what == "use" and v == "wow");
what, v = E.Decide(getter({ ["ui.settings.seen"] = "2" }), true);
check("opened the settings window before: Sandbox, silently", what == "save" and v == "sandbox");
what, v = E.Decide(getter({}), true);
check("played before, never opened settings: World of Warcraft, silently", what == "save" and v == "wow");
check("anything else is World of Warcraft", E.Normal(nil) == "wow" and E.Normal("x") == "wow" and E.Normal("sandbox") == "sandbox");
check("names", E.Name("wow") == "World of Warcraft" and E.Name("sandbox") == "Sandbox");
check("World of Warcraft is the first card", E.CARDS[1].key == "wow" and E.CARDS[2].key == "sandbox");
check("footer", E.FOOTER == "You can change this later in Esc > Temucraft Settings");

dofile(dir.."/Interface/FrameXML/Temucraft/TemucraftSettings.lua");
local S = TemucraftSettingsLogic;
local st = S.NewState();
for _, m in ipairs({ "BEGIN~3~1", "C~xp_kill~experience~~2~1~0~3~0~3~0.05~account~1~Kill experience", "END~3" }) do S.Parse(st, m); end
check("Sandbox: opens", S.AutoAction(st, 1, 0, "sandbox") == "open");
check("no experience module: opens as before", S.AutoAction(st, 1, 0, nil) == "open");
check("World of Warcraft: a chat line", S.AutoAction(st, 1, 0, "wow") == "tell");
check("World of Warcraft: told once per version", S.AutoAction(st, 1, 3, "wow") == nil);
check("nothing new: nothing", S.AutoAction(st, 3, 0, "sandbox") == nil and S.AutoAction(st, 3, 0, "wow") == nil);

-- the queue: Experience after the starting zone, Dynamic Scaling skipped, Settings last
TemucraftFirstLogin = nil;
dofile(dir.."/Interface/FrameXML/Temucraft/TemucraftFirstLogin.lua");
local Q = TemucraftFirstLogin;
local log = {};
local function Prompt(name)
	local p = { shown = false };
	p.open = function() p.shown = true; table.insert(log, name); end;
	p.isOpen = function() return p.shown; end;
	return p;
end
local sz, ex, ds, tu, se = Prompt("StartingZone"), Prompt("Experience"), Prompt("DynamicScaling"), Prompt("Tutorial"), Prompt("TemucraftSettings");
Q:Skip("DynamicScaling");
Q:Expect("DynamicScaling");
Q:Add("TemucraftSettings", se.open, se.isOpen);
Q:Add("Tutorial", tu.open, tu.isOpen);
Q:Add("DynamicScaling", ds.open, ds.isOpen);
Q:Add("Experience", ex.open, ex.isOpen);
Q:Add("StartingZone", sz.open, sz.isOpen);
for _ = 1, 3 do
	Q:Update(0.1);
	for _, p in ipairs({ sz, ex, ds, tu, se }) do p.shown = false; end
	Q:Update(0.1);
end
check("order: starting zone, experience, tutorial, settings; scaling skipped",
	table.concat(log, ",") == "StartingZone,Experience,Tutorial,TemucraftSettings");
check("IsSkipped", Q:IsSkipped("DynamicScaling") and not Q:IsSkipped("Tutorial"));

-- [[ part 2: on the mock ]] --
local M = dofile(dir.."/tests/wowmock.lua");
M.dir = dir;
local LIST = { "BEGIN~3~2",
	"C~dscale_mode~scaling~~1~1~0~1~0~2~1~character~1~Open world scaling",
	"O~dscale_mode~0~No Scaling", "O~dscale_mode~1~Simple", "O~dscale_mode~2~Advanced",
	"C~xp_kill~experience~~2~1~0~3~0~3~0.05~account~1~Kill experience",
	"END~3" };

-- a fresh UI logging in; saved: the account's store values the server sends
local function Login(saved)
	local env = M.new();
	for _, file in ipairs(M.tocFiles(dir.."/build_mpq.py", "FRAME_FILES")) do M.load(env, dir.."/Interface/FrameXML/"..file); end
	local me = env.UnitName("player");
	env.__loggedIn = true;
	M.fire(env, "PLAYER_LOGIN");
	M.fire(env, "PLAYER_ENTERING_WORLD");
	for key, text in pairs(saved or {}) do
		M.fire(env, "CHAT_MSG_ADDON", "TUS", "B~A~"..key, "WHISPER", me);
		M.fire(env, "CHAT_MSG_ADDON", "TUS", "D~A~"..key.."~"..text, "WHISPER", me);
		M.fire(env, "CHAT_MSG_ADDON", "TUS", "E~A~"..key, "WHISPER", me);
	end
	M.fire(env, "CHAT_MSG_ADDON", "TUS", "READY", "WHISPER", me);
	for _, m in ipairs(LIST) do M.fire(env, "CHAT_MSG_ADDON", "TSET", m, "WHISPER", me); end
	return env;
end
-- run the first-login queue; the tutorial (when it asks) is closed so the next prompts can come
local function Run(env, n)
	for _ = 1, n or 400 do
		M.tick(env, 1);
		local prompt = rawget(env, "TemucraftTutorialAskFrame") or rawget(env, "TemucraftTutorialFrame");
		if ( prompt and prompt.IsShown and prompt:IsShown() ) then prompt:Hide(); end
	end
end
local function chatHas(env, text)
	for _, m in ipairs(env.DEFAULT_CHAT_FRAME.messages or {}) do if ( string.find(m, text, 1, true) ) then return true; end end
	return false;
end
local function noErrors(name, env)
	check(name.." (no Lua errors)", #env.__errors == 0);
	if ( #env.__errors > 0 ) then for _, e in ipairs(M.errors(env, 0)) do print(e); end end
end

-- a new account: asked, World of Warcraft pre-selected; Continue keeps it
local env = Login({});
check("the file is in FrameXML.toc before the settings window", (function()
	local at = {};
	for i, file in ipairs(M.tocFiles(dir.."/build_mpq.py", "FRAME_FILES")) do at[file] = i; end
	return at["Temucraft/TemucraftExperience.lua"] and at["Temucraft/TemucraftExperience.lua"] < at["Temucraft/TemucraftSettings.lua"]
		and at["Temucraft/TemucraftExperience.lua"] > at["Temucraft/TemucraftStore.lua"];
end)());
check("the Dynamic Scaling prompt is skipped", env.TemucraftFirstLogin:IsSkipped("DynamicScaling"));
Run(env);
local prompt = rawget(env, "TemucraftExperienceFrame");
check("a new account is asked", prompt ~= nil and prompt:IsShown());
check("not decided while asked", env.TemucraftExperience_Get() == nil);
check("World of Warcraft pre-selected", env.TemucraftExperienceCard1.check:IsShown() and not env.TemucraftExperienceCard2.check:IsShown());
local settings = rawget(env, "TemucraftSettingsFrame");
check("the settings window waits for the answer", not settings:IsShown());
env.TemucraftExperienceContinue:Click();
check("Continue closes it", not prompt:IsShown());
check("saved World of Warcraft", env.TemucraftStore_Get("A", "ui.experience") == "wow" and env.TemucraftExperience_Get() == "wow");
Run(env);
check("World of Warcraft: the settings window stays closed", not settings:IsShown());
check("World of Warcraft: one chat line instead", chatHas(env, "New Temucraft settings are available") and chatHas(env, "/tsettings"));
check("told once for this version", env.TemucraftStore_Get("A", "ui.settings.told") == "3");
check("not marked seen (New marks stay for when it is opened)", env.TemucraftStore_Get("A", "ui.settings.seen") == nil);
-- the Experience row at the top of the window
env.TemucraftSettings_Open();
check("the Experience row", env.TemucraftSettingsExperience:IsShown() and env.TemucraftSettingsExperienceBox:GetFontString():GetText() == "World of Warcraft");
env.TemucraftSettingsExperienceBox:Click();
check("switched to Sandbox there", env.TemucraftStore_Get("A", "ui.experience") == "sandbox"
	and env.TemucraftSettingsExperienceBox:GetFontString():GetText() == "Sandbox" and chatHas(env, "Experience: |cffffffffSandbox"));
env.TemucraftSettingsExperienceBox:Click();
check("and back", env.TemucraftStore_Get("A", "ui.experience") == "wow");
noErrors("World of Warcraft", env);

-- a new account picks Sandbox: the settings window opens after the prompt
env = Login({});
Run(env);
prompt = rawget(env, "TemucraftExperienceFrame");
check("asked", prompt ~= nil and prompt:IsShown());
env.TemucraftExperienceCard2:Click();
check("Sandbox selected", env.TemucraftExperienceCard2.check:IsShown() and not env.TemucraftExperienceCard1.check:IsShown());
env.TemucraftExperienceContinue:Click();
check("saved Sandbox", env.TemucraftStore_Get("A", "ui.experience") == "sandbox");
Run(env, 50);
settings = rawget(env, "TemucraftSettingsFrame");
check("Sandbox: the settings window opens", settings:IsShown());
check("no 'available' line for Sandbox", not chatHas(env, "New Temucraft settings are available"));
noErrors("Sandbox", env);

-- closed without picking: World of Warcraft
env = Login({});
Run(env);
prompt = rawget(env, "TemucraftExperienceFrame");
env.TemucraftExperienceCard2:Click();   -- selected but not confirmed
prompt:Hide();
check("closed: World of Warcraft", env.TemucraftStore_Get("A", "ui.experience") == "wow");
Run(env);
check("closed: no settings window", not env.TemucraftSettingsFrame:IsShown());
noErrors("closed", env);

-- asked once per account: the next character isn't asked
env = Login({ ["ui.experience"] = "sandbox", ["ui.settings.seen"] = "3" });
Run(env);
check("saved: not asked again", not (rawget(env, "TemucraftExperienceFrame") and env.TemucraftExperienceFrame:IsShown())
	and env.TemucraftExperience_Get() == "sandbox");
check("nothing new: no window", not env.TemucraftSettingsFrame:IsShown());
noErrors("saved", env);

-- accounts from before this prompt
env = Login({ ["ui.settings.seen"] = "1" });
Run(env);
check("opened settings before: Sandbox, not asked", not (rawget(env, "TemucraftExperienceFrame") and env.TemucraftExperienceFrame:IsShown())
	and env.TemucraftStore_Get("A", "ui.experience") == "sandbox");
check("Sandbox: new settings open the window", env.TemucraftSettingsFrame:IsShown());
noErrors("old Sandbox", env);
env = Login({ ["fav.mount"] = "1,2" });
Run(env);
check("played before, never opened settings: World of Warcraft, not asked",
	not (rawget(env, "TemucraftExperienceFrame") and env.TemucraftExperienceFrame:IsShown())
	and env.TemucraftStore_Get("A", "ui.experience") == "wow");
check("World of Warcraft: no window, a chat line", not env.TemucraftSettingsFrame:IsShown() and chatHas(env, "New Temucraft settings are available"));
noErrors("old World of Warcraft", env);

if ( failed > 0 ) then print(failed.." failed"); os.exit(1); end
print("all passed");

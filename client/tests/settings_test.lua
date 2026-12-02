-- Tests for the Temucraft Settings window (no client): lua5.1 client/tests/settings_test.lua (from the module folder)
-- Part 1: the logic (parsing the server's list, pages, "New", values). Part 2: the window on the WoW API mock
-- (wowmock.lua): HELLO at login, the list, opening by itself when the server has new choices, a change sent at once
-- with its chat line, OPEN from .temucraft settings, and no reopening once seen.
local dir = string.match(arg and arg[0] or "", "^(.*)[/\\]tests[/\\]") or "client";
local failed = 0;
local function check(name, ok) if ( not ok ) then failed = failed + 1; print("FAIL "..name); else print("ok   "..name); end end

-- [[ part 1: logic ]] --
dofile(dir.."/Interface/FrameXML/Temucraft/TemucraftSettings.lua");
local L = TemucraftSettingsLogic;

local LIST = {
	"BEGIN~3~6",
	"C~save_for~gameplay~~1~0~0~1~0~1~1~~0~Save my choices for",
	"O~save_for~0~The whole account", "O~save_for~1~This character only",
	"C~arachnophobia~accessibility~~0~1~0~1~0~1~1~character~1~Arachnophobia Mode (spiders look like crabs)",
	"T~arachnophobia~Spiders look like crabs.",
	"C~xp_kill~experience~~2~1.5~0~1~0~3~0.05~account~1~Kill experience",
	"C~xp_bg_av~experience~Battleground kills~2~1~0~1~0~3~0.05~server~1~Alterac Valley kills",
	"C~prompt_chest~prompts~~0~0~1~1~0~1~1~server~1~Ask before opening chests",
	"C~difficulty.aggro~scaling~Personal difficulty~2~1~0~3~0.5~1.5~0.05~server~1~Creature aggro range",
	"END~3",
};
local st = L.NewState();
local results = {};
for _, m in ipairs(LIST) do table.insert(results, (L.Parse(st, m))); end
check("the list is in only at END", results[#results] == "list" and st.loaded and #st.choices == 6 and st.version == 3);
check("nothing in before END", results[#results - 1] == nil);
local a = st.byId["arachnophobia"];
check("a switch", a.type == "bool" and a.value == 1 and not a.locked and a.source == "character" and a.hasDefault and a.tip == "Spiders look like crabs.");
check("a list with its options", st.byId["save_for"].type == "enum" and st.byId["save_for"].options[2] == "This character only");
local k = st.byId["xp_kill"];
check("a number", k.type == "number" and k.value == 1.5 and k.min == 0 and k.max == 3 and k.step == 0.05);
check("locked", st.byId["prompt_chest"].locked and L.SourceText(st.byId["prompt_chest"]) == "The server decides");
check("source text", L.SourceText(a) == "this character" and L.SourceText(k) == "account");
check("a label with ~ is kept whole", (function()
	local s2 = L.NewState();
	L.Parse(s2, "BEGIN~1~1"); L.Parse(s2, "C~x~gameplay~~0~0~0~1~0~1~1~~0~A~B"); L.Parse(s2, "END~1");
	return s2.byId.x.label == "A~B";
end)());

local pages = L.Pages(st);
local keys = {};
for _, p in ipairs(pages) do table.insert(keys, p.key); end
check("pages in the window's order", table.concat(keys, ",") == "gameplay,accessibility,scaling,prompts,experience");
check("category names", pages[3].text == "Scaling and difficulty" and L.CategoryText("other") == "Other");
local xp = pages[5];
check("choices without a group first, then the groups", xp.groups[1].header == nil and xp.groups[2].header == "Battleground kills");

-- New: since above what this account saw
check("new when the server is ahead", L.ShouldOpen(st, 2) and L.ShouldOpen(st, 0) and not L.ShouldOpen(st, 3));
check("new marks", L.IsNew(st.byId["difficulty.aggro"], 2) and not L.IsNew(a, 2));
check("a page with a new choice", L.PageHasNew(pages[3], 2) and not L.PageHasNew(pages[2], 2));
check("no opening without choices or when denied", not L.ShouldOpen(L.NewState(), 0) and (function()
	local s3 = L.NewState(); L.Parse(s3, "DENIED"); return not L.ShouldOpen(s3, 0);
end)());

-- values and messages
check("value texts", L.ValueText(a) == "on" and L.ValueText(st.byId["save_for"]) == "The whole account" and L.ValueText(k) == "1.5");
check("snap to the step and range", L.Snap(1.234, 0, 3, 0.05) == 1.25 and L.Snap(9, 0, 3, 0.05) == 3 and L.Snap(-1, 0, 3, 0.05) == 0);
check("numbers typed with a comma", L.ParseNumber("1,5") == 1.5 and L.ParseNumber(" 2 ") == 2 and L.ParseNumber("x") == nil);
check("set messages", L.SetMessage(a, 0) == "SET~arachnophobia~0" and L.SetMessage(k, 1.234) == "SET~xp_kill~1.25"
	and L.SetMessage(st.byId["save_for"], 1) == "SET~save_for~1");
check("no set for a locked choice", L.SetMessage(st.byId["prompt_chest"], 1) == nil);
check("chat line", string.find(L.ChatLine(a), "Arachnophobia Mode %(spiders look like crabs%): |cffffffffon", 1) ~= nil);
-- after a change
check("V updates the value", L.Parse(st, "V~xp_kill~2~character~0") == "value" and k.value == 2 and k.source == "character");
local what, id, why = L.Parse(st, "ERR~xp_kill~Pick a value from 0 to 3.");
check("ERR", what == "err" and id == "xp_kill" and why == "Pick a value from 0 to 3.");
check("OPEN", L.Parse(st, "OPEN") == "open");
check("the client's own Tutorials row", #L.LOCAL == 1 and L.LOCAL[1].client and L.LOCAL[1].category == "gameplay");

-- [[ part 2: the window on the mock ]] --
local M = dofile(dir.."/tests/wowmock.lua");
M.dir = dir;
local env = M.new();
for _, file in ipairs(M.tocFiles(dir.."/build_mpq.py", "FRAME_FILES")) do M.load(env, dir.."/Interface/FrameXML/"..file); end
check("all files load", #env.__errors == 0);
if ( #env.__errors > 0 ) then for _, e in ipairs(M.errors(env, 0)) do print(e); end end
check("our file is in FrameXML.toc", (function()
	for _, file in ipairs(M.tocFiles(dir.."/build_mpq.py", "FRAME_FILES")) do if ( file == "Temucraft/TemucraftSettings.lua" ) then return true; end end
end)());
local me = env.UnitName("player");
local function sent(prefix, text)
	for _, s in ipairs(env.__sent) do if ( s[1] == prefix and (not text or s[2] == text) ) then return true; end end
end
local function server(text) M.fire(env, "CHAT_MSG_ADDON", "TSET", text, "WHISPER", me); end
local frame = rawget(env, "TemucraftSettingsFrame");

env.__loggedIn = true;
M.fire(env, "PLAYER_LOGIN");
M.fire(env, "PLAYER_ENTERING_WORLD");
check("HELLO at login", sent("TSET", "HELLO~1"));
-- the store: this account saw version 1
M.fire(env, "CHAT_MSG_ADDON", "TUS", "B~A~ui.settings.seen", "WHISPER", me);
M.fire(env, "CHAT_MSG_ADDON", "TUS", "D~A~ui.settings.seen~1", "WHISPER", me);
M.fire(env, "CHAT_MSG_ADDON", "TUS", "E~A~ui.settings.seen", "WHISPER", me);
M.fire(env, "CHAT_MSG_ADDON", "TUS", "READY", "WHISPER", me);
for _, m in ipairs(LIST) do server(m); end
check("not open at once (the other prompts first)", not frame:IsShown());
M.tick(env, 200);
check("opens by itself: the server has new choices", frame:IsShown());
check("it has the categories", rawget(env, "TemucraftSettingsDefaults") ~= nil);
check("Options > Gameplay > Temucraft", env.TemucraftOptionsLogic.Page("temucraft") ~= nil
	and env.TemucraftOptionsLogic.Page("temucraft").section == "Gameplay");
-- closing remembers the version
frame:Hide();
check("seen version saved", env.TemucraftStore_Get("A", "ui.settings.seen") == "3");

-- a change: sent at once, the chat line after the server's answer
env.__sent = {};
env.TemucraftSettings_Open("accessibility");
check("open on a page", frame:IsShown());
local row;
for _, f in ipairs(env.__frames) do if ( f.choiceId == "arachnophobia" ) then row = f; end end
check("the Arachnophobia row", row ~= nil and row:IsShown());
local cb;
for _, c in ipairs(row and row.children or {}) do if ( c.kind == "CheckButton" ) then cb = c; end end
check("its checkbox is on", cb ~= nil and cb:GetChecked());
if ( cb ) then cb:Click(); end   -- (the mock flips it, like a real click)
check("SET sent", sent("TSET", "SET~arachnophobia~0"));
local chat = rawget(env, "DEFAULT_CHAT_FRAME");
local before = #(chat.messages or {});
server("V~arachnophobia~0~character~0");
server("OK~arachnophobia");
local last = chat.messages and chat.messages[#chat.messages] or "";
check("chat line after the change", #(chat.messages or {}) == before + 1 and string.find(last, "Arachnophobia", 1, true) and string.find(last, "off", 1, true));
check("value shown", env.TemucraftSettingsLogic.state.byId["arachnophobia"].value == 0 and not cb:GetChecked());
-- a locked choice: its checkbox is off limits
env.TemucraftSettings_Open("prompts");
local locked;
for _, f in ipairs(env.__frames) do if ( f.choiceId == "prompt_chest" ) then locked = f; end end
local lcb;
for _, c in ipairs(locked and locked.children or {}) do if ( c.kind == "CheckButton" ) then lcb = c; end end
check("locked row disabled", lcb ~= nil and not lcb:IsEnabled());
-- an error comes back in red
before = #(chat.messages or {});
server("ERR~xp_kill~Pick a value from 0 to 3.");
check("error in chat", #chat.messages == before + 1 and string.find(chat.messages[#chat.messages], "Pick a value", 1, true));
frame:Hide();
-- .temucraft settings opens it
server("OPEN");
check("OPEN shows the window", frame:IsShown());
frame:Hide();
-- /tsettings
env.SlashCmdList["TEMUCRAFTSETTINGS"]("");
check("/tsettings toggles it", frame:IsShown());
env.SlashCmdList["TEMUCRAFTSETTINGS"]("");
check("/tsettings again closes it", not frame:IsShown());
-- Esc menu row
check("Esc menu row", rawget(env, "TemucraftGameMenuButton_tsettings") ~= nil);
-- a second list with the same version (a reload): no opening by itself
for _, m in ipairs(LIST) do server(m); end
M.tick(env, 200);
check("no reopening once seen", not frame:IsShown());
check("no Lua errors", #env.__errors == 0);
if ( #env.__errors > 0 ) then for _, e in ipairs(M.errors(env, 0)) do print(e); end end

if ( failed > 0 ) then print(failed.." failed"); os.exit(1); end
print("all passed");

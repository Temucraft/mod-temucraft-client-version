-- Stub tests for the first-login queue (no client): lua5.1 client/tests/firstlogin_test.lua (from the module folder)
-- The prompts open one at a time: Starting Zone, then Choose your leveling experience, then the tutorial; the next
-- only after the one before is closed, answered or skipped because it doesn't apply.
local dir = string.match(arg and arg[0] or "", "^(.*)[/\\]tests[/\\]") or "client";
local failed = 0;
local function check(name, ok) if ( not ok ) then failed = failed + 1; print("FAIL "..name); else print("ok   "..name); end end

local function fresh()
	TemucraftFirstLogin = nil;
	dofile(dir.."/Interface/FrameXML/Temucraft/TemucraftFirstLogin.lua");
	return TemucraftFirstLogin;
end
-- a fake prompt: open() shows it, close() hides it
local log;
local function Prompt(name)
	local p = { shown = false };
	p.open = function() p.shown = true; table.insert(log, name); end;
	p.isOpen = function() return p.shown; end;
	p.close = function() p.shown = false; end;
	return p;
end

-- all three come, in the wrong order: shown in the fixed order, one at a time
local Q = fresh();
log = {};
local sz, ds, tu = Prompt("StartingZone"), Prompt("DynamicScaling"), Prompt("Tutorial");
Q:Expect("StartingZone"); Q:Expect("DynamicScaling");
Q:Add("Tutorial", tu.open, tu.isOpen);
Q:Update(0.1);
check("tutorial waits while the earlier ones may still come", #log == 0);
Q:Add("DynamicScaling", ds.open, ds.isOpen);
Q:Update(0.1);
check("scaling waits for the starting zone", #log == 0);
Q:Add("StartingZone", sz.open, sz.isOpen);
Q:Update(0.1);
check("starting zone first", table.concat(log, ",") == "StartingZone" and sz.shown and not ds.shown and not tu.shown);
Q:Update(0.1);
check("nothing else while it is up", #log == 1);
sz.close(); Q:Done("StartingZone");
Q:Update(0.1);
check("then the scaling choice", table.concat(log, ",") == "StartingZone,DynamicScaling" and ds.shown and not tu.shown);
ds.close();   -- closed without Done: the queue sees it
Q:Update(0.1);
check("then the tutorial", table.concat(log, ",") == "StartingZone,DynamicScaling,Tutorial" and tu.shown);
tu.close(); Q:Update(0.1);
check("queue empty at the end", Q.active == nil and next(Q.items) == nil);

-- a prompt that doesn't apply: the next one opens
Q = fresh();
log = {};
sz, ds, tu = Prompt("StartingZone"), Prompt("DynamicScaling"), Prompt("Tutorial");
Q:Expect("StartingZone"); Q:Expect("DynamicScaling");
Q:Add("Tutorial", tu.open, tu.isOpen);
Q:Done("StartingZone");          -- already chose a zone (or too high a level)
Q:Update(0.1);
check("scaling still expected: tutorial waits", #log == 0);
Q:Done("DynamicScaling");        -- "do not ask again", or no module on the server
Q:Update(0.1);
check("not applicable -> next opens", table.concat(log, ",") == "Tutorial" and tu.shown);

-- the starting zone never comes: after its wait the next one opens
Q = fresh();
log = {};
ds = Prompt("DynamicScaling");
dofile(dir.."/Interface/FrameXML/Temucraft/TemucraftStartingZone.lua");   -- expects StartingZone at load
TemucraftStartingZoneLogic.Expect(Q, 1);                                   -- entering the world at level 1
Q:Add("DynamicScaling", ds.open, ds.isOpen);
Q:Update(5);
check("waits for the server's window", #log == 0);
Q:Update(TemucraftStartingZoneLogic.WAIT);
check("no window in time -> scaling opens", table.concat(log, ",") == "DynamicScaling");

-- above the starting levels there is nothing to wait for
Q = fresh();
log = {};
ds = Prompt("DynamicScaling");
Q:Expect("StartingZone");
TemucraftStartingZoneLogic.Expect(Q, 60);
Q:Add("DynamicScaling", ds.open, ds.isOpen);
Q:Update(0.1);
check("high level: no wait", table.concat(log, ",") == "DynamicScaling");

-- a prompt whose open shows nothing is skipped; one that errors doesn't stop the queue
Q = fresh();
log = {};
tu = Prompt("Tutorial");
Q:Add("DynamicScaling", function() end, function() return false; end);
Q:Add("StartingZone", function() error("boom"); end, function() return true; end);
Q:Add("Tutorial", tu.open, tu.isOpen);
Q:Update(0.1); Q:Update(0.1); Q:Update(0.1);
check("empty or broken prompts skipped", table.concat(log, ",") == "Tutorial");

-- the starting zone sent again (closed unpicked, Enforce) while the scaling choice is up: it waits, then comes back
Q = fresh();
log = {};
sz, ds = Prompt("StartingZone"), Prompt("DynamicScaling");
Q:Add("DynamicScaling", ds.open, ds.isOpen);
Q:Update(0.1);
Q:Add("StartingZone", sz.open, sz.isOpen);
Q:Update(0.1);
check("never over the one that is up", table.concat(log, ",") == "DynamicScaling" and not sz.shown);
ds.close(); Q:Update(0.1);
check("comes after it", table.concat(log, ",") == "DynamicScaling,StartingZone" and sz.shown);

-- an Expect without a time gives up after MAX_WAIT
Q = fresh();
log = {};
tu = Prompt("Tutorial");
Q:Expect("DynamicScaling");
Q:Add("Tutorial", tu.open, tu.isOpen);
Q:Update(Q.MAX_WAIT - 1);
check("held", #log == 0);
Q:Update(2);
check("given up after MAX_WAIT", table.concat(log, ",") == "Tutorial");

-- an unknown name comes after the known ones
Q = fresh();
log = {};
local other, tu2 = Prompt("Other"), Prompt("Tutorial");
Q:Add("Other", other.open, other.isOpen);
Q:Add("Tutorial", tu2.open, tu2.isOpen);
Q:Update(0.1); tu2.close(); Q:Update(0.1);
check("unknown names last", table.concat(log, ",") == "Tutorial,Other");

print(failed == 0 and "all passed" or (failed.." failed"));
os.exit(failed == 0 and 0 or 1);

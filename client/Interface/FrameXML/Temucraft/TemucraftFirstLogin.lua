-- Temucraft first-login queue: the prompts a new character gets at login open one at a time, in a fixed order, the
-- next one only after the one before is closed or answered (or skipped because it doesn't apply):
--   1. StartingZone       the starting zone window (TemucraftStartingZone.lua, mod-temucraft-starting-zone)
--   2. Experience         "Choose your experience": World of Warcraft or Sandbox, once per account
--                         (TemucraftExperience.lua)
--   3. DynamicScaling     "Choose your leveling experience!" (the DynamicScaling addon, mod-dynamic-scaling). Skipped
--                         when TemucraftExperience.lua is there: the scaling choice is in the Temucraft Settings window
--   4. Tutorial           the tutorial ("This account already finished the tutorial. Skip it?", TemucraftTutorial.lua)
--   5. TemucraftSettings  the Temucraft Settings window (new settings, or Sandbox just picked)
-- (DragonUI's "Quest Icons on Nameplates" prompt never opens by itself: DragonUI's icons are the default.)
-- Built into FrameXML, so it is loaded before any addon. An addon uses it only when it is there and opens its prompt
-- itself otherwise (an older client, or without the Temucraft interface):
--   TemucraftFirstLogin:Expect(name, seconds)   name may still come: the prompts after it wait for it (seconds: give
--                                               up waiting after that long; nil: until Add / Done, at most MAX_WAIT)
--   TemucraftFirstLogin:Add(name, open, isOpen) name has a prompt: open() shows it when its turn comes; isOpen() says
--                                               whether it is still up (when it says no, the next one opens)
--   TemucraftFirstLogin:Done(name)              name was answered, closed, or has nothing to show
--   TemucraftFirstLogin:Skip(name)              name never opens here (its Expect and Add are ignored from now on)
-- A name not in ORDER comes after the known ones, in the order it was added.
TemucraftFirstLogin = TemucraftFirstLogin or {};
local Q = TemucraftFirstLogin;

Q.ORDER = { StartingZone = 1, Experience = 2, DynamicScaling = 3, Tutorial = 4, TemucraftSettings = 5 };
Q.MAX_WAIT = 120;   -- seconds an Expect without a time waits at most
Q.items = Q.items or {};
Q.skipped = Q.skipped or {};
Q.time = Q.time or 0;
Q.seq = Q.seq or 0;

local function Item(name)
	local it = Q.items[name];
	if ( not it ) then
		Q.seq = Q.seq + 1;
		it = { name = name, seq = Q.seq };
		Q.items[name] = it;
	end
	return it;
end

local function Before(a, b)
	local ra, rb = Q.ORDER[a.name] or 100, Q.ORDER[b.name] or 100;
	if ( ra ~= rb ) then return ra < rb; end
	return a.seq < b.seq;
end

function Q:Expect(name, seconds)
	if ( self.skipped[name] ) then return; end
	local it = Item(name);
	if ( it.open ) then return; end   -- already added
	it.expect = true;
	it.deadline = self.time + (seconds or self.MAX_WAIT);
end

function Q:Add(name, open, isOpen)
	if ( self.skipped[name] ) then return; end
	local it = Item(name);
	it.expect, it.deadline = nil, nil;
	it.open, it.isOpen = open, isOpen;
	if ( self.active == name ) then   -- shown again while it is the one up (a server sent it again): show it now
		pcall(open);
	end
end

function Q:Done(name)
	self.items[name] = nil;
	if ( self.active == name ) then self.active = nil; end
end

function Q:Skip(name)
	self.skipped[name] = true;
	if ( self.active ~= name ) then self.items[name] = nil; end   -- one that is already up stays until it is closed
end
function Q:IsSkipped(name) return self.skipped[name] == true; end

function Q:IsActive(name) return self.active == name; end
function Q:IsWaiting(name) return self.items[name] ~= nil and self.active ~= name; end

-- called every frame (and by the tests); opens the next prompt when nothing is up
function Q:Update(elapsed)
	self.time = self.time + (elapsed or 0);
	if ( self.active ) then
		local it = self.items[self.active];
		if ( it and it.isOpen and it.isOpen() ) then return; end
		if ( it ) then self.items[self.active] = nil; end   -- closed without Done
		self.active = nil;
	end
	for name, it in pairs(self.items) do
		if ( it.expect and it.deadline and self.time >= it.deadline ) then self.items[name] = nil; end
	end
	local first;
	for _, it in pairs(self.items) do
		if ( not first or Before(it, first) ) then first = it; end
	end
	if ( not first or first.expect ) then return; end   -- nothing, or the next one may still come
	self.active = first.name;
	local ok = pcall(first.open);
	if ( not ok or not (first.isOpen and first.isOpen()) ) then   -- nothing shown: on to the next one next time
		self.items[first.name] = nil;
		self.active = nil;
	end
end

if ( not CreateFrame ) then return; end   -- tests drive Update themselves

local driver = CreateFrame("Frame", "TemucraftFirstLoginFrame");
driver:SetScript("OnUpdate", function(self, elapsed) Q:Update(elapsed); end);

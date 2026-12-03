-- The character screen's AddOns list (the client's GlueXML AddonList) and the built-in DragonUI: DragonUI is the
-- Temucraft interface (the server ships its two folders, build_dragonui_addon.py), so its rows are greyed, say so,
-- and can't be unticked. In game TemucraftDragonUI.lua and TemucraftAddOns.lua do the same, and the launcher turns it
-- back on before every start. Only the server's copy is locked ("## X-Temucraft-Builtin: 1" in its .toc); where the
-- login screens have no GetAddOnMetadata, the folder names decide (DragonUI is required on Live too).
TemucraftGlueAddOnsLogic = {};
local G = TemucraftGlueAddOnsLogic;

G.LOCKED = { DragonUI = true, DragonUI_Options = true };
G.STATUS = "Temucraft interface";

-- name: the addon's folder; marker: DragonUI's X-Temucraft-Builtin, or false when it can't be read here
function G.IsLocked(name, marker)
	if ( not G.LOCKED[name] ) then return false; end
	if ( marker == false ) then return true; end
	return marker == "1";
end

-- what AddonList_Enable should do: the enabled value to pass on (a locked row always stays on)
function G.EnableValue(locked, enabled)
	if ( locked ) then return 1; end
	return enabled;
end

if ( not AddonList_Update or not AddonList_Enable or not GetAddOnInfo ) then return; end   -- tests load only the logic

local function Marker()
	if ( type(GetAddOnMetadata) ~= "function" ) then return false; end
	local ok, value = pcall(GetAddOnMetadata, "DragonUI", "X-Temucraft-Builtin");
	if ( not ok ) then return false; end
	return value;
end

local function Locked(index)
	local name = index and GetAddOnInfo(index);
	return G.IsLocked(name, Marker());
end

local update = AddonList_Update;
AddonList_Update = function(...)
	update(...);
	for i = 1, (MAX_ADDONS_DISPLAYED or 0) do
		local entry, check = _G["AddonListEntry"..i], _G["AddonListEntry"..i.."Enabled"];
		if ( entry and check and entry:IsShown() ) then
			if ( Locked(entry:GetID()) ) then
				check:SetChecked(1);
				check:Disable();
				check.tooltip = nil;
				local status = _G["AddonListEntry"..i.."Status"];
				if ( status ) then status:SetText(G.STATUS); end
			else
				check:Enable();
			end
		end
	end
end

local enable = AddonList_Enable;
AddonList_Enable = function(index, enabled)
	return enable(index, G.EnableValue(Locked(index), enabled));
end

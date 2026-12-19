-- Shows a reminder while a fishing pole is equipped and you have not fished for a while.
-- Nothing runs unless a pole is equipped: the cast events and the one-second check only
-- exist for as long as it is.
local ADDON, ns = ...

local DEFAULT_TEXT, MAX_TEXT = "Time to fish!", 40
ns.DEFAULT_TEXT, ns.MAX_TEXT = DEFAULT_TEXT, MAX_TEXT
local DEFAULTS = { text = DEFAULT_TEXT, delay = 60, sound = true, scale = 1, test = false, pos = { 0, 180 }, castButton = true, buttonPos = { 0, -120 } }
local FISHING_SPELL = 7620
local POLE_CLASS, POLE_SUBCLASS = 2, 20 -- weapon, fishing pole
local MAINHAND = 16
local ICON = "Interface\\Icons\\Trade_Fishing"

local db
local ticker
local lastFished = 0
local fishingName
local due = false -- the reminder is owed (no fishing for db.delay seconds)
local editMode, selected, ignoreClear = false, false, false

local function IsPoleEquipped()
	local id = GetInventoryItemID("player", MAINHAND)
	if not id then return false end
	local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(id)
	return class == POLE_CLASS and subclass == POLE_SUBCLASS
end

---------------------------------------------------------------------------
-- Reminder frame
---------------------------------------------------------------------------
local frame = CreateFrame("Frame", "FishingReminderFrame", UIParent, "BackdropTemplate")
frame:SetSize(230, 44)
frame:SetFrameStrata("HIGH")
frame:SetMovable(true)
frame:SetClampedToScreen(true)
frame:SetBackdrop({
	bgFile = "Interface\\Buttons\\WHITE8X8",
	edgeFile = "Interface\\Buttons\\WHITE8X8",
	edgeSize = 1,
})
frame:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
frame:SetBackdropBorderColor(0, 0, 0, 1)
frame:Hide()

frame.icon = frame:CreateTexture(nil, "ARTWORK")
frame.icon:SetSize(32, 32)
frame.icon:SetPoint("LEFT", 6, 0)
frame.icon:SetTexture(ICON)
frame.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

frame.text = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
frame.text:SetPoint("LEFT", frame.icon, "RIGHT", 10, 0)
frame.text:SetText(DEFAULT_TEXT)

local function Place(f, pos, scale)
	f:ClearAllPoints()
	f:SetPoint("CENTER", UIParent, "CENTER", pos[1] / scale, pos[2] / scale)
end

-- Where a dragged frame ended up, from the screen centre in UIParent units
local function Position(f)
	local x, y = f:GetCenter()
	if not x then return end
	local ratio = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
	return { x * ratio - UIParent:GetWidth() / 2, y * ratio - UIParent:GetHeight() / 2 }
end

---------------------------------------------------------------------------
-- Cast button
---------------------------------------------------------------------------
local button = CreateFrame("Button", "FishingReminderCastButton", UIParent, "SecureActionButtonTemplate")
button:SetSize(64, 64)
button:SetMovable(true)
button:SetClampedToScreen(true)
button:RegisterForClicks("AnyUp", "AnyDown")
button:Hide()
local icon = button:CreateTexture(nil, "BACKGROUND")
icon:SetAllPoints()
icon:SetTexture(ICON)
icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
button:SetNormalTexture("Interface\\Buttons\\UI-Quickslot2")
local border = button:GetNormalTexture()
border:ClearAllPoints()
border:SetPoint("CENTER", 0, -64 / 36)
border:SetSize(64 * 64 / 36, 64 * 64 / 36)
button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
button:GetPushedTexture():SetAllPoints()
button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
button:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetSpellByID(FISHING_SPELL)
	GameTooltip:Show()
end)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)

---------------------------------------------------------------------------
-- Edit Mode highlight: blue when available, gold when selected (opens the settings dialog)
---------------------------------------------------------------------------
local overlays = {}

local function Paint(overlay)
	local on = selected == overlay
	local r, g, b = 0.4, 0.7, 1
	if on then r, g, b = 1, 0.82, 0 end
	overlay.fill:SetColorTexture(0.25, 0.55, 1, on and 0.45 or 0.3)
	for _, e in ipairs(overlay.edges) do e:SetColorTexture(r, g, b, 1) end
end

-- Selects one highlight, or none
function ns.SetSelected(overlay)
	selected = overlay or false
	for _, o in ipairs(overlays) do Paint(o) end
	if selected then
		if EditModeManagerFrame and EditModeManagerFrame.ClearSelectedSystem then
			ignoreClear = true
			pcall(EditModeManagerFrame.ClearSelectedSystem, EditModeManagerFrame)
			ignoreClear = false
		end
		ns.ShowEditDialog()
	elseif ns.HideEditDialog then
		ns.HideEditDialog()
	end
end

-- Covers its target while Edit Mode is open, so dragging never clicks it
local function MakeOverlay(target, name, save)
	local o = CreateFrame("Frame", nil, target)
	o:SetPoint("TOPLEFT", -3, 3)
	o:SetPoint("BOTTOMRIGHT", 3, -3)
	o:SetFrameLevel(target:GetFrameLevel() + 20)
	o:EnableMouse(true)
	o:RegisterForDrag("LeftButton")
	o:Hide()
	o.fill = o:CreateTexture(nil, "OVERLAY")
	o.fill:SetAllPoints()
	o.edges = {}
	for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
		{ "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local e = o:CreateTexture(nil, "OVERLAY")
		e:SetPoint(p[1])
		e:SetPoint(p[2])
		if p[3] then e:SetHeight(2) else e:SetWidth(2) end
		o.edges[i] = e
	end
	local label = o:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("BOTTOM", o, "TOP", 0, 2)
	label:SetText(name)
	o:SetScript("OnMouseDown", function(self) ns.SetSelected(self) end)
	o:SetScript("OnDragStart", function(self)
		ns.SetSelected(self)
		if not InCombatLockdown() then target:StartMoving() end
	end)
	o:SetScript("OnDragStop", function()
		if InCombatLockdown() then return end
		target:StopMovingOrSizing()
		save(Position(target))
	end)
	overlays[#overlays + 1] = o
	Paint(o)
	return o
end

local overlay = MakeOverlay(frame, "Fishing Reminder", function(pos)
	db.pos = pos or db.pos
	Place(frame, db.pos, db.scale)
end)
local buttonOverlay = MakeOverlay(button, "Cast button", function(pos)
	db.buttonPos = pos or db.buttonPos
	Place(button, db.buttonPos, 1)
end)

-- The button is secure, so it only changes out of combat (PLAYER_REGEN_ENABLED catches up).
-- A state driver hides it during combat.
local function LayoutButton()
	if InCombatLockdown() then return end
	button:SetAttribute("type", "spell")
	button:SetAttribute("spell", fishingName or FISHING_SPELL)
	Place(button, db.buttonPos, 1)
	buttonOverlay:SetShown(editMode)
	if db.castButton and ticker and not editMode then
		RegisterStateDriver(button, "visibility", "[combat] hide; show")
	else
		UnregisterStateDriver(button, "visibility")
		button:SetShown(db.castButton and editMode)
	end
end

-- The reminder shows when it is due, while testing, and while Edit Mode is open
local function Layout()
	if not db then return end
	frame:SetScale(db.scale)
	frame.text:SetText(db.text:match("%S") and db.text or DEFAULT_TEXT)
	frame:SetWidth(math.max(120, frame.text:GetStringWidth() + 64))
	Place(frame, db.pos, db.scale)
	overlay:SetShown(editMode)
	LayoutButton()
	if selected and (not editMode or (selected == buttonOverlay and not db.castButton)) then ns.SetSelected(false) end
	frame:SetShown(due or db.test or editMode)
end

function ns.ApplySettings() Layout() end
function ns.GetDB() return db end

function ns.SetTest(on)
	db.test = on and true or false
	Layout()
end

function ns.ResetPosition()
	db.pos = { DEFAULTS.pos[1], DEFAULTS.pos[2] }
	db.buttonPos = { DEFAULTS.buttonPos[1], DEFAULTS.buttonPos[2] }
	Layout()
end

---------------------------------------------------------------------------
-- Tracking
---------------------------------------------------------------------------
local events = CreateFrame("Frame")

local function Fished()
	lastFished = GetTime()
	due = false
	Layout()
end

local function Check()
	if due or GetTime() - lastFished < db.delay or InCombatLockdown() or UnitIsDeadOrGhost("player") then return end
	due = true
	Layout()
	if db.sound then PlaySound(SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master") end
end

local function Update()
	if IsPoleEquipped() then
		if not ticker then
			Fished()
			ticker = C_Timer.NewTicker(1, Check)
			events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
			events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
			Layout()
		end
	elseif ticker then
		ticker:Cancel()
		ticker = nil
		events:UnregisterEvent("UNIT_SPELLCAST_CHANNEL_START")
		events:UnregisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
		due = false
		Layout()
	end
end

events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event, _, _, spellID)
	if event == "PLAYER_LOGIN" then
		FishingReminderDB = FishingReminderDB or {}
		db = FishingReminderDB
		for k, v in pairs(DEFAULTS) do
			if db[k] == nil then db[k] = type(v) == "table" and { unpack(v) } or v end
		end
		fishingName = C_Spell.GetSpellName(FISHING_SPELL)
		ns.BuildOptions()
		if EditModeManagerFrame then
			hooksecurefunc(EditModeManagerFrame, "EnterEditMode", function() editMode = true Layout() end)
			hooksecurefunc(EditModeManagerFrame, "ExitEditMode", function() editMode = false Layout() end)
			if EditModeManagerFrame.ClearSelectedSystem then
				-- another Edit Mode element was picked
				hooksecurefunc(EditModeManagerFrame, "ClearSelectedSystem", function()
					if selected and not ignoreClear then ns.SetSelected(false) end
				end)
			end
			editMode = EditModeManagerFrame.IsEditModeActive and EditModeManagerFrame:IsEditModeActive() or false
		end
		self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
		self:RegisterEvent("PLAYER_ENTERING_WORLD")
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		Layout()
		Update()
	elseif event == "PLAYER_REGEN_ENABLED" then
		Layout()
	elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_ENTERING_WORLD" then
		Update()
	elseif not fishingName or C_Spell.GetSpellName(spellID) == fishingName then
		Fished() -- casting or finishing a cast both count as fishing
	end
end)

SLASH_FISHINGREMINDER1 = "/fishingreminder"
SlashCmdList.FISHINGREMINDER = function(input)
	if not db then return end
	if (input or ""):lower():match("^%s*test") then
		ns.SetTest(not db.test)
		ns.RefreshOptions()
	else
		ns.OpenOptions()
	end
end

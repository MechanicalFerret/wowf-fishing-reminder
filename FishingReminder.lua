-- Shows a reminder while a fishing pole is equipped and you have not fished for a while.
-- Nothing runs unless a pole is equipped: the cast events and the one-second check only
-- exist for as long as it is.
local ADDON, ns = ...

local DEFAULT_TEXT, MAX_TEXT = "Time to fish!", 40
ns.DEFAULT_TEXT, ns.MAX_TEXT = DEFAULT_TEXT, MAX_TEXT
local DEFAULTS = { text = DEFAULT_TEXT, delay = 60, sound = true, scale = 1, test = false, pos = { 0, 180 } }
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

local function ApplyPosition()
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "CENTER", db.pos[1] / db.scale, db.pos[2] / db.scale)
end

local function SavePosition()
	local x, y = frame:GetCenter()
	if not x then return end
	local ratio = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
	db.pos = { x * ratio - UIParent:GetWidth() / 2, y * ratio - UIParent:GetHeight() / 2 }
	ApplyPosition()
end

-- Edit Mode style highlight: blue when available, gold when selected (opens the settings dialog)
local overlay = CreateFrame("Frame", nil, frame)
overlay:SetPoint("TOPLEFT", -3, 3)
overlay:SetPoint("BOTTOMRIGHT", 3, -3)
overlay:SetFrameLevel(frame:GetFrameLevel() + 20)
overlay:EnableMouse(true)
overlay:RegisterForDrag("LeftButton")
overlay:Hide()
overlay.fill = overlay:CreateTexture(nil, "OVERLAY")
overlay.fill:SetAllPoints()
overlay.edges = {}
for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
	{ "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
	local e = overlay:CreateTexture(nil, "OVERLAY")
	e:SetPoint(p[1])
	e:SetPoint(p[2])
	if p[3] then e:SetHeight(2) else e:SetWidth(2) end
	overlay.edges[i] = e
end
local label = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
label:SetPoint("BOTTOM", overlay, "TOP", 0, 2)
label:SetText("Fishing Reminder")

function ns.SetSelected(sel)
	selected = sel and true or false
	local r, g, b = 0.4, 0.7, 1
	if selected then r, g, b = 1, 0.82, 0 end
	overlay.fill:SetColorTexture(0.25, 0.55, 1, selected and 0.45 or 0.3)
	for _, e in ipairs(overlay.edges) do e:SetColorTexture(r, g, b, 1) end
	if selected then
		if EditModeManagerFrame and EditModeManagerFrame.ClearSelectedSystem then
			ignoreClear = true
			pcall(EditModeManagerFrame.ClearSelectedSystem, EditModeManagerFrame)
			ignoreClear = false
		end
		ns.ShowEditDialog(frame)
	else
		ns.HideEditDialog()
	end
end

overlay:SetScript("OnMouseDown", function() ns.SetSelected(true) end)
overlay:SetScript("OnDragStart", function()
	ns.SetSelected(true)
	frame:StartMoving()
end)
overlay:SetScript("OnDragStop", function()
	frame:StopMovingOrSizing()
	SavePosition()
end)

-- The reminder shows when it is due, while testing, and while Edit Mode is open
local function Layout()
	if not db then return end
	frame:SetScale(db.scale)
	frame.text:SetText(db.text:match("%S") and db.text or DEFAULT_TEXT)
	frame:SetWidth(math.max(120, frame.text:GetStringWidth() + 64))
	ApplyPosition()
	overlay:SetShown(editMode)
	if not editMode and selected then ns.SetSelected(false) end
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
		Layout()
		Update()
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

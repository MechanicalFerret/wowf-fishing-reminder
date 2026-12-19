local ADDON, ns = ...

local panel, category
local refreshers = {}

-- Section title with a thin rule under it
local function Header(parent, text, x, y, width)
	local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	fs:SetPoint("TOPLEFT", x, y)
	fs:SetText(text)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetColorTexture(1, 1, 1, 0.15)
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", x, y - 22)
	line:SetWidth(width or 280)
	return fs
end

-- Hover explanations, keyed by the option's label (checkboxes) or key (sliders)
local TIPS = {
	["Play a sound"] = "Plays a warning sound when the reminder appears.",
	["Cast button"] = "A large button that casts Fishing, shown while a fishing pole is equipped. Move it in Edit Mode. Hidden in combat.",
	text = "The message shown in the reminder (up to " .. ns.MAX_TEXT .. " characters). Empty restores the default.",
	scale = "Size of the reminder.",
	delay = "How long you can go without fishing, with a pole equipped, before the reminder appears.",
}

local function Tip(frame, title, text)
	if not text then return end
	frame:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(title, 1, 1, 1)
		GameTooltip:AddLine(text, nil, nil, nil, true)
		GameTooltip:Show()
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Every option is one row: the label on the left, its control on the right.
-- parent.labelW is the width of the label column.
local function RowLabel(parent, text, x, y, labelW)
	local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	fs:SetPoint("TOPLEFT", x, y - 5)
	fs:SetWidth(labelW - 8)
	fs:SetJustifyH("LEFT")
	fs:SetWordWrap(false)
	fs:SetText(text)
	return fs
end

-- The label is part of the hit area, so clicking it toggles the box too
local function Checkbox(parent, label, x, y, key)
	local labelW = parent.labelW
	local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	c:SetPoint("TOPLEFT", x + labelW, y)
	c:SetHitRectInsets(-labelW, 0, 0, 0)
	local text = c.text or c.Text or _G[c:GetName() and (c:GetName() .. "Text") or ""]
	if text then text:SetText("") end
	RowLabel(parent, label, x, y, labelW)
	c:SetScript("OnClick", function(self)
		ns.GetDB()[key] = self:GetChecked() and true or false
		ns.ApplySettings()
	end)
	refreshers[#refreshers + 1] = function() c:SetChecked(ns.GetDB()[key]) end
	Tip(c, label, TIPS[label])
	return c
end

local function Slider(parent, label, x, y, min, max, step, key, fmt)
	local labelW = parent.labelW
	local title = RowLabel(parent, label, x, y, labelW)

	local s = CreateFrame("Slider", nil, parent)
	s:SetOrientation("HORIZONTAL")
	s:SetSize(parent.controlW, 16)
	s:SetPoint("TOPLEFT", x + labelW + 4, y - 5)
	s:SetMinMaxValues(min, max)
	s:SetValueStep(step)
	s:SetObeyStepOnDrag(true)
	local track = s:CreateTexture(nil, "BACKGROUND")
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetHeight(4)
	track:SetColorTexture(0.25, 0.25, 0.25, 1)
	s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
	s:GetThumbTexture():SetSize(20, 28)

	Tip(s, label, TIPS[key])

	local function show(v) title:SetText(label .. ": |cffffffff" .. string.format(fmt, v) .. "|r") end
	s:SetScript("OnValueChanged", function(self, v)
		if self.syncing then return end
		ns.GetDB()[key] = v
		show(v)
		ns.ApplySettings()
	end)
	refreshers[#refreshers + 1] = function()
		local v = ns.GetDB()[key]
		s.syncing = true
		s:SetValue(v)
		s.syncing = false
		show(v)
	end
	return s
end

-- Text box for the reminder message
local function TextBox(parent, label, x, y, key)
	local labelW = parent.labelW
	RowLabel(parent, label, x, y, labelW)
	local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	e:SetSize(parent.controlW + 20, 20)
	e:SetPoint("TOPLEFT", x + labelW + 8, y - 2)
	e:SetAutoFocus(false)
	e:SetMaxLetters(ns.MAX_TEXT)
	e:SetScript("OnTextChanged", function(self, user)
		if not user then return end
		ns.GetDB()[key] = self:GetText()
		ns.ApplySettings()
	end)
	e:SetScript("OnEnterPressed", e.ClearFocus)
	e:SetScript("OnEscapePressed", e.ClearFocus)
	e:SetScript("OnEditFocusLost", function(self)
		if not self:GetText():match("%S") then
			ns.GetDB()[key] = ns.DEFAULT_TEXT
			ns.ApplySettings()
		end
		self:SetText(ns.GetDB()[key])
	end)
	refreshers[#refreshers + 1] = function() if not e:HasFocus() then e:SetText(ns.GetDB()[key]) end end
	Tip(e, label, TIPS[key])
	return e
end

-- One button that flips the test mode: the reminder stays visible while it is on
local function TestButton(parent, x, y)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(140, 22)
	b:SetPoint("TOPLEFT", x, y)
	b:SetScript("OnClick", function()
		ns.SetTest(not ns.GetDB().test)
		ns.RefreshOptions()
	end)
	Tip(b, "Test reminder", "Keeps the reminder on screen so you can see it and place it. Click again to stop.")
	refreshers[#refreshers + 1] = function() b:SetText(ns.GetDB().test and "Stop test" or "Test reminder") end
	return b
end

local function ResetButton(parent, x, y)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(140, 22)
	b:SetPoint("TOPLEFT", x, y)
	b:SetText("Reset position")
	b:SetScript("OnClick", ns.ResetPosition)
	return b
end

function ns.RefreshOptions()
	for _, fn in ipairs(refreshers) do fn() end
end

-- Settings in a movable window, shown while the reminder is selected in Edit Mode
local dialog

function ns.ShowEditDialog()
	if not dialog then
		dialog = CreateFrame("Frame", "FishingReminderEditDialog", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
		dialog:SetSize(290, 256)
		dialog:SetFrameStrata("DIALOG")
		dialog:SetClampedToScreen(true)
		dialog:EnableMouse(true)
		-- a free-standing window: it opens in the middle of the screen and is dragged where you want it
		dialog:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
		dialog:SetMovable(true)
		dialog:RegisterForDrag("LeftButton")
		dialog:SetScript("OnDragStart", dialog.StartMoving)
		dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)
		dialog:SetBackdrop({
			bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
			edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
			tile = true, tileSize = 32, edgeSize = 32,
			insets = { left = 11, right = 12, top = 12, bottom = 11 },
		})
		local t = dialog:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
		t:SetPoint("TOPLEFT", 20, -20)
		t:SetText("Fishing Reminder")
		local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
		close:SetPoint("TOPRIGHT", -4, -4)
		close:SetScript("OnClick", function() ns.SetSelected(false) end)

		dialog.labelW, dialog.controlW = 125, 110
		TextBox(dialog, "Message", 20, -48, "text")
		Slider(dialog, "Remind after", 20, -76, 10, 300, 5, "delay", "%d sec")
		Slider(dialog, "Scale", 20, -104, 0.5, 2, 0.05, "scale", "%.2f")
		Checkbox(dialog, "Play a sound", 20, -132, "sound")
		Checkbox(dialog, "Cast button", 20, -160, "castButton")
		TestButton(dialog, 20, -194)
		ResetButton(dialog, 20, -222)
	end
	ns.RefreshOptions()
	dialog:Show()
end

function ns.HideEditDialog()
	if dialog then dialog:Hide() end
end

function ns.OpenOptions()
	if category and Settings and Settings.OpenToCategory then
		Settings.OpenToCategory(category:GetID())
	end
end

function ns.BuildOptions()
	panel = CreateFrame("Frame")
	panel.name = "Fishing Reminder"

	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText("Fishing Reminder")

	panel.labelW, panel.controlW = 170, 110

	Header(panel, "Reminder", 16, -64)
	Slider(panel, "Remind after", 16, -96, 10, 300, 5, "delay", "%d sec")
	Checkbox(panel, "Play a sound", 16, -126, "sound")

	Checkbox(panel, "Cast button", 16, -152, "castButton")

	Header(panel, "Appearance", 16, -202)
	TextBox(panel, "Message", 16, -234, "text")
	Slider(panel, "Scale", 16, -264, 0.5, 2, 0.05, "scale", "%.2f")
	TestButton(panel, 16, -298)
	ResetButton(panel, 164, -298)
	local tip = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	tip:SetPoint("TOPLEFT", 16, -332)
	tip:SetText("Drag the reminder and the cast button in Edit Mode to move them.")

	-- The settings window can show the panel without a usable OnShow, so sync on
	-- every hook it offers and once up front.
	local function refresh()
		for _, fn in ipairs(refreshers) do fn() end
	end
	panel.OnRefresh = refresh
	panel:SetScript("OnShow", function()
		refresh()
		C_Timer.After(0, refresh)
	end)
	refresh()

	if Settings and Settings.RegisterCanvasLayoutCategory then
		category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
		Settings.RegisterAddOnCategory(category)
	end
end

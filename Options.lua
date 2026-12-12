-- Options panel (Options > AddOns > MyPlates).
--
-- One row per nameplate type: its name, drawn in the current color, and a swatch.
-- Clicking the swatch opens a fly-out listing the named colors (each with its name
-- as text), the color wheel, and a reset to the default color.
local ADDON, ns = ...

local category
local rows = {}        -- key -> row frame
local flyout           -- the shared color fly-out

local ROW_H = 36
local SWATCH = 16
local ITEM_W, ITEM_H = 150, 20

-- Swatches ------------------------------------------------------------------------------

-- A square with a white border, like the game's own color swatches.
local function MakeSwatch(parent, size)
    local border = parent:CreateTexture(nil, "ARTWORK")
    border:SetSize(size, size)
    border:SetColorTexture(1, 1, 1)
    local inner = parent:CreateTexture(nil, "ARTWORK", nil, 1)
    inner:SetPoint("TOPLEFT", border, 1, -1)
    inner:SetPoint("BOTTOMRIGHT", border, -1, 1)
    inner:SetColorTexture(0, 0, 0)
    local fill = parent:CreateTexture(nil, "ARTWORK", nil, 2)
    fill:SetPoint("TOPLEFT", border, 2, -2)
    fill:SetPoint("BOTTOMRIGHT", border, -2, 2)
    return border, fill
end

-- The fly-out ---------------------------------------------------------------------------

local function OpenColorWheel(key)
    local c = ns.GetColor(key)
    ColorPickerFrame:SetupColorPickerAndShow({
        r = c.r, g = c.g, b = c.b,
        hasOpacity = false,
        swatchFunc = function()
            local r, g, b = ColorPickerFrame:GetColorRGB()
            ns.SetColor(key, r, g, b, "Custom")
        end,
        cancelFunc = function(prev)
            ns.SetColor(key, prev.r, prev.g, prev.b, c.name)
        end,
    })
end

local function MakeItem(parent, text)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(ITEM_W, ITEM_H)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    b.check = b:CreateTexture(nil, "ARTWORK")
    b.check:SetSize(14, 14)
    b.check:SetPoint("LEFT", 2, 0)
    b.check:SetAtlas("common-icon-checkmark")
    b.label = b:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    b.label:SetPoint("LEFT", 44, 0)
    b.label:SetText(text)
    return b
end

local function CreateFlyout()
    local f = CreateFrame("Frame", "MyPlatesColorFlyout", UIParent, "BackdropTemplate")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6)
    f:Hide()
    tinsert(UISpecialFrames, f:GetName())   -- Escape closes it

    f.items = {}
    local y = -8
    for _, p in ipairs(ns.PALETTE) do
        local item = MakeItem(f, p.name)
        item:SetPoint("TOPLEFT", 8, y)
        local border, fill = MakeSwatch(item, 14)
        border:SetPoint("LEFT", 22, 0)
        fill:SetColorTexture(p.r, p.g, p.b)
        item:SetScript("OnClick", function()
            ns.SetColor(f.key, p.r, p.g, p.b, p.name)
            f:Hide()
        end)
        item.color = p
        f.items[#f.items + 1] = item
        y = y - ITEM_H
    end

    local sep = f:CreateTexture(nil, "ARTWORK")
    sep:SetColorTexture(1, 1, 1, 0.2)
    sep:SetSize(ITEM_W, 1)
    sep:SetPoint("TOPLEFT", 8, y - 4)
    y = y - 9

    f.wheel = MakeItem(f, "Color wheel...")
    f.wheel:SetPoint("TOPLEFT", 8, y)
    f.wheel.check:Hide()
    f.wheel:SetScript("OnClick", function()
        f:Hide()
        OpenColorWheel(f.key)
    end)
    y = y - ITEM_H

    f.reset = MakeItem(f, "Reset to default")
    f.reset:SetPoint("TOPLEFT", 8, y)
    f.reset.check:Hide()
    f.reset:SetScript("OnClick", function()
        ns.ResetColor(f.key)
        f:Hide()
    end)
    y = y - ITEM_H

    f:SetSize(ITEM_W + 16, -y + 8)
    return f
end

local function ToggleFlyout(row)
    flyout = flyout or CreateFlyout()
    if flyout:IsShown() and flyout.key == row.key then
        flyout:Hide()
        return
    end
    flyout.key = row.key
    local c = ns.GetColor(row.key)
    for _, item in ipairs(flyout.items) do
        item.check:SetShown(item.color.name == c.name)
    end
    flyout.reset.label:SetText("Reset to default (" .. ns.CategoryByKey(row.key).default.name .. ")")
    flyout:ClearAllPoints()
    flyout:SetPoint("TOPLEFT", row, "TOPRIGHT", 8, 0)
    flyout:Show()
end

-- The panel -----------------------------------------------------------------------------

function ns.UpdateOptions()
    for key, row in pairs(rows) do
        local c = ns.GetColor(key)
        row.fill:SetColorTexture(c.r, c.g, c.b)
        row.label:SetTextColor(c.r, c.g, c.b)
        row.colorName:SetText(c.name or "Custom")
        row.flatCheck:SetChecked(ns.GetFlatTexture(key))
    end
end

function ns.CreateOptions()
    local panel = CreateFrame("Frame")
    panel.name = ADDON

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Health Bar Colors")

    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetWidth(520)
    sub:SetJustifyH("LEFT")
    sub:SetText("Click a color square to pick a color. Flat texture swaps the shaded bar for a plain, evenly lit one, so the color shows at full brightness. Tapped mobs and class-colored players keep their usual look.")

    local flatHeader = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    flatHeader:SetPoint("TOP", sub, "BOTTOMLEFT", 20 + 400, -8)
    flatHeader:SetText("Flat texture")

    for i, cat in ipairs(ns.CATEGORIES) do
        local row = CreateFrame("Frame", nil, panel)
        row:SetSize(430, ROW_H)
        row:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 20, -24 - (i - 1) * ROW_H)
        row.key = cat.key

        row.label = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        row.label:SetPoint("LEFT", 0, 0)
        row.label:SetText(cat.label)

        local button = CreateFrame("Button", nil, row)
        button:SetSize(SWATCH + 4, SWATCH + 4)
        button:SetPoint("LEFT", 320, 0)
        local border, fill = MakeSwatch(button, SWATCH)
        border:SetPoint("CENTER")
        row.fill = fill
        row.swatchButton = button
        button:SetScript("OnClick", function() ToggleFlyout(row) end)
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(cat.label)
            GameTooltip:AddLine("Click to choose a color.", 1, 1, 1)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", GameTooltip_Hide)

        -- The color's name, so it never has to be judged by eye.
        row.colorName = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.colorName:SetPoint("RIGHT", button, "LEFT", -8, 0)
        row.colorName:SetTextColor(0.8, 0.8, 0.8)

        row.flatCheck = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        row.flatCheck:SetSize(26, 26)
        row.flatCheck:SetPoint("CENTER", row, "LEFT", 400, 0)
        row.flatCheck:SetScript("OnClick", function(self) ns.SetFlatTexture(cat.key, self:GetChecked()) end)
        row.flatCheck:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Flat texture: " .. cat.label)
            GameTooltip:AddLine("Plain, evenly lit health bar instead of the shaded one.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        row.flatCheck:SetScript("OnLeave", GameTooltip_Hide)

        rows[cat.key] = row
    end

    panel:SetScript("OnShow", ns.UpdateOptions)
    panel:SetScript("OnHide", function()
        if flyout then flyout:Hide() end
    end)

    category = Settings.RegisterCanvasLayoutCategory(panel, ADDON)
    Settings.RegisterAddOnCategory(category)
    ns.UpdateOptions()
end

function ns.OpenOptions()
    if category then
        Settings.OpenToCategory(category:GetID())
    end
end

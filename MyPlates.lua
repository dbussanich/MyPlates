-- MyPlates: recolors the health bars of the default nameplates.
--
-- Only the bar color changes. Blizzard still builds, textures and styles the
-- nameplates; MyPlates watches each health bar's SetStatusBarColor and, right after
-- Blizzard sets a reaction color, puts the user's color for that reaction on top.
-- Colors Blizzard uses for something other than reaction are left alone:
-- tapped (gray) mobs and class-colored players.
local ADDON, ns = ...

local issecret = issecretvalue or function() return false end

local hookedBars = {}   -- health bar -> its nameplate unit frame
local applying = false  -- set while MyPlates itself recolors, so the hook doesn't recurse
local texturing = false -- the same, for the bar texture
local originalTexture = {} -- health bar -> the texture Blizzard gave it (atlas name, path or file ID)
local barKey = {}          -- health bar -> the category it was last drawn as (nil: left as Blizzard drew it)

-- A plain, evenly lit texture: with no shading, every color shows at full brightness.
local FLAT_TEXTURE = "Interface\\Buttons\\WHITE8X8"

-- Saved settings --------------------------------------------------------------------

local function CopyColor(c)
    return { r = c.r, g = c.g, b = c.b, name = c.name }
end

function ns.GetColor(key)
    return MyPlatesDB.colors[key]
end

function ns.SetColor(key, r, g, b, name)
    MyPlatesDB.colors[key] = { r = r, g = g, b = b, name = name }
    ns.RefreshAll()
end

function ns.ResetColor(key)
    MyPlatesDB.colors[key] = CopyColor(ns.CategoryByKey(key).default)
    ns.RefreshAll()
end

-- The flat texture is set per category.
function ns.GetFlatTexture(key)
    return MyPlatesDB.flat[key] == true
end

function ns.SetFlatTexture(key, on)
    MyPlatesDB.flat[key] = on and true or false
    ns.RefreshAll()
end

local function InitDB()
    MyPlatesDB = MyPlatesDB or {}
    MyPlatesDB.colors = MyPlatesDB.colors or {}
    for _, c in ipairs(ns.CATEGORIES) do
        local saved = MyPlatesDB.colors[c.key]
        if type(saved) ~= "table" or not (saved.r and saved.g and saved.b) then
            MyPlatesDB.colors[c.key] = CopyColor(c.default)
        end
    end
    MyPlatesDB.flat = MyPlatesDB.flat or {}
    -- Test builds had one flat-texture setting for every type: carry it over.
    if MyPlatesDB.flatTexture ~= nil then
        for _, c in ipairs(ns.CATEGORIES) do MyPlatesDB.flat[c.key] = MyPlatesDB.flatTexture end
        MyPlatesDB.flatTexture = nil
    end
end

-- Deciding a unit's category ----------------------------------------------------------

local function Near(a, b)
    return math.abs(a - b) < 0.02
end

-- True when Blizzard painted the bar in the unit's class color (players, when the
-- class-color nameplate options are on). Those stay as they are.
local function IsClassColored(unit, r, g, b)
    if r == nil or issecret(r) or issecret(g) or issecret(b) then return nil end
    local _, class = UnitClass(unit)
    if not class or issecret(class) then return false end
    local cc = (C_ClassColor and C_ClassColor.GetClassColor(class)) or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
    return cc ~= nil and Near(r, cc.r) and Near(g, cc.g) and Near(b, cc.b)
end

-- True when the unit has you on its threat list, i.e. it is in combat with you.
local function FightingPlayer(unit)
    local status = UnitThreatSituation("player", unit)
    if issecret(status) then return false end
    return status ~= nil
end

-- Returns "enemy", "neutral", "friendly", or nil to leave the bar as Blizzard drew it.
-- Enemies and neutrals in combat with you return "combat".
local function Category(unit, r, g, b)
    if not unit or not UnitExists(unit) or UnitIsUnit(unit, "player") then return nil end

    local tapped = UnitIsTapDenied(unit)
    if issecret(tapped) or tapped then return nil end

    local isPlayer = UnitIsPlayer(unit)
    if issecret(isPlayer) then return nil end
    if isPlayer then
        local classColored = IsClassColored(unit, r, g, b)
        if classColored ~= false then return nil end   -- class colored, or can't tell
    end

    local reaction = UnitReaction(unit, "player")
    local key
    if reaction ~= nil and not issecret(reaction) then
        key = (reaction <= 3 and "enemy") or (reaction == 4 and "neutral") or "friendly"
    else
        -- No reaction (some players): fall back to whether we can attack it.
        local canAttack = UnitCanAttack("player", unit)
        if issecret(canAttack) then return nil end
        key = canAttack and "enemy" or "friendly"
    end
    if key ~= "friendly" and FightingPlayer(unit) then return "combat" end
    return key
end

-- Texture -----------------------------------------------------------------------------

local function CurrentTexture(bar)
    local tex = bar:GetStatusBarTexture()
    if not tex then return nil end
    local atlas = tex.GetAtlas and tex:GetAtlas()
    if atlas and atlas ~= "" then return atlas end
    return tex:GetTexture()
end

-- Puts the flat texture on the bar when its category wants it, or gives the bar
-- back the texture Blizzard chose.
local function ApplyTexture(bar, key)
    local flat = key ~= nil and MyPlatesDB.flat[key] == true
    local wanted
    if flat then
        if originalTexture[bar] == nil then originalTexture[bar] = CurrentTexture(bar) end
        wanted = FLAT_TEXTURE
    else
        wanted = originalTexture[bar]
        if wanted == nil then return end   -- never changed, nothing to restore
    end
    if CurrentTexture(bar) == wanted then return end
    texturing = true
    bar:SetStatusBarTexture(wanted)
    texturing = false
    if not flat then originalTexture[bar] = nil end
end

-- Coloring ------------------------------------------------------------------------------

local function Recolor(bar, unitFrame, r, g, b)
    if applying or not unitFrame or unitFrame:IsForbidden() then return end
    local key = Category(unitFrame.unit, r, g, b)
    barKey[bar] = key
    applying = true
    ApplyTexture(bar, key)
    if key then
        local c = MyPlatesDB.colors[key]
        bar:SetStatusBarColor(c.r, c.g, c.b)
    end
    applying = false
end

local function HealthBarOf(unitFrame)
    return unitFrame.healthBar or (unitFrame.HealthBarsContainer and unitFrame.HealthBarsContainer.healthBar)
end

local function HookPlate(plate)
    if not plate or plate:IsForbidden() then return end
    local unitFrame = plate.UnitFrame
    if not unitFrame or unitFrame:IsForbidden() then return end
    local bar = HealthBarOf(unitFrame)
    if not bar then return end
    if not hookedBars[bar] then
        hookedBars[bar] = unitFrame
        hooksecurefunc(bar, "SetStatusBarColor", function(self, r, g, b)
            Recolor(self, hookedBars[self], r, g, b)
        end)
        -- When Blizzard restyles the bar, remember its texture and put the flat one back.
        hooksecurefunc(bar, "SetStatusBarTexture", function(self, texture)
            if texturing then return end
            originalTexture[self] = texture
            local key = barKey[self]
            if key and MyPlatesDB.flat[key] then
                ApplyTexture(self, key)
                local c = MyPlatesDB.colors[key]
                applying = true
                self:SetStatusBarColor(c.r, c.g, c.b)
                applying = false
            end
        end)
    end
    -- Blizzard caches the last color it set and won't set it again, so color now.
    local r, g, b = bar:GetStatusBarColor()
    Recolor(bar, unitFrame, r, g, b)
end

-- Recolor every nameplate on screen, e.g. after a setting changes.
function ns.RefreshAll()
    if ns.UpdateOptions then ns.UpdateOptions() end
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        HookPlate(plate)
    end
end

-- Events ---------------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
-- Blizzard doesn't recolor the bar when a mob starts or stops fighting you, so do it here.
events:RegisterEvent("UNIT_THREAT_LIST_UPDATE")
events:RegisterEvent("UNIT_THREAT_SITUATION_UPDATE")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON then
            InitDB()
            ns.CreateOptions()
            events:UnregisterEvent("ADDON_LOADED")
        end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        local plate = C_NamePlate.GetNamePlateForUnit(arg1)
        HookPlate(plate)
        -- Blizzard may finish setting the plate up after this event, so check again next frame.
        C_Timer.After(0, function() HookPlate(plate) end)
    elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED" then
        ns.RefreshAll()
    elseif arg1 and not issecret(arg1) and arg1:find("^nameplate") then
        HookPlate(C_NamePlate.GetNamePlateForUnit(arg1))
    end
end)

-- Slash command ---------------------------------------------------------------------------

local function Print(msg)
    print("|cff4fa3ffMyPlates|r: " .. msg)
end

SLASH_MYPLATES1 = "/myplates"
SlashCmdList.MYPLATES = function(msg)
    local cat, color = strsplit(" ", strtrim(msg or ""):lower(), 2)
    if cat == "" then
        ns.OpenOptions()
        return
    end
    local aliases = { combat = "combat", enemies = "enemy", enemy = "enemy", neutral = "neutral", friendly = "friendly", friends = "friendly" }
    if cat == "flat" or cat == "texture" then
        -- /myplates flat [type] [on|off]: no type means every type; no on/off toggles.
        local a, b = strsplit(" ", color and strtrim(color) or "", 2)
        local key = aliases[a]
        local state = key and b or a
        local keys = {}
        if key then keys[1] = key else for _, c in ipairs(ns.CATEGORIES) do keys[#keys + 1] = c.key end end
        local on
        if state == "on" then on = true elseif state == "off" then on = false
        else on = not ns.GetFlatTexture(keys[1]) end
        for _, k in ipairs(keys) do ns.SetFlatTexture(k, on) end
        Print("Flat texture " .. (on and "on" or "off") .. " for " .. (key and ns.CategoryByKey(key).label or "every type") .. ".")
        return
    end
    local key = aliases[cat]
    if not key then
        Print("/myplates opens the options. Or: /myplates <enemy|combat|neutral|friendly> <color|default>, /myplates flat [type] <on|off>")
        return
    end
    color = color and strtrim(color)
    if color == "default" or color == "reset" then
        ns.ResetColor(key)
        Print(ns.CategoryByKey(key).label .. " reset to " .. ns.GetColor(key).name .. ".")
        return
    end
    local p = ns.PaletteByName(color)
    if not p then
        local names = {}
        for _, q in ipairs(ns.PALETTE) do names[#names + 1] = q.name:lower() end
        Print("Colors: " .. table.concat(names, ", ") .. ", default.")
        return
    end
    ns.SetColor(key, p.r, p.g, p.b, p.name)
    Print(ns.CategoryByKey(key).label .. " set to " .. p.name .. ".")
end

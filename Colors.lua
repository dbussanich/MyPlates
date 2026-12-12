-- Color data shared by the nameplate code and the options panel.
local _, ns = ...

-- The nameplate types MyPlates recolors, in the order the options panel shows them.
-- Defaults are the colors the default nameplates use for each reaction.
-- "combat" is any enemy or neutral unit that has you on its threat list.
ns.CATEGORIES = {
    { key = "enemy",    label = "Enemies",  default = { r = 1, g = 0, b = 0, name = "Red" } },
    { key = "combat",   label = "Enemies in combat with you", default = { r = 1, g = 0, b = 0, name = "Red" } },
    { key = "neutral",  label = "Neutral",  default = { r = 1, g = 1, b = 0, name = "Yellow" } },
    { key = "friendly", label = "Friendly", default = { r = 0, g = 1, b = 0, name = "Green" } },
}

-- Named colors offered as one-click buttons. Every button carries its name as text,
-- so the choice never depends on telling colors apart.
ns.PALETTE = {
    { name = "Red",     r = 1.00, g = 0.00, b = 0.00 },
    { name = "Orange",  r = 1.00, g = 0.50, b = 0.00 },
    { name = "Yellow",  r = 1.00, g = 1.00, b = 0.00 },
    { name = "Green",   r = 0.00, g = 1.00, b = 0.00 },
    { name = "Cyan",    r = 0.00, g = 1.00, b = 1.00 },
    { name = "Blue",    r = 0.00, g = 0.44, b = 1.00 },
    { name = "Bright Blue", r = 0.20, g = 0.60, b = 1.00 },
    { name = "Sky Blue",    r = 0.33, g = 0.73, b = 1.00 },
    { name = "Purple",  r = 0.60, g = 0.20, b = 1.00 },
    { name = "Magenta", r = 1.00, g = 0.00, b = 1.00 },
    { name = "White",   r = 1.00, g = 1.00, b = 1.00 },
    { name = "Gray",    r = 0.50, g = 0.50, b = 0.50 },
}

function ns.CategoryByKey(key)
    for _, c in ipairs(ns.CATEGORIES) do
        if c.key == key then return c end
    end
end

function ns.PaletteByName(name)
    name = name and name:lower()
    for _, p in ipairs(ns.PALETTE) do
        if p.name:lower() == name then return p end
    end
end

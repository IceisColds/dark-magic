-- Equipped appearance facts from Weapons.txt, Armor.txt, and Misc.txt.
--
-- Weapons.txt names the graphic column alternateGfx. Armor.txt and Misc.txt
-- name the same fact alternategfx. Component 5 is the right-hand layer.

local records = require("engine.records/v1")

local M = {}

local component_tokens = {
    "HD", "TR", "LG", "RA", "LA", "RH", "LH", "SH",
    "S1", "S2", "S3", "S4", "S5", "S6", "S7", "S8",
}

function M.field(row, ...)
    for index = 1, select("#", ...) do
        local value = row[select(index, ...)]
        if value and value ~= "" then
            return value
        end
    end
    return ""
end

local function component_token(component)
    component = string.upper(component or "")
    for _, token in ipairs(component_tokens) do
        if component == token then
            return token
        end
    end
    local index = tonumber(component)
    return index and component_tokens[math.floor(index) + 1] or nil
end

function M.composite(component, appearance)
    appearance = string.upper(appearance or "")
    if appearance == "" then
        return ""
    end
    local token = component_token(component)
    return token and token .. "=" .. appearance or ""
end

local function asset(name)
    if not name or name == "" then
        return ""
    end
    return "data/global/items/" .. name .. ".dc6"
end

local armor_class = { ["0"] = "LIT", ["1"] = "MED", ["2"] = "HVY" }
local body_column = { TR = "Torso", LG = "Legs", RA = "rArm", LA = "lArm" }

function M.armor_composite(row)
    local token = component_token(M.field(row, "component"))
    local column = token and body_column[token]
    if not column then
        return M.composite(M.field(row, "component"), M.field(row, "alternategfx", "alternateGfx"))
    end
    local class = armor_class[M.field(row, column, string.lower(column))]
    return class and (token .. "=" .. class) or ""
end

local function rows(path)
    local ok, loaded = pcall(records.load, path)
    if not ok or type(loaded) ~= "table" then
        return {}
    end
    return loaded
end

function M.for_code(code)
    local empty = {
        inventory_dc6 = "",
        world_dc6 = "",
        world_animated = false,
        composite = "",
        weapon_class = "",
    }
    if not code or code == "" then
        return empty
    end
    for _, path in ipairs({
        "data/global/excel/weapons.txt",
        "data/global/excel/armor.txt",
        "data/global/excel/misc.txt",
    }) do
        for _, row in ipairs(rows(path)) do
            if row.code == code then
                local weapon = path:find("weapons", 1, true) ~= nil
                local armor = path:find("armor", 1, true) ~= nil
                return {
                    inventory_dc6 = asset(M.field(row, "invfile")),
                    world_dc6 = asset(M.field(row, "flippyfile")),
                    world_animated = true,
                    composite = weapon and M.composite(
                        M.field(row, "component"),
                        M.field(row, "alternategfx", "alternateGfx")
                    ) or (armor and M.armor_composite(row) or ""),
                    weapon_class = weapon and string.upper(M.field(row, "wclass")) or "",
                }
            end
        end
    end
    return empty
end

return M

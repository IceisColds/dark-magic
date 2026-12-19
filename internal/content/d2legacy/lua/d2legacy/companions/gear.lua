-- Decide where a companion puts an item, then reuse player placement rules.
--
-- Slot names and the inventory rectangle come from the companion layout.
-- engine.steer chooses the first free home. placement.validate is still the
-- gate that writes, so a helper cannot bypass footprint or body-slot checks.

local ecs = require("engine.ecs/v1")
local placement = require("d2legacy.items.placement")
local steer = require("engine.steer/v1")

local M = {}

local legal_slots = {
    head = true,
    neck = true,
    tors = true,
    rarm = true,
    larm = true,
    rrin = true,
    lrin = true,
    belt = true,
    feet = true,
    glov = true,
}

function M.tokens(csv)
    local result = {}
    for token in string.gmatch(csv or "", "[^,]+") do
        if legal_slots[token] then
            result[#result + 1] = token
        end
    end
    return result
end

function M.choose(body_slots, occupied_slots, grid_width, grid_height, item_width, item_height, cells)
    local decided = steer.place(
        M.tokens(body_slots),
        occupied_slots or {},
        grid_width,
        grid_height,
        item_width,
        item_height,
        cells or {}
    )
    if not decided then
        return nil
    end
    if decided.kind == "slot" then
        return {
            container = "equipment",
            slot = decided.slot,
            x = 0,
            y = 0,
            belt_slot = 0,
            weapon_set = 0,
            page = 0,
        }
    end
    return {
        container = "inventory",
        slot = "",
        x = decided.x,
        y = decided.y,
        belt_slot = 0,
        weapon_set = 0,
        page = 0,
    }
end

local function occupied(layout_entity, entities)
    local slots, cells = {}, {}
    for _, entity in ipairs(entities) do
        local item = ecs.get(entity, "d2legacy.item.identity")
        local placed = ecs.get(entity, "d2legacy.item.placement")
        if item and placed and item:get("owner"):id() == layout_entity:id() then
            if placed:get("container") == "equipment" and placed:get("slot") ~= "" then
                slots[#slots + 1] = placed:get("slot")
            elseif placed:get("container") == "inventory" then
                cells[#cells + 1] = {
                    x = placed:get("x"),
                    y = placed:get("y"),
                    width = item:get("width"),
                    height = item:get("height"),
                }
            end
        end
    end
    return slots, cells
end

-- transfer moves one item onto the companion layout when a home exists.
-- Gameplay failure returns false. A placement assertion is treated as "no
-- home" so one bad drop cannot fail the authoritative tick.
function M.transfer(item_entity, layout_entity, entities)
    local layout = ecs.get(layout_entity, "d2legacy.items.layout")
    local item = ecs.get(item_entity, "d2legacy.item.identity")
    local placed = ecs.get(item_entity, "d2legacy.item.placement")
    if not layout or not item or not placed or placed:get("container") ~= "world" then
        return false
    end
    local slots, cells = occupied(layout_entity, entities)
    local destination = M.choose(
        item:get("body_slots"),
        slots,
        layout:get("inventory_width"),
        layout:get("inventory_height"),
        item:get("width"),
        item:get("height"),
        cells
    )
    if not destination then
        return false
    end
    local ok = pcall(placement.validate, layout, item_entity, item, destination, entities, false)
    if not ok then
        return false
    end
    item:set("owner", layout_entity)
    placement.set(placed, destination)
    return true
end

return M

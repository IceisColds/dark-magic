-- Paladin hireling gear, backpack, and skill screen.
--
-- The background is the mercenary inventory panel. Equipment wells use every
-- player body slot, and the backpack grid sits beside that panel because the
-- original merc sheet has no 10 by 4 inventory. Skill rows spend the points
-- the hireling has earned. Revive pays the player's carried gold.

local render = require("engine.render/v1")
local input = require("engine.input/v1")
local scenes = require("engine.scene/v1")
local data = require("engine.data/v1")
local controls = require("d2legacy.ui.controls")
local button = require("d2legacy.ui.button")
local text = require("d2legacy.ui.text")
local item_grid = require("d2legacy.ui.item_grid")
local item_slots = require("d2legacy.ui.item_slots")
local hireling_items = require("d2legacy.companions.items_api")
local skills = require("d2legacy.companions.skills")

local manifest = assert(data.load_manifest("manifests/presentation.v1.json", "d2legacy.presentation/v1"))
local screen = manifest.screens.hireling

-- NpcInv only paints wells for the original mercenary slots. The other body
-- slots still accept gear, so they sit in a row under the panel.
local extra_slots = { "neck", "glov", "belt", "feet", "rrin", "lrin" }

local function number(record, key)
    return assert(tonumber(record[key]), "Inventory.txt field is not numeric: " .. key)
end

local function hireling_record()
    local records = require("engine.records/v1")
    local wanted = screen.item_slots.record_class
    for _, row in ipairs(assert(records.load(screen.item_slots.records))) do
        if row.class == wanted then
            return row
        end
    end
    error("Inventory.txt has no " .. wanted .. " record")
end

local function slot_geometry(record, height)
    -- Inventory.txt stores screen coordinates for the record's own panel
    -- origin. Shift them when this overlay places NpcInv somewhere else.
    local origin_x = screen.x - number(record, "invLeft")
    local origin_y = screen.y - number(record, "invTop")
    local geometry = {}
    for _, slot in ipairs(screen.item_slots.slots) do
        geometry[slot.body_loc] = {
            x = number(record, slot.prefix .. "Left") + origin_x,
            y = number(record, slot.prefix .. "Top") + origin_y,
            width = number(record, slot.prefix .. "Width"),
            height = number(record, slot.prefix .. "Height"),
        }
    end
    for index, slot in ipairs(extra_slots) do
        geometry[slot] = {
            x = screen.x + 16 + (index - 1) * 48,
            y = screen.y + height + 8,
            width = 40,
            height = 40,
        }
    end
    return geometry
end

return {
    blocks_update_below = true,

    enter = function(self)
        self.root = render.create("modal")
        self.controls = controls.new()
        if not render.assets_available() then
            return
        end

        local palette = manifest.palettes[screen.palette or "sky"]
        self.panel = render.create("modal", self.root)
        local width, height = self.panel:set_dc6_combined(screen.sheet, palette, 0, 0)
        self.panel:set_position(screen.x + width / 2, screen.y + height / 2)

        local geometry = slot_geometry(hireling_record(), height)
        self.item_slots = item_slots.create(self.root, self.controls, {
            items = hireling_items,
            container = "equipment",
            slots = geometry,
            palette = manifest.palettes.units,
        })
        self.item_grid = item_grid.create(self.root, self.controls, {
            items = hireling_items,
            container = "inventory",
            columns = 10,
            rows = 4,
            left = screen.x + width + 16,
            top = screen.y + 348,
            cell_width = 29,
            cell_height = 29,
            palette = manifest.palettes.units,
        })

        self.status = text.create(self.root, "disabled", "Paladin hireling", screen.x + 16, screen.y + 8, width - 32)
        -- buysellbtn art is about 28 pixels wide. A label drawn on that button
        -- is clipped, and stacking every page beside the panel covered the pack.
        local page_name = { "Combat", "Offensive", "Defensive" }
        local tree_left = screen.x + width + 16
        local tree_top = screen.y + 52
        local column_width = 124
        local row_height = 46
        self.skill_buttons = {}
        local function show_page(page)
            self.skill_page = page
            for _, entry in ipairs(self.skill_buttons) do
                self.controls:set_visible(entry.id, entry.page == page)
                entry.label:set_visible(entry.page == page)
            end
        end
        for page = 1, 3 do
            local tab_id = "skill-page-" .. page
            button.create(self.root, self.controls, tab_id, {
                sheet = "data/global/ui/PANEL/buysellbtn.DC6",
                palette = "sky",
                up_frame = 10,
                down_frame = 11,
                x = tree_left + (page - 1) * column_width,
                y = screen.y + 16,
                width = 28,
                height = 20,
                label = page_name[page],
            }, page_name[page], {
                layer = "modal",
                show_label = false,
                on_activate = function()
                    show_page(page)
                end,
            })
            text.create(
                self.root,
                "disabled",
                page_name[page],
                tree_left + (page - 1) * column_width + 48,
                screen.y + 18,
                88
            )
        end
        for _, skill in ipairs(skills.tree()) do
            local page = skill.page
            if page >= 1 and page <= 3 then
                local column = math.max(skill.column or 1, 1)
                local row = math.max(skill.row or 1, 1)
                local skill_id = skill.id
                local button_id = "skill-" .. skill_id
                local x = tree_left + (column - 1) * column_width
                local y = tree_top + (row - 1) * row_height
                button.create(self.root, self.controls, button_id, {
                    sheet = "data/global/ui/PANEL/buysellbtn.DC6",
                    palette = "sky",
                    up_frame = 10,
                    down_frame = 11,
                    x = x,
                    y = y,
                    width = 28,
                    height = 20,
                    label = skill.name,
                }, skill.name, {
                    layer = "modal",
                    show_label = false,
                    on_activate = function()
                        hireling_items.allocate(skill_id)
                    end,
                })
                local label = text.create(
                    self.root,
                    "disabled",
                    skill.name,
                    x + column_width / 2,
                    y + 22,
                    column_width - 8,
                    "center"
                )
                self.skill_buttons[#self.skill_buttons + 1] = {
                    id = button_id,
                    page = page,
                    label = label,
                }
            end
        end
        show_page(1)
        button.create(
            self.root,
            self.controls,
            "revive",
            {
                sheet = "data/global/ui/PANEL/buysellbtn.DC6",
                palette = "sky",
                up_frame = 10,
                down_frame = 11,
                x = screen.x + 180,
                y = screen.y + height - 48,
                width = 32,
                height = 32,
                label = "Revive",
            },
            "Revive",
            {
                layer = "modal",
                show_label = true,
                on_activate = function()
                    hireling_items.revive()
                end,
            }
        )
        button.create(
            self.root,
            self.controls,
            "close",
            {
                sheet = "data/global/ui/PANEL/buysellbtn.DC6",
                palette = "sky",
                up_frame = 10,
                down_frame = 11,
                x = screen.x + screen.close.x,
                y = screen.y + height - screen.close.bottom_inset - 32,
                width = 32,
                height = 32,
                label = "Close",
            },
            "Close",
            {
                layer = "modal",
                show_label = false,
                on_activate = function()
                    scenes.toggle_overlay("hireling", "left")
                end,
            }
        )
    end,

    update = function(self)
        if self.item_grid then
            item_grid.update(self.item_grid)
        end
        if self.item_slots then
            item_slots.update(self.item_slots)
        end
        local _, sheet = hireling_items.durable_id()
        if self.status and sheet then
            local state = sheet:get("alive") and "alive" or "dead"
            text.set(
                self.status,
                "disabled",
                string.format("%s  Lv %d  %s", sheet:get("name"), sheet:get("level"), state),
                240
            )
        end
        self.controls:update()
        if input.pressed("cancel") or input.pressed("hireling") then
            scenes.pop()
        end
    end,
}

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

local body_slots = { "head", "neck", "tors", "rarm", "larm", "glov", "belt", "feet", "rrin", "lrin" }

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

        local geometry = {}
        for index, slot in ipairs(body_slots) do
            local column = (index - 1) % 2
            local row = math.floor((index - 1) / 2)
            geometry[slot] = {
                x = screen.x + 24 + column * 70,
                y = screen.y + 36 + row * 48,
                width = 56,
                height = 42,
            }
        end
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
            top = screen.y + 48,
            cell_width = 29,
            cell_height = 29,
            palette = manifest.palettes.units,
        })

        self.status = text.create(self.root, "disabled", "Paladin hireling", screen.x + 16, screen.y + 8, width - 32)
        local page_name = { "Combat", "Offensive auras", "Defensive auras" }
        local shown = { 0, 0, 0 }
        for _, skill in ipairs(skills.tree()) do
            local page = skill.page
            if page >= 1 and page <= 3 then
                shown[page] = shown[page] + 1
                local skill_id = skill.id
                local label = skill.name
                button.create(self.root, self.controls, "skill-" .. skill_id, {
                    sheet = "data/global/ui/PANEL/buysellbtn.DC6",
                    palette = "sky",
                    up_frame = 10,
                    down_frame = 11,
                    x = screen.x + width + 8 + (page - 1) * 150,
                    y = screen.y + 36 + shown[page] * 22,
                    width = 28,
                    height = 20,
                    label = label,
                }, label, {
                    layer = "modal",
                    show_label = true,
                    on_activate = function()
                        hireling_items.allocate(skill_id)
                    end,
                })
                if shown[page] == 1 then
                    text.create(
                        self.root,
                        "disabled",
                        page_name[page],
                        screen.x + width + 8 + (page - 1) * 150,
                        screen.y + 16,
                        140
                    )
                end
            end
        end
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

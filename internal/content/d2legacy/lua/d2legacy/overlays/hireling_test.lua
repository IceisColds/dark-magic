local test = require("d2legacy.tests/v1")

local function node()
    return {
        set_dc6_combined = function()
            return 320, 432
        end,
        set_position = function() end,
    }
end

local function mercenary_slots_use_the_hireling_inventory_wells()
    local captured
    test.mock_module("engine.render/v1", {
        assets_available = function()
            return true
        end,
        create = function()
            return node()
        end,
    }, { "assets_available", "create" })
    test.mock_module("engine.input/v1", {}, {})
    test.mock_module("engine.scene/v1", {}, {})
    test.mock_module("engine.records/v1", {
        load = function(path)
            test.assert(path == "data/global/excel/Inventory.txt")
            return {
                {
                    class = "Hireling",
                    invLeft = "80",
                    invTop = "64",
                    headLeft = "140",
                    headTop = "80",
                    headWidth = "56",
                    headHeight = "56",
                    torsoLeft = "132",
                    torsoTop = "150",
                    torsoWidth = "56",
                    torsoHeight = "84",
                    rArmLeft = "90",
                    rArmTop = "140",
                    rArmWidth = "56",
                    rArmHeight = "112",
                    lArmLeft = "200",
                    lArmTop = "140",
                    lArmWidth = "56",
                    lArmHeight = "112",
                },
            }
        end,
    }, { "load" })
    test.mock_module("d2legacy.ui.controls", {
        new = function()
            return {
                update = function() end,
                set_visible = function() end,
            }
        end,
    }, { "new" })
    test.mock_module("d2legacy.ui.button", {
        create = function() end,
    }, { "create" })
    test.mock_module("d2legacy.ui.text", {
        create = function()
            return { set_visible = function() end }
        end,
        set = function() end,
    }, { "create", "set" })
    test.mock_module("d2legacy.ui.item_grid", {
        create = function()
            return {}
        end,
        update = function() end,
    }, { "create", "update" })
    test.mock_module("d2legacy.ui.item_slots", {
        create = function(_, _, definition)
            captured = definition.slots
            return {}
        end,
        update = function() end,
    }, { "create", "update" })
    test.mock_module("d2legacy.companions.skills", {
        tree = function()
            return {}
        end,
    }, { "tree" })
    test.mock_module("d2legacy.companions.items_api", {}, {})
    test.unload_module("d2legacy.overlays.hireling")
    local overlay = require("d2legacy.overlays.hireling")
    overlay.enter({})
    test.expect(captured.rarm.x):equals(90)
    test.expect(captured.rarm.y):equals(140)
    test.expect(captured.rarm.width):equals(56)
    test.expect(captured.rarm.height):equals(112)
    test.expect(captured.larm.x):equals(200)
    test.expect(captured.head.x):equals(140)
    test.expect(captured.tors.x):equals(132)
end

local function skill_tree_keeps_names_readable_and_clear_of_the_backpack()
    local buttons = {}
    local labels = {}
    local grid
    test.mock_module("engine.render/v1", {
        assets_available = function()
            return true
        end,
        create = function()
            return node()
        end,
    }, { "assets_available", "create" })
    test.mock_module("engine.input/v1", {}, {})
    test.mock_module("engine.scene/v1", {}, {})
    test.mock_module("engine.records/v1", {
        load = function()
            return {
                {
                    class = "Hireling",
                    invLeft = "80",
                    invTop = "64",
                    headLeft = "140",
                    headTop = "80",
                    headWidth = "56",
                    headHeight = "56",
                    torsoLeft = "132",
                    torsoTop = "150",
                    torsoWidth = "56",
                    torsoHeight = "84",
                    rArmLeft = "90",
                    rArmTop = "140",
                    rArmWidth = "56",
                    rArmHeight = "112",
                    lArmLeft = "200",
                    lArmTop = "140",
                    lArmWidth = "56",
                    lArmHeight = "112",
                },
            }
        end,
    }, { "load" })
    test.mock_module("d2legacy.ui.controls", {
        new = function()
            return {
                update = function() end,
                set_visible = function() end,
            }
        end,
    }, { "new" })
    test.mock_module("d2legacy.ui.button", {
        create = function(_, _, id, definition, label, options)
            buttons[#buttons + 1] = {
                id = id,
                x = definition.x,
                y = definition.y,
                width = definition.width,
                label = label,
                show_label = options and options.show_label,
            }
        end,
    }, { "create" })
    test.mock_module("d2legacy.ui.text", {
        create = function(_, _, value, x, y, width)
            local label = { value = value, x = x, y = y, width = width, visible = true }
            labels[#labels + 1] = label
            return {
                set_visible = function(_, visible)
                    label.visible = visible
                end,
            }
        end,
        set = function() end,
    }, { "create", "set" })
    test.mock_module("d2legacy.ui.item_grid", {
        create = function(_, _, definition)
            grid = definition
            return {}
        end,
        update = function() end,
    }, { "create", "update" })
    test.mock_module("d2legacy.ui.item_slots", {
        create = function()
            return {}
        end,
        update = function() end,
    }, { "create", "update" })
    test.mock_module("d2legacy.companions.skills", {
        tree = function()
            return {
                { id = 96, name = "Sacrifice", page = 1, row = 1, column = 1 },
                { id = 97, name = "Smite", page = 1, row = 1, column = 2 },
                { id = 98, name = "Might", page = 2, row = 1, column = 1 },
            }
        end,
    }, { "tree" })
    test.mock_module("d2legacy.companions.items_api", {}, {})
    test.unload_module("d2legacy.overlays.hireling")
    local overlay = require("d2legacy.overlays.hireling")
    overlay.enter({})

    local sacrifice, smite
    for _, label in ipairs(labels) do
        if label.value == "Sacrifice" then
            sacrifice = label
        elseif label.value == "Smite" then
            smite = label
        end
    end
    test.expect(sacrifice ~= nil and sacrifice.width >= 96):equals(true)
    test.expect(smite ~= nil and smite.x > sacrifice.x):equals(true)
    test.expect(smite.y):equals(sacrifice.y)

    local might
    for _, label in ipairs(labels) do
        if label.value == "Might" then
            might = label
        end
    end
    test.expect(might ~= nil and might.visible):equals(false)

    local crushed = false
    for _, button in ipairs(buttons) do
        if button.show_label and button.label == "Sacrifice" then
            crushed = true
        end
    end
    test.expect(crushed):equals(false)
    test.expect(grid.top > sacrifice.y):equals(true)
    test.expect(grid.left < sacrifice.x):equals(true)
end

return test.suite({
    profile = "module",
    tier = "fast",
    cases = {
        test.case("mercenary_slots_use_the_hireling_inventory_wells", {
            { run = mercenary_slots_use_the_hireling_inventory_wells },
        }),
        test.case("skill_tree_keeps_names_readable_and_clear_of_the_backpack", {
            { run = skill_tree_keeps_names_readable_and_clear_of_the_backpack },
        }),
    },
})

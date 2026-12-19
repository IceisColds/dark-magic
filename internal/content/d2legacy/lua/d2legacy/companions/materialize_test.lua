local test = require("d2legacy.tests/v1")

local function restored_short_sword_rebuilds_the_right_hand_composite()
    test.mock_module("engine.ecs/v1", {}, {})
    test.mock_module("engine.records/v1", {
        load = function(path)
            if path == "data/global/excel/weapons.txt" then
                return {
                    {
                        code = "ssd",
                        invfile = "invssd",
                        flippyfile = "flpssd",
                        component = "5",
                        alternateGfx = "ssd",
                        wclass = "1hs",
                    },
                }
            end
            return {}
        end,
    }, { "load" })
    test.unload_module("d2legacy.items.appearance")
    test.unload_module("d2legacy.companions.materialize")
    local materialize = require("d2legacy.companions.materialize")
    local components = materialize.item("layout", {
        id = "sword",
        code = "ssd",
        container = "equipment",
        slot = "rarm",
        width = 1,
        height = 3,
    })
    local presentation = components["d2legacy.item.presentation"]
    test.expect(presentation ~= nil):equals(true)
    test.expect(presentation.composite):equals("RH=SSD")
    test.expect(presentation.weapon_class):equals("1HS")
    test.expect(presentation.inventory_dc6):equals("data/global/items/invssd.dc6")
end

return test.suite({
    profile = "module",
    tier = "fast",
    cases = {
        test.case("restored_short_sword_rebuilds_the_right_hand_composite", {
            { run = restored_short_sword_rebuilds_the_right_hand_composite },
        }),
    },
})

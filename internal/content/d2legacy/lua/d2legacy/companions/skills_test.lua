local test = require("d2legacy.tests/v1")
local fixture = require("d2legacy.companions.skill_fixture")

return test.suite({
    name = "hireling skills",
    profile = "module",
    tier = "fast",
    records = fixture.records,
    cases = {
        test.case("each_skill_keeps_its_hireling_icon", function(t)
            t:run(function()
                local skills = require("d2legacy.companions.skills")
                local sacrifice = skills.skill(96)
                test.expect(sacrifice.icon):equals(26)
                test.expect(sacrifice.sheet):equals("data/global/ui/SPELLS/PaSkillicon.DC6")
            end)
        end),
        test.case("the_loaded_tree_has_all_three_paladin_tabs", function(t)
            t:run(function()
                local skills = require("d2legacy.companions.skills")
                local counts = { 0, 0, 0 }
                for _, skill in ipairs(skills.tree()) do
                    counts[skill.page] = (counts[skill.page] or 0) + 1
                end
                test.expect(counts[1]):equals(10)
                test.expect(counts[2]):equals(10)
                test.expect(counts[3]):equals(10)
            end)
        end),
        test.case("prerequisites_level_and_the_hard_point_cap_gate_spending", function(t)
            t:run(function()
                local skills = require("d2legacy.companions.skills")
                test.expect(skills.can_allocate(1, {}, 96)):is_true()
                test.expect(skills.can_allocate(1, {}, 106)):is_false()
                test.expect(skills.can_allocate(12, {}, 106)):is_false()
                test.expect(skills.can_allocate(12, { [96] = 1 }, 106)):is_true()
                test.expect(skills.can_allocate(1, { [96] = 1 }, 96)):is_false()
                test.expect(skills.can_allocate(40, { [96] = 20 }, 96)):is_false()
                test.expect(skills.unspent(1, {})):equals(1)
                test.expect(skills.mana_cost(skills.skill(106), 2)):equals(5)
            end)
        end),
        test.case("the_highest_offensive_aura_and_attack_are_chosen", function(t)
            t:run(function()
                local skills = require("d2legacy.companions.skills")
                local levels = { [98] = 1, [102] = 3, [96] = 2, [106] = 4, [99] = 2 }
                local aura, aura_level = skills.offensive_aura(levels, 0)
                test.expect(aura.id):equals(102)
                test.expect(aura_level):equals(3)
                local selected = skills.offensive_aura(levels, 98)
                test.expect(selected.id):equals(98)
                local attack, attack_level = skills.attack_skill(levels)
                test.expect(attack.id):equals(106)
                test.expect(attack_level):equals(4)
                local modifiers = skills.modifiers(levels, 0)
                test.expect(modifiers.damage_percent):equals(30)
                test.expect(modifiers.defense_bonus):equals(4)
                test.expect(modifiers.attack_bonus):equals(256)
            end)
        end),
    },
})
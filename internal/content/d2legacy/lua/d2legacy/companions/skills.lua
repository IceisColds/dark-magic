-- Minimal Paladin skill tree for the hireling.
--
-- This is not a Skills.txt import. Might stays active while learned and adds
-- a percentage to the hireling's own physical damage. Sacrifice adds flat
-- damage to the same basic attack. Party auras, synergies, and mana costs
-- remain for a later slice.

local M = {}

M.tree = {
    {
        id = 96,
        name = "Sacrifice",
        kind = "attack",
        requires_level = 1,
        damage_per_level = 128,
    },
    {
        id = 98,
        name = "Might",
        kind = "aura",
        requires_level = 1,
        damage_percent_per_level = 10,
    },
}

local function definition(skill_id)
    for _, skill in ipairs(M.tree) do
        if skill.id == skill_id then
            return skill
        end
    end
    return nil
end

function M.unspent(hireling_level, levels)
    local spent = 0
    for _, level in pairs(levels or {}) do
        spent = spent + level
    end
    return hireling_level - spent
end

function M.can_allocate(hireling_level, levels, skill_id)
    local skill = definition(skill_id)
    if not skill or hireling_level < skill.requires_level then
        return false
    end
    local current = levels[skill_id] or 0
    return current < 20 and M.unspent(hireling_level, levels) > 0
end

function M.effects(levels)
    local percent, bonus = 0, 0
    for _, skill in ipairs(M.tree) do
        local level = levels[skill.id] or 0
        if skill.kind == "aura" then
            percent = percent + level * skill.damage_percent_per_level
        elseif skill.kind == "attack" then
            bonus = bonus + level * skill.damage_per_level
        end
    end
    return percent, bonus
end

return M

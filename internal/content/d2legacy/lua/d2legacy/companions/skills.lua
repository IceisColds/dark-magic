-- Paladin hireling skills loaded from Skills.txt and SkillDesc.txt.
--
-- Rows supply identity, tree position, required level, prerequisite names,
-- mana, and the hard-point cap. Effect formulas for the full tree are not in
-- those columns; the hireling applies a small stand-in per category so a
-- learned skill changes combat, and the design doc lists what is still stubbed.

local records = require("engine.records/v1")

local M = {}

local skill_columns = {
    "Id",
    "skill",
    "skilldesc",
    "charclass",
    "reqlevel",
    "reqskill1",
    "reqskill2",
    "reqskill3",
    "maxlvl",
    "passive",
    "aura",
    "mana",
    "lvlmana",
    "manashift",
}
local description_columns = {
    "skilldesc",
    "SkillPage",
    "SkillRow",
    "SkillColumn",
    "str name",
    "IconCel",
}

local cached

local function rows(path, columns)
    local ok, loaded = pcall(records.load, path, columns)
    if not ok or type(loaded) ~= "table" then
        return {}
    end
    return loaded
end

local function whole(value, fallback)
    local number = tonumber(value)
    if not number then
        return fallback
    end
    return math.floor(number)
end

local function mana_points(row, column)
    local shift = whole(row.manashift, 8)
    local value = whole(row[column], 0)
    return math.floor(value * (2 ^ shift) / 256)
end

local function load_tree()
    local descriptions = {}
    for _, row in ipairs(rows("data/global/excel/skilldesc.txt", description_columns)) do
        if row.skilldesc and row.skilldesc ~= "" then
            descriptions[row.skilldesc] = row
        end
    end

    local skills = {}
    local by_name = {}
    for _, row in ipairs(rows("data/global/excel/skills.txt", skill_columns)) do
        if string.lower(row.charclass or "") == "pal" then
            local id = whole(row.Id, -1)
            local description = descriptions[row.skilldesc or ""]
            if id >= 0 and description then
                local page = whole(description.SkillPage, 1)
                local aura = row.aura == "1"
                -- IconCel is the PaSkillicon frame. HireableIconCel names a
                -- different hireable sheet, and Paladin rows leave it empty.
                local icon = whole(description.IconCel, 0)
                local skill = {
                    id = id,
                    name = row.skill or "",
                    page = page,
                    row = whole(description.SkillRow, 0),
                    column = whole(description.SkillColumn, 0),
                    icon = icon,
                    sheet = "data/global/ui/SPELLS/PaSkillicon.DC6",
                    reqlevel = math.max(1, whole(row.reqlevel, 1)),
                    max_level = whole(row.maxlvl, 0) > 0 and whole(row.maxlvl, 20) or 20,
                    prerequisite_names = { row.reqskill1, row.reqskill2, row.reqskill3 },
                    prerequisites = {},
                    aura = aura,
                    attack = page == 1 and not aura and row.passive ~= "1",
                    defensive = page == 3 or (page == 1 and aura),
                    offensive = page == 2,
                    mana = mana_points(row, "mana"),
                    lvlmana = mana_points(row, "lvlmana"),
                }
                skills[#skills + 1] = skill
                by_name[string.lower(skill.name)] = skill
            end
        end
    end

    for _, skill in ipairs(skills) do
        for _, name in ipairs(skill.prerequisite_names) do
            local prerequisite = name and by_name[string.lower(name)]
            if prerequisite then
                skill.prerequisites[#skill.prerequisites + 1] = prerequisite.id
            end
        end
        skill.prerequisite_names = nil
    end

    table.sort(skills, function(left, right)
        if left.page ~= right.page then
            return left.page < right.page
        end
        if left.row ~= right.row then
            return left.row < right.row
        end
        if left.column ~= right.column then
            return left.column < right.column
        end
        return left.id < right.id
    end)
    return skills
end

function M.tree()
    if not cached then
        cached = load_tree()
    end
    return cached
end

function M.skill(skill_id)
    for _, skill in ipairs(M.tree()) do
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
    local skill = M.skill(skill_id)
    local current = levels[skill_id] or 0
    if not skill or current >= skill.max_level or M.unspent(hireling_level, levels) <= 0 then
        return false
    end
    -- The next hard point requires the hireling to have reached reqlevel plus
    -- the points already spent in that skill.
    if hireling_level < skill.reqlevel + current then
        return false
    end
    for _, prerequisite in ipairs(skill.prerequisites) do
        if (levels[prerequisite] or 0) < 1 then
            return false
        end
    end
    return true
end

function M.mana_cost(skill, level)
    if not skill or level <= 0 then
        return 0
    end
    return math.max(0, skill.mana + (level - 1) * skill.lvlmana)
end

local function highest(levels, predicate)
    local best, best_level
    for _, skill in ipairs(M.tree()) do
        local level = levels[skill.id] or 0
        if level > 0 and predicate(skill) then
            if not best or level > best_level or (level == best_level and skill.id < best.id) then
                best, best_level = skill, level
            end
        end
    end
    return best, best_level or 0
end

function M.offensive_aura(levels, selected_id)
    if selected_id and selected_id > 0 and (levels[selected_id] or 0) > 0 then
        local skill = M.skill(selected_id)
        if skill and skill.offensive then
            return skill, levels[selected_id]
        end
    end
    return highest(levels, function(skill)
        return skill.offensive
    end)
end

function M.attack_skill(levels)
    return highest(levels, function(skill)
        return skill.attack
    end)
end

function M.defensive_aura(levels)
    return highest(levels, function(skill)
        return skill.defensive
    end)
end

-- Stand-in combat numbers. Ten percent per offensive-aura level, 64 raw
-- damage per attack-skill level, and 2 defense per defensive-aura level.
function M.modifiers(levels, selected_aura)
    local offensive, offensive_level = M.offensive_aura(levels, selected_aura)
    local defensive, defensive_level = M.defensive_aura(levels)
    local attack, attack_level = M.attack_skill(levels)
    return {
        offensive = offensive,
        offensive_level = offensive_level,
        damage_percent = offensive_level * 10,
        defensive = defensive,
        defensive_level = defensive_level,
        defense_bonus = defensive_level * 2,
        attack = attack,
        attack_level = attack_level,
        attack_bonus = attack_level * 64,
    }
end

return M

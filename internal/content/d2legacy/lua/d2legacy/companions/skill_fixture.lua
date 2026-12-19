-- Rows shaped like Skills.txt and SkillDesc.txt for hireling tests.
--
-- The authority fixture otherwise ships only Fire Bolt. These Paladin rows
-- exercise every tree tab and the prerequisite columns. A game-data session
-- loads the real tables through the same reader instead.

local M = {}

local function skill(id, name, page, row, column, reqlevel, prerequisites, aura, mana)
    return {
        Id = tostring(id),
        skill = name,
        skilldesc = "pal-" .. tostring(id),
        charclass = "pal",
        reqlevel = tostring(reqlevel),
        reqskill1 = prerequisites[1] or "",
        reqskill2 = prerequisites[2] or "",
        reqskill3 = "",
        maxlvl = "20",
        passive = "0",
        aura = aura and "1" or "0",
        mana = tostring(mana or 0),
        lvlmana = mana and mana > 0 and "1" or "0",
        manashift = "8",
    }
end

local function description(id, page, row, column, name)
    return {
        skilldesc = "pal-" .. tostring(id),
        SkillPage = tostring(page),
        SkillRow = tostring(row),
        SkillColumn = tostring(column),
        ["str name"] = name,
        IconCel = tostring(20 + (id % 10)),
        HireableIconCel = tostring(id % 30),
    }
end

local catalog = {
    { 96, "Sacrifice", 1, 1, 1, 1, {}, false, 8 },
    { 97, "Smite", 1, 1, 2, 1, {}, false, 6 },
    { 101, "Holy Bolt", 1, 2, 1, 6, { "Sacrifice" }, false, 8 },
    { 107, "Charge", 1, 2, 2, 12, { "Smite" }, false, 8 },
    { 106, "Zeal", 1, 3, 1, 12, { "Sacrifice" }, false, 4 },
    { 112, "Blessed Hammer", 1, 3, 2, 18, { "Holy Bolt" }, false, 10 },
    { 111, "Vengeance", 1, 4, 1, 18, { "Zeal" }, false, 8 },
    { 116, "Conversion", 1, 4, 2, 24, { "Vengeance" }, false, 8 },
    { 117, "Holy Shield", 1, 5, 1, 24, { "Charge", "Blessed Hammer" }, true, 0 },
    { 121, "Fist of the Heavens", 1, 5, 2, 30, { "Blessed Hammer", "Conversion" }, false, 15 },
    { 98, "Might", 2, 1, 1, 1, {}, true, 0 },
    { 103, "Thorns", 2, 2, 1, 6, {}, true, 0 },
    { 102, "Holy Fire", 2, 2, 2, 6, { "Might" }, true, 0 },
    { 108, "Blessed Aim", 2, 3, 1, 12, { "Might" }, true, 0 },
    { 114, "Holy Freeze", 2, 3, 2, 18, { "Holy Fire" }, true, 0 },
    { 113, "Concentration", 2, 4, 1, 18, { "Blessed Aim" }, true, 0 },
    { 119, "Sanctuary", 2, 4, 2, 24, { "Thorns" }, true, 0 },
    { 118, "Holy Shock", 2, 5, 1, 24, { "Holy Freeze" }, true, 0 },
    { 122, "Fanaticism", 2, 6, 1, 30, { "Concentration" }, true, 0 },
    { 123, "Conviction", 2, 6, 2, 30, { "Sanctuary" }, true, 0 },
    { 99, "Prayer", 3, 1, 1, 1, {}, true, 0 },
    { 100, "Resist Fire", 3, 2, 1, 6, { "Prayer" }, true, 0 },
    { 104, "Defiance", 3, 2, 2, 6, {}, true, 0 },
    { 105, "Resist Cold", 3, 3, 1, 12, { "Resist Fire" }, true, 0 },
    { 109, "Cleansing", 3, 3, 2, 12, { "Prayer" }, true, 0 },
    { 110, "Resist Lightning", 3, 4, 1, 18, { "Resist Cold" }, true, 0 },
    { 115, "Vigor", 3, 4, 2, 18, { "Defiance" }, true, 0 },
    { 120, "Meditation", 3, 5, 1, 24, { "Cleansing" }, true, 0 },
    { 124, "Redemption", 3, 6, 1, 30, { "Vigor" }, true, 0 },
    { 125, "Salvation", 3, 6, 2, 30, { "Resist Lightning" }, true, 0 },
}

local skill_rows = {
    {
        Id = "36",
        skill = "Fire Bolt",
        skilldesc = "firebolt",
        charclass = "sor",
        leftskill = "1",
        general = "0",
        passive = "0",
        mana = "5",
        manashift = "7",
    },
}
local description_rows = {
    { skilldesc = "firebolt", SkillPage = "0", SkillRow = "0", SkillColumn = "0", ListRow = "0", IconCel = "0" },
}

for _, entry in ipairs(catalog) do
    skill_rows[#skill_rows + 1] = skill(entry[1], entry[2], entry[3], entry[4], entry[5], entry[6], entry[7], entry[8], entry[9])
    description_rows[#description_rows + 1] = description(entry[1], entry[3], entry[4], entry[5], entry[2])
end

M.records = {
    ["data/global/excel/skills.txt"] = skill_rows,
    ["data/global/excel/skilldesc.txt"] = description_rows,
}

-- Skill IDs already admitted to the reviewed aura manifest. Incomplete rows for
-- those IDs would fail authority startup, so behavior tests omit them.
local covered = {
    [98] = true,
    [99] = true,
    [100] = true,
    [103] = true,
    [104] = true,
    [105] = true,
    [108] = true,
    [109] = true,
    [110] = true,
    [115] = true,
    [120] = true,
    [124] = true,
    [125] = true,
}

local authority_skills, authority_descriptions = {}, {}
for _, row in ipairs(skill_rows) do
    if not covered[tonumber(row.Id)] then
        authority_skills[#authority_skills + 1] = row
    end
end
for _, row in ipairs(description_rows) do
    local matched = string.match(row.skilldesc or "", "^pal%-(%d+)$")
    local id = matched and tonumber(matched) or nil
    if not id or not covered[id] then
        authority_descriptions[#authority_descriptions + 1] = row
    end
end

M.authority_records = {
    ["data/global/excel/skills.txt"] = authority_skills,
    ["data/global/excel/skilldesc.txt"] = authority_descriptions,
}

return M

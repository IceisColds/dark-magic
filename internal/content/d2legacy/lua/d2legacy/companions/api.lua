-- Presentation requests for the local companion.
--
-- These functions only queue commands. Spawn, pickup, and equipment rules run
-- later on the authoritative tick.

local intents = require("engine.command_intent/v1")

local M = { api = 1 }

function M.spawn(name)
    intents.submit("companion.spawn", { name = name or "" })
end

function M.give(item_id)
    intents.submit("companion.give", { item_id = item_id or "" })
end

return M

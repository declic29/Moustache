-- src/progression/artifact_shelf.lua — Artefacts des temples (data/artifacts.lua) et étagère des
-- artefacts rapportés (écran de score, 17/12/2026 ; un étage par monde, 18/12/2026). Lua pur.
--   resolve(rank, world) : artefact du temple de ce rang de visite DANS SON MONDE (0 : 1er labyrinthe
--     visité du monde, le bonus ne compte pas). Le rang décide toujours, pour suivre les changements de
--     la liste. Au-delà des artefacts du monde, on repart du début de sa liste.
--   collected(temples, node_def) : étages de l'étagère, un par monde commencé, dans l'ordre des mondes :
--     { { world = définition du monde, items = { { def, key } } } } (artefacts rapportés, dans l'ordre
--     des visites). temples : profile.data.temples ; node_def(key) : définition du temple et son monde.
local list = require("data.artifacts")

local shelf = {}

local function of_world(world)
  local out = {}
  for _, a in ipairs(list) do
    if (a.world or "jungle") == world then out[#out + 1] = a end
  end
  return out
end

function shelf.resolve(rank, world)
  local l = of_world(world or "jungle")
  if #l == 0 then l = of_world("jungle") end
  return l[(rank or 0) % #l + 1]
end

function shelf.collected(temples, node_def)
  local floors, by_world, ranks = {}, {}, {}
  local order = {}
  for i, w in ipairs(require("data.world").worlds) do order[w.id] = i end
  for _, t in ipairs(temples or {}) do
    local def, wdef = nil, nil
    if node_def then def, wdef = node_def(t.key) end
    if not (def and (def.bonus or def.pyramid)) and wdef then -- ni labyrinthe bonus ni pyramide
      local f = by_world[wdef.id]
      if not f then
        f = { world = wdef, items = {} }
        by_world[wdef.id] = f
        floors[#floors + 1] = f
      end
      local rank = ranks[wdef.id] or 0
      if (t.progress or {}).artifact_taken then
        f.items[#f.items + 1] = { def = shelf.resolve(rank, wdef.id), key = t.key }
      end
      ranks[wdef.id] = rank + 1
    end
  end
  table.sort(floors, function(a, b) return (order[a.world.id] or 99) < (order[b.world.id] or 99) end)
  return floors
end

return shelf

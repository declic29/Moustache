-- src/world/world_map.lua — Carte du monde (version minimale, Mission 05). Lua pur.
-- Le monde est déterminé par world_seed ; chaque nœud reçoit une seed de temple dérivée.
-- Le graphe complet, le brouillard et les destinations viendront en Mission 09.
local rng = require("src.core.rng")

local world_map = {}

-- Seed du temple d'un nœud (GAME_RULES.md §2.2)
function world_map.temple_seed(world_seed, node_id)
  return rng.hash32(world_seed, node_id, "temple")
end

-- Données initiales d'un nouveau monde (tables simples, directement sauvegardables)
function world_map.new_world(world_seed)
  return {
    world_seed = world_seed,
    current_node = "n1",
    nodes = {
      { id = "n1", state = "visited", difficulty = 1, temple_key = "n1" },
    },
  }
end

function world_map.find_node(world, id)
  for _, node in ipairs(world.nodes) do
    if node.id == id then return node end
  end
  return nil
end

return world_map

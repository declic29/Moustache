-- src/save/schema.lua — Validation structurelle des données sauvegardées (SAVE_SYSTEM.md §8). Lua pur.
local schema = {}

local function is_int(v) return type(v) == "number" and v == math.floor(v) end

-- Profil (progression complète). Retourne true ou false, raison
function schema.profile(d)
  if type(d) ~= "table" then return false, "profil absent" end
  if not is_int(d.format) then return false, "format" end
  local w = d.world
  if type(w) ~= "table" or not is_int(w.world_seed) or w.world_seed < 0 or w.world_seed >= 4294967296 then
    return false, "monde"
  end
  if type(w.nodes) ~= "table" or #w.nodes < 1 then return false, "nœuds" end
  local current_found = false
  for _, n in ipairs(w.nodes) do
    if type(n.id) ~= "string" then return false, "nœud sans identifiant" end
    if n.id == w.current_node then current_found = true end
  end
  if not current_found then return false, "nœud courant inconnu" end
  if type(d.temples) ~= "table" then return false, "temples" end
  for _, t in ipairs(d.temples) do
    if type(t.key) ~= "string" then return false, "temple sans clé" end
    local s = t.structure
    if type(s) ~= "table" or not is_int(s.size) or s.size < 8 or s.size > 256 then return false, "structure de temple" end
    if type(s.tiles) ~= "string" then return false, "tuiles de temple" end
    if not is_int(s.seed) or not is_int(s.generator_version) then return false, "seed de temple" end
    if type(t.progress) ~= "table" then return false, "progression de temple" end
  end
  local p = d.progression
  if type(p) ~= "table" or not is_int(p.gold_total) or p.gold_total < 0 then return false, "progression" end
  if type(p.relics) ~= "table" then return false, "reliques" end
  return true
end

-- Instantané d'un run en cours (suspension)
function schema.suspend(d)
  if type(d) ~= "table" or not is_int(d.format) then return false, "format" end
  if type(d.consumed) ~= "boolean" then return false, "état" end
  if d.consumed then return true end
  if type(d.temple_key) ~= "string" then return false, "temple" end
  local p = d.player
  if type(p) ~= "table" or type(p.x) ~= "number" or type(p.y) ~= "number" or not is_int(p.facing) then
    return false, "joueur"
  end
  local run = d.run -- cœurs, poison et accessoires (Mission 07), facultatif
  if run ~= nil then
    if type(run) ~= "table" then return false, "run" end
    local h = run.health
    if h ~= nil and (type(h) ~= "table" or not is_int(h.hearts) or h.hearts < 1 or type(h.poison) ~= "number") then
      return false, "santé"
    end
    local it = run.items
    if it ~= nil and (type(it) ~= "table" or type(it.charges) ~= "table") then return false, "accessoires" end
  end
  local v = d.visit -- état de visite (Mission 06), facultatif
  if v ~= nil then
    if type(v) ~= "table" then return false, "visite" end
    for _, name in ipairs({ "keys", "levers", "doors", "plates", "relics", "key_chests" }) do
      local list = v[name]
      if list ~= nil then
        if type(list) ~= "table" then return false, "visite" end
        for _, n in ipairs(list) do
          if not is_int(n) then return false, "visite" end
        end
      end
    end
  end
  return true
end

-- Réglages
function schema.settings(d)
  if type(d) ~= "table" or not is_int(d.format) then return false, "format" end
  return true
end

return schema

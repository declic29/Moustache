-- src/world/world_map.lua — Carte du monde (Mission 09). Lua pur, testable sans LÖVE.
-- Le monde est déterminé par world_seed ; chaque nœud reçoit une seed de temple dérivée.
-- Graphe et positions : data/world.lua. États d'un nœud : "hidden" (sous le brouillard), "known"
-- (visible, on peut y entrer), "done" (idole rapportée). Données sauvegardées : tables simples.
local rng = require("src.core.rng")

local world_map = {}
world_map.data = require("data.world")
world_map.outfits = require("data.outfits")

-- Seed du temple d'un nœud (GAME_RULES.md §2.2)
function world_map.temple_seed(world_seed, node_id)
  return rng.hash32(world_seed, node_id, "temple")
end

-- Définition d'un monde / d'un nœud (data/world.lua)
function world_map.world_def(world_id)
  for i, w in ipairs(world_map.data.worlds) do
    if w.id == world_id then return w, i end
  end
  return nil
end

function world_map.node_def(node_id)
  for _, w in ipairs(world_map.data.worlds) do
    for _, n in ipairs(w.nodes or {}) do
      if n.id == node_id then return n, w end
    end
    if w.hidden and w.hidden.id == node_id then return w.hidden, w end
  end
  return nil
end

local function node_list(w)
  local list = {}
  for _, n in ipairs(w.nodes or {}) do list[#list + 1] = n end
  if w.hidden then list[#list + 1] = w.hidden end
  return list
end

-- Tracé du chemin de a vers b (data/world.lua, routes), en fractions de l'image, extrémités comprises
function world_map.route(a, b)
  local da, w = world_map.node_def(a)
  local db = world_map.node_def(b)
  if not da or not db then return {} end
  local mid = w.routes and w.routes[a .. "|" .. b]
  local pts = { { da.x, da.y } }
  if mid then
    for _, p in ipairs(mid) do pts[#pts + 1] = { p[1], p[2] } end
  else
    local back = w.routes and w.routes[b .. "|" .. a]
    if back then
      for i = #back, 1, -1 do pts[#pts + 1] = { back[i][1], back[i][2] } end
    end
  end
  pts[#pts + 1] = { db.x, db.y }
  return pts
end

-- Données initiales d'un nouveau monde : seul le premier temple est visible
function world_map.new_world(world_seed)
  local world = { world_seed = world_seed, current_node = "n1", nodes = {}, paths = {}, announced = {} }
  world_map.upgrade(world)
  return world
end

-- Mise à niveau d'un monde sauvegardé (parties créées avant la Mission 09 : un seul nœud « visited »)
function world_map.upgrade(world)
  world.nodes = world.nodes or {}
  world.paths = world.paths or {}
  world.announced = world.announced or {}
  local have = {}
  for _, n in ipairs(world.nodes) do
    if n.state == "visited" then n.state = "known" end
    have[n.id] = n
  end
  local first = true
  for _, w in ipairs(world_map.data.worlds) do
    if not w.locked then
      for _, d in ipairs(node_list(w)) do
        local n = have[d.id]
        if not n then
          n = { id = d.id, temple_key = d.id, state = "hidden" }
          world.nodes[#world.nodes + 1] = n
          have[d.id] = n
        end
        n.world = w.id
        n.difficulty = n.difficulty or d.difficulty
        n.temple_key = n.temple_key or d.id
      end
      if first then -- le premier temple du premier monde est toujours visible
        local n1 = have[w.nodes[1].id]
        if n1.state == "hidden" then n1.state = "known" end
        first = false
      end
    end
  end
  if not have[world.current_node] then world.current_node = world_map.data.worlds[1].nodes[1].id end
  return world
end

function world_map.find_node(world, id)
  for _, node in ipairs(world.nodes) do
    if node.id == id then return node end
  end
  return nil
end

-- Temple révélé par la sortie n° exit_index du nœud (nil si aucune sortie)
function world_map.destination(node_id, exit_index)
  local d = world_map.node_def(node_id)
  if not d or not d.links or #d.links == 0 or not exit_index then return nil end
  return d.links[(exit_index - 1) % #d.links + 1]
end

function world_map.fragments(progression, world_id)
  local f = progression.fragments and progression.fragments[world_id]
  return f and #f or 0
end

local function has_path(world, a, b)
  for _, p in ipairs(world.paths) do
    if (p[1] == a and p[2] == b) or (p[1] == b and p[2] == a) then return true end
  end
  return false
end

-- Monde suivant celui-ci (définition), nil si dernier
function world_map.next_world(world_id)
  local _, i = world_map.world_def(world_id)
  return i and world_map.data.worlds[i + 1] or nil
end

-- Tenues gagnées (data/outfits.lua) : retourne la liste des nouvelles (et les ajoute à la progression)
function world_map.check_outfits(world, progression)
  progression.outfits = progression.outfits or {}
  local owned = {}
  for _, id in ipairs(progression.outfits) do owned[id] = true end
  local new = {}
  for _, o in ipairs(world_map.outfits) do
    if not owned[o.id] then
      local c, ok = o.condition, false
      if c.kind == "relics" then
        ok = #(progression.relics or {}) >= c.count
      elseif c.kind == "badge" then
        ok = progression.badges ~= nil and progression.badges[c.world] == true
      elseif c.kind == "hidden_temple" then
        local w = world_map.world_def(c.world)
        local n = w and w.hidden and world_map.find_node(world, w.hidden.id)
        ok = n ~= nil and n.state == "done"
      end
      if ok then
        progression.outfits[#progression.outfits + 1] = o.id
        new[#new + 1] = o
      end
    end
  end
  return new
end

-- Retour sur la carte après un temple.
-- info : { exit = n° de sortie empruntée (ou nil), escaped = idole rapportée }
-- Retourne : { revealed = { ids }, next_world = définition du monde annoncé, hidden = id du temple
-- caché qui apparaît, badge = id du monde dont le badge « 9 vies » est gagné, outfits = { tenues },
-- world_done = les 5 temples du monde sont réussis }
function world_map.leave_temple(world, progression, node_id, info)
  info = info or {}
  local out = { revealed = {}, outfits = {} }
  local node = world_map.find_node(world, node_id)
  if not node then return out end
  if info.escaped then node.state = "done" end
  local dest = world_map.destination(node_id, info.exit)
  if dest == "next_world" then
    local nw = world_map.next_world(node.world)
    if nw and not world.announced[nw.id] then
      world.announced[nw.id] = true
      out.next_world = nw
    end
  elseif dest then
    local target = world_map.find_node(world, dest)
    if target then
      if target.state == "hidden" then
        target.state = "known"
        out.revealed[#out.revealed + 1] = dest
      end
      if not has_path(world, node_id, dest) then world.paths[#world.paths + 1] = { node_id, dest } end
    end
  end
  local w = world_map.world_def(node.world)
  if w and w.hidden then
    -- Temple caché : tous les fragments du monde réunis
    local h = world_map.find_node(world, w.hidden.id)
    if h and h.state == "hidden" and world_map.fragments(progression, w.id) >= (w.hidden.fragments or 5) then
      h.state = "known"
      out.hidden = h.id
    end
    -- chemin balisé jusqu'au temple caché (le chat y va à pied)
    local from = w.hidden.links and w.hidden.links[1]
    if h and h.state ~= "hidden" and from and not has_path(world, from, h.id) then
      world.paths[#world.paths + 1] = { from, h.id }
    end
  end
  if w then
    -- Badge « 9 vies » : les 5 temples du monde réussis sans perdre une seule vie dans ce monde
    local all = true
    for _, d in ipairs(w.nodes) do
      local n = world_map.find_node(world, d.id)
      if not n or n.state ~= "done" then all = false end
    end
    progression.badges = progression.badges or {}
    local lost = progression.badges_lost and progression.badges_lost[w.id]
    if all and not lost and not progression.badges[w.id] then
      progression.badges[w.id] = true
      out.badge = w.id
    end
    out.world_done = all
  end
  out.outfits = world_map.check_outfits(world, progression)
  return out
end

-- Nœuds visibles (pas sous le brouillard)
function world_map.visible(world)
  local list = {}
  for _, n in ipairs(world.nodes) do
    if n.state ~= "hidden" then list[#list + 1] = n end
  end
  return list
end

return world_map

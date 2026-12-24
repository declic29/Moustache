-- src/world/world_map.lua — Carte du monde (Mission 09). Lua pur, testable sans LÖVE.
-- Le monde est déterminé par world_seed ; chaque nœud reçoit une seed de temple dérivée.
-- Graphe et positions : data/world.lua. États d'un nœud : "hidden" (sous le brouillard), "known"
-- (visible, on peut y entrer), "done" (idole rapportée), "closed" (labyrinthe bonus écroulé : grisé,
-- on ne peut plus y entrer ; won = vrai s'il a été réussi). Données sauvegardées : tables simples.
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
    if w.final and w.final.id == node_id then return w.final, w end -- pyramide (23/12/2026)
    for _, g in ipairs(w.gates or {}) do
      if g.id == node_id then return g, w end
    end
  end
  return nil
end

-- Monde (définition) d'un nœud ; à défaut le premier
function world_map.world_of(node_id)
  local _, w = world_map.node_def(node_id)
  return w or world_map.data.worlds[1]
end

-- Passage vers un autre monde (data/world.lua, gates) : définition, ou nil si ce n'en est pas un
function world_map.gate_def(node_id)
  local d = world_map.node_def(node_id)
  return d and d.to and d or nil
end

local function node_list(w)
  local list = {}
  for _, n in ipairs(w.nodes or {}) do list[#list + 1] = n end
  if w.hidden then list[#list + 1] = w.hidden end
  if w.final then list[#list + 1] = w.final end
  for _, g in ipairs(w.gates or {}) do list[#list + 1] = g end
  return list
end

-- Niveau final du monde (pyramide d'Égypte, 23/12/2026) : visible quand ses 5 temples sont réussis.
-- Retourne l'id du nœud qui vient d'apparaître, sinon nil.
function world_map.reveal_final(world, w)
  if not (w and w.final) then return nil end
  for _, d in ipairs(w.nodes or {}) do
    local n = world_map.find_node(world, d.id)
    if not n or n.state ~= "done" then return nil end
  end
  local f = world_map.find_node(world, w.final.id)
  if f and f.state == "hidden" then
    f.state = "known"
    return f.id
  end
  return nil
end

local function has_path(world, a, b)
  for _, p in ipairs(world.paths) do
    if (p[1] == a and p[2] == b) or (p[1] == b and p[2] == a) then return true end
  end
  return false
end

-- Ouvre le monde to_id depuis le monde from_id (sortie du dernier temple, 17/12/2026) : le passage
-- de départ et celui d'arrivée deviennent visibles, avec leur chemin, et le 1er temple du nouveau
-- monde apparaît. Retourne vrai si quelque chose a changé.
function world_map.open_world(world, from_id, to_id)
  local changed = false
  local function show(id)
    local n = world_map.find_node(world, id)
    if n and n.state == "hidden" then n.state = "known"; changed = true end
  end
  local function link(a, b)
    if a and b and not has_path(world, a, b) then world.paths[#world.paths + 1] = { a, b }; changed = true end
  end
  local from_w, to_w = world_map.world_def(from_id), world_map.world_def(to_id)
  if not (from_w and to_w) or to_w.locked then return false end
  for _, g in ipairs(from_w.gates or {}) do
    if g.to == to_id then show(g.id); link(g.from, g.id) end
  end
  for _, g in ipairs(to_w.gates or {}) do
    if g.to == from_id then show(g.id); link(g.id, g.from); show(g.from) end
  end
  if to_w.nodes and to_w.nodes[1] then show(to_w.nodes[1].id) end
  return changed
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

-- Temple réussi : tous les temples où mènent ses sorties apparaissent, chemins tracés (20/12/2026 :
-- les 5 temples sont obligatoires, une branche ne doit plus rester cachée faute d'avoir pris l'autre
-- sortie). revealed (facultatif) : liste complétée avec les temples qui apparaissent.
function world_map.reveal_links(world, node_id, revealed)
  local d = world_map.node_def(node_id)
  for _, dest in ipairs(d and d.links or {}) do
    local target = dest ~= "next_world" and world_map.find_node(world, dest)
    if target then
      if target.state == "hidden" then
        target.state = "known"
        if revealed then revealed[#revealed + 1] = dest end
      end
      if not has_path(world, node_id, dest) then world.paths[#world.paths + 1] = { node_id, dest } end
    end
  end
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
  -- temples réussis : leurs deux branches visibles (parties d'avant le 20/12/2026)
  for _, n in ipairs(world.nodes) do
    local d = world_map.node_def(n.id)
    if n.state == "done" and d and not d.bonus then world_map.reveal_links(world, n.id) end
  end
  -- niveau final d'un monde déjà fini avant qu'il existe (pyramide, 23/12/2026)
  for _, w in ipairs(world_map.data.worlds) do
    if not w.locked then world_map.reveal_final(world, w) end
  end
  -- Monde annoncé « à venir » dans une ancienne partie et débloqué depuis (Souterrain, 17/12/2026) :
  -- on ouvre le passage
  for i, w in ipairs(world_map.data.worlds) do
    local prev = world_map.data.worlds[i - 1]
    if prev and not w.locked and world.announced[w.id] then world_map.open_world(world, prev.id, w.id) end
  end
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

-- Remise en ordre des fragments au chargement (24/12/2026) : chaque temple dont le fragment a été
-- ramassé (progress.fragment_taken) compte dans la liste de son monde. Répare les parties où des
-- fragments manquaient à la liste (liste unique d'avant le 17/12/2026, temples refaits…), qui
-- empêchaient le temple bonus d'apparaître. temples : data.temples de la partie.
function world_map.repair_fragments(progression, temples)
  local old = progression.fragments or {}
  local fixed = {}
  local function add(key)
    local _, w = world_map.node_def(key)
    if not w then return end
    fixed[w.id] = fixed[w.id] or {}
    for _, k in ipairs(fixed[w.id]) do if k == key then return end end
    fixed[w.id][#fixed[w.id] + 1] = key
  end
  for _, key in ipairs(old) do if type(key) == "string" then add(key) end end -- ancienne liste unique
  for wid, list in pairs(old) do
    if type(wid) == "string" and type(list) == "table" then
      for _, key in ipairs(list) do if type(key) == "string" then add(key) end end
    end
  end
  for _, t in ipairs(temples or {}) do
    if t.progress and t.progress.fragment_taken then add(t.key) end
  end
  progression.fragments = fixed
end

-- Temple bonus d'un monde : apparaît quand ses fragments sont tous réunis. Retourne son id s'il vient
-- d'apparaître.
function world_map.reveal_hidden(world, progression, w)
  if not (w and w.hidden) then return nil end
  local h = world_map.find_node(world, w.hidden.id)
  local out
  if h and h.state == "hidden" and world_map.fragments(progression, w.id) >= (w.hidden.fragments or 5) then
    h.state = "known"
    out = h.id
  end
  local from = w.hidden.links and w.hidden.links[1] -- chemin balisé jusqu'au temple caché
  if h and h.state ~= "hidden" and from and not has_path(world, from, h.id) then
    world.paths[#world.paths + 1] = { from, h.id }
  end
  return out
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
        ok = n ~= nil and (n.state == "done" or n.won == true)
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
-- world_done = les 5 temples du monde sont réussis, missing = temples restants quand on sort du
-- dernier temple sans avoir réussi les autres (le passage reste fermé) }
function world_map.leave_temple(world, progression, node_id, info)
  info = info or {}
  local out = { revealed = {}, outfits = {} }
  local node = world_map.find_node(world, node_id)
  if not node then return out end
  if info.escaped then node.state = "done" end
  -- Labyrinthe bonus (17/12/2026) : une seule tentative. Qu'on en sorte avec le trésor, qu'il
  -- s'écroule ou qu'on le quitte, il est grisé sur la carte et n'est plus accessible.
  local ndef = world_map.node_def(node_id)
  if ndef and ndef.bonus then
    node.state = "closed"
    if info.escaped then node.won = true end
    out.closed = node_id
  end
  local dest = world_map.destination(node_id, info.exit)
  local w = world_map.world_def(node.world)
  -- les 5 temples du monde réussis ? (19/12/2026 : le passage vers le monde suivant ne s'ouvre
  -- qu'à cette condition ; avant, 4 suffisaient, une des deux branches pouvant être sautée)
  local all, missing = true, {}
  for _, d in ipairs(w and w.nodes or {}) do
    local n = world_map.find_node(world, d.id)
    if not n or n.state ~= "done" then all = false missing[#missing + 1] = d.id end
  end
  local last = w and w.nodes[#w.nodes]
  local last_node = last and world_map.find_node(world, last.id)
  if dest == "next_world" and not all then
    out.missing = missing -- dernier temple réussi, mais d'autres restent à faire
  elseif all and (dest == "next_world" or (last_node and last_node.state == "done")) then
    local nw = world_map.next_world(node.world)
    if nw and not world.announced[nw.id] then
      world.announced[nw.id] = true
      out.next_world = nw
    end
    -- monde suivant disponible (17/12/2026) : le passage s'ouvre (barque vers le Souterrain…)
    if nw and not nw.locked and world_map.open_world(world, node.world, nw.id) then
      out.next_world, out.world_opened = nw, true
    end
  end
  if node.state == "done" and not (ndef and ndef.bonus) then
    world_map.reveal_links(world, node_id, out.revealed) -- toutes les branches d'un temple réussi
  end
  out.final = world_map.reveal_final(world, w) -- pyramide d'Égypte (23/12/2026)
  if dest and dest ~= "next_world" then
    local target = world_map.find_node(world, dest)
    if target then
      if target.state == "hidden" then
        target.state = "known"
        out.revealed[#out.revealed + 1] = dest
      end
      if not has_path(world, node_id, dest) then world.paths[#world.paths + 1] = { node_id, dest } end
    end
  end
  out.hidden = world_map.reveal_hidden(world, progression, w) -- temple caché : tous les fragments du monde
  if w then
    -- Badge « 9 vies » : les 5 temples du monde réussis sans perdre une seule vie dans ce monde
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
-- Chemins découverts d'un monde (les deux bouts dans ce monde), 17/12/2026
function world_map.world_paths(world, world_id)
  local list = {}
  for _, p in ipairs(world.paths) do
    local _, wa = world_map.node_def(p[1])
    local _, wb = world_map.node_def(p[2])
    if wa and wb and wa.id == world_id and wb.id == world_id then list[#list + 1] = p end
  end
  return list
end

-- Chemins praticables du monde world_id (par défaut celui du chat) : les chemins découverts, plus les
-- raccourcis dont le chemin « via » est découvert et dont les deux temples sont visibles
-- (data/world.lua, shortcuts)
function world_map.walk_paths(world, world_id)
  local w = world_map.world_def(world_id or world_map.world_of(world.current_node).id)
  local list = world_map.world_paths(world, w.id)
  local state = {}
  for _, n in ipairs(world.nodes) do state[n.id] = n.state end
  for _, sc in ipairs(w and w.shortcuts or {}) do
    local a, b = sc[1], sc[2]
    if state[a] and state[a] ~= "hidden" and state[b] and state[b] ~= "hidden"
      and has_path(world, sc.via[1], sc.via[2]) and not has_path(world, a, b) then
      list[#list + 1] = { a, b }
    end
  end
  return list
end

function world_map.visible(world)
  local list = {}
  for _, n in ipairs(world.nodes) do
    if n.state ~= "hidden" then list[#list + 1] = n end
  end
  return list
end

return world_map

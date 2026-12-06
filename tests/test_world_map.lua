local h = require("tests.helpers")
local world_map = require("src.world.world_map")

local function eq(a, b, msg)
  if a ~= b then error(string.format("%s : attendu %s, obtenu %s", msg or "égalité", tostring(b), tostring(a)), 2) end
end

local function state(world, id) return world_map.find_node(world, id).state end

return {
  { name = "carte : nouveau monde, seul le premier temple est visible", fn = function()
    local w = world_map.new_world(42)
    eq(state(w, "n1"), "known", "premier temple")
    for _, id in ipairs({ "n2", "n3", "n4", "n5", "h1" }) do eq(state(w, id), "hidden", id .. " sous le brouillard") end
    eq(world_map.find_node(w, "n4").difficulty, 3, "difficulté depuis data/world.lua")
    eq(#world_map.visible(w), 1, "un seul temple visible")
  end },
  { name = "carte : partie d'avant la Mission 09 mise à niveau", fn = function()
    local w = { world_seed = 7, current_node = "n1",
                nodes = { { id = "n1", state = "visited", difficulty = 1, temple_key = "n1" } } }
    world_map.upgrade(w)
    eq(state(w, "n1"), "known", "n1 visible")
    eq(#w.nodes, 6, "5 temples + le temple caché")
    h.is_true(w.paths and w.announced, "chemins et annonces")
  end },
  { name = "carte : chaque sortie révèle un temple différent (embranchements)", fn = function()
    local w = world_map.new_world(1)
    local prog = { relics = {} }
    local out = world_map.leave_temple(w, prog, "n1", { exit = 1, escaped = true })
    eq(out.revealed[1], "n2", "sortie 1 → n2")
    eq(state(w, "n1"), "done", "n1 réussi")
    out = world_map.leave_temple(w, prog, "n1", { exit = 2 })
    eq(out.revealed[1], "n3", "sortie 2 → n3")
    out = world_map.leave_temple(w, prog, "n1", { exit = 3 })
    eq(#out.revealed, 0, "sortie 3 → n2 déjà connu")
    eq(#w.paths, 2, "deux chemins tracés")
    -- quitter sans sortie (pause) : rien de révélé
    out = world_map.leave_temple(w, prog, "n2", {})
    eq(#out.revealed, 0, "pas de sortie, rien de nouveau")
  end },
  { name = "carte : dernier temple → monde suivant annoncé", fn = function()
    local w = world_map.new_world(1)
    local out = world_map.leave_temple(w, { relics = {} }, "n5", { exit = 1, escaped = true })
    eq(out.next_world and out.next_world.id, "souterrain", "monde 2 annoncé")
    h.is_true(out.next_world.locked, "monde 2 verrouillé pour l'instant")
    out = world_map.leave_temple(w, { relics = {} }, "n5", { exit = 2 })
    h.is_true(out.next_world == nil, "annoncé une seule fois")
  end },
  { name = "carte : 5 fragments font apparaître le temple caché", fn = function()
    local w = world_map.new_world(1)
    local prog = { relics = {}, fragments = { jungle = { "n1", "n2", "n3", "n4" } } }
    local out = world_map.leave_temple(w, prog, "n1", {})
    h.is_true(out.hidden == nil, "4 fragments : pas encore")
    prog.fragments.jungle[5] = "n5"
    out = world_map.leave_temple(w, prog, "n5", {})
    eq(out.hidden, "h1", "temple caché révélé")
    eq(state(w, "h1"), "known", "visible")
  end },
  { name = "carte : badge 9 vies et tenues gagnées", fn = function()
    local w = world_map.new_world(1)
    local prog = { relics = {}, badges_lost = {} }
    for _, id in ipairs({ "n1", "n2", "n3", "n4" }) do world_map.leave_temple(w, prog, id, { escaped = true }) end
    local out = world_map.leave_temple(w, prog, "n5", { escaped = true })
    eq(out.badge, "jungle", "badge gagné sans vie perdue")
    h.is_true(out.world_done, "monde terminé")
    local names = {}
    for _, o in ipairs(out.outfits) do names[o.id] = true end
    h.is_true(names.neuf_vies_jungle, "tenue du badge")
    -- reliques : 3 puis 6
    prog.relics = { {}, {}, {} }
    out = world_map.leave_temple(w, prog, "n1", {})
    eq(out.outfits[1] and out.outfits[1].id, "chasseur_reliques", "3 reliques")
    -- temple caché réussi
    world_map.find_node(w, "h1").state = "known"
    out = world_map.leave_temple(w, prog, "h1", { escaped = true })
    eq(out.outfits[1] and out.outfits[1].id, "explorateur_jungle", "tenue du temple caché")
    -- badge perdu : pas de badge
    local w2 = world_map.new_world(2)
    local prog2 = { relics = {}, badges_lost = { jungle = true } }
    for _, id in ipairs({ "n1", "n2", "n3", "n4", "n5" }) do out = world_map.leave_temple(w2, prog2, id, { escaped = true }) end
    h.is_true(out.badge == nil, "une vie perdue : pas de badge")
  end },
  { name = "carte : le chat suit les chemins balisés jusqu'au temple suivant", fn = function()
    local MapWalker = require("src.world.map_walker")
    local P = { n1 = { 0, 0 }, n2 = { 100, 0 }, n3 = { 0, 100 } }
    local pos = function(id) return P[id][1], P[id][2] end
    local route = function(a, b) return { { pos(a) }, { pos(b) } } end
    local paths = { { "n1", "n2" }, { "n1", "n3" } }
    local w = MapWalker.new("n1")
    -- poussée vers le haut : aucun chemin dans cette direction
    w:update(0.1, 0, -1, paths, route, 100)
    eq(w.at, "n1", "reste sur place")
    -- poussée à droite : s'engage vers n2 et y arrive
    local arrived
    for _ = 1, 30 do
      local _, _, a = w:update(0.05, 1, 0.2, paths, route, 100)
      if a then arrived = a break end
    end
    eq(arrived, "n2", "arrivé au temple n2")
    -- retour à gauche puis vers le bas : n1 puis n3
    for _ = 1, 30 do if select(3, w:update(0.05, -1, 0, paths, route, 100)) then break end end
    eq(w.at, "n1", "revenu à n1")
    for _ = 1, 30 do if select(3, w:update(0.05, 0, 1, paths, route, 100)) then break end end
    eq(w.at, "n3", "descendu à n3")
    -- au milieu d'un chemin, on peut faire demi-tour
    w:update(0.3, 0, -1, paths, route, 100)
    h.is_true(w.at == nil and w.s > 0 and w.s < w.total, "sur le chemin")
    eq(w:nearest(), "n3", "plus près de n3")
  end },
  { name = "carte : le chat suit les virages d'un chemin dessiné", fn = function()
    local MapWalker = require("src.world.map_walker")
    -- chemin en L : n1 (0,0) → (100,0) → n2 (100,100)
    local route = function(a, b)
      local pts = { { 0, 0 }, { 100, 0 }, { 100, 100 } }
      if a == "n2" then pts = { pts[3], pts[2], pts[1] } end
      return pts
    end
    local w = MapWalker.new("n1")
    for _ = 1, 20 do w:update(0.05, 1, 0, { { "n1", "n2" } }, route, 100) end
    h.is_true(w.at == nil and math.abs(w.s - 100) < 1, "arrêté au virage en poussant à droite")
    local arrived
    for _ = 1, 40 do
      local _, _, a = w:update(0.05, 0, 1, { { "n1", "n2" } }, route, 100)
      if a then arrived = a break end
    end
    eq(arrived, "n2", "en poussant vers le bas après le virage, arrivé à n2")
  end },
  { name = "carte : à une fourche, le chat prend la branche poussée", fn = function()
    local MapWalker = require("src.world.map_walker")
    -- tronc commun n1 → (100,0), puis n2 en haut (100,-100) ou n3 en bas (100,100)
    local R = { n2 = { { 0, 0 }, { 100, 0 }, { 100, -100 } }, n3 = { { 0, 0 }, { 100, 0 }, { 100, 100 } } }
    local route = function(a, b)
      if a == "n1" then return R[b] end
      local r = R[a]
      return { r[3], r[2], r[1] }
    end
    local paths = { { "n1", "n2" }, { "n1", "n3" } }
    for _, case in ipairs({ { 0.3, "n3" }, { -0.3, "n2" } }) do
      local w = MapWalker.new("n1")
      local arrived
      for _ = 1, 400 do
        local _, _, a = w:update(0.05, 1, case[1], paths, route, 100)
        if a then arrived = a break end
      end
      eq(arrived, case[2], "branche " .. case[2])
    end
  end },
}


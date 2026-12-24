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
  { name = "pyramide : apparaît quand les 5 temples d'Égypte sont réussis (23/12/2026)", fn = function()
    local w = { world_seed = 7, current_node = "n1",
                nodes = { { id = "n1", state = "visited", difficulty = 1, temple_key = "n1" } } }
    world_map.upgrade(w)
    local prog = {}
    for _, id in ipairs({ "e1", "e2", "e3", "e4" }) do world_map.find_node(w, id).state = "done" end
    world_map.find_node(w, "e5").state = "known"
    eq(state(w, "p1"), "hidden", "pas encore")
    local out = world_map.leave_temple(w, prog, "e5", { escaped = true })
    eq(out.final, "p1", "elle apparaît au 5e temple réussi")
    eq(state(w, "p1"), "known", "visible")
    local d = world_map.node_def("p1")
    h.is_true(d.pyramid and d.music == "pyramid", "niveau de la pyramide, avec sa musique")
    local t = require("src.gen.pyramid").build(99)
    local GridMap = require("src.game.grid_map")
    local m = GridMap.from_temple(t, 16)
    h.is_true(m:get(t.exits[1].tx, t.exits[1].ty) == GridMap.EXIT, "sortie")
    for _, wl in ipairs(t.pyramid.wall) do h.is_true(m:is_solid(wl[1], wl[2]), "mur fragile fermé au départ") end
    for _, dr in ipairs(t.pyramid.door) do h.is_true(m:get(dr[1], dr[2]) == GridMap.DOOR, "porte à patte fermée") end
    local seen = {}
    for _, i in ipairs(t.pyramid.order) do seen[i] = true end
    h.is_true(#t.pyramid.order == 4 and seen[1] and seen[2] and seen[3] and seen[4], "ordre des 4 leviers")
    local be = require("src.save.backend_memory").new():as_backend()
    local back = require("src.save.temple_codec").decode(require("src.save.temple_codec").encode(t, be), be)
    h.is_true(back and back.pyramid and back.pyramid.chest.tx == t.pyramid.chest.tx, "gardée dans la sauvegarde")
  end },
  { name = "carte : partie d'avant la Mission 09 mise à niveau", fn = function()
    local w = { world_seed = 7, current_node = "n1",
                nodes = { { id = "n1", state = "visited", difficulty = 1, temple_key = "n1" } } }
    world_map.upgrade(w)
    eq(state(w, "n1"), "known", "n1 visible")
    eq(#w.nodes, 23, "jungle (5 + caché + barque), Souterrain (5 + caché + 2 passages), Égypte (5 + caché + pyramide + escalier)")
    h.is_true(w.paths and w.announced, "chemins et annonces")
  end },
  { name = "carte : chaque sortie révèle un temple différent (embranchements)", fn = function()
    local w = world_map.new_world(1)
    local prog = { relics = {} }
    -- sans réussir le temple (départ par une sortie) : seule la branche de la sortie apparaît
    local out = world_map.leave_temple(w, prog, "n1", { exit = 1 })
    eq(out.revealed[1], "n2", "sortie 1 → n2")
    eq(#out.revealed, 1, "une seule branche")
    out = world_map.leave_temple(w, prog, "n1", { exit = 2 })
    eq(out.revealed[1], "n3", "sortie 2 → n3")
    out = world_map.leave_temple(w, prog, "n1", { exit = 3 })
    eq(#out.revealed, 0, "sortie 3 → n2 déjà connu")
    eq(#w.paths, 2, "deux chemins tracés")
    -- quitter sans sortie (pause) : rien de révélé
    out = world_map.leave_temple(w, prog, "n2", {})
    eq(#out.revealed, 0, "pas de sortie, rien de nouveau")
  end },
  { name = "carte : un temple réussi montre toutes ses branches (20/12/2026)", fn = function()
    local w = world_map.new_world(1)
    local out = world_map.leave_temple(w, { relics = {} }, "n1", { exit = 1, escaped = true })
    eq(state(w, "n1"), "done", "n1 réussi")
    eq(state(w, "n2"), "known", "branche de la sortie prise")
    eq(state(w, "n3"), "known", "l'autre branche aussi")
    eq(#out.revealed, 2, "deux temples apparaissent")
    -- ancienne partie : temple réussi mais une branche encore cachée → visible au chargement
    local w2 = world_map.new_world(1)
    world_map.find_node(w2, "n1").state = "done"
    world_map.find_node(w2, "n2").state = "known"
    w2.paths = { { "n1", "n2" } }
    world_map.upgrade(w2)
    eq(state(w2, "n3"), "known", "branche cachée révélée au chargement")
    eq(#w2.paths, 2, "chemin tracé")
  end },
  { name = "carte : dernier temple → la barque vers le Souterrain s'ouvre", fn = function()
    local w = world_map.new_world(1)
    eq(state(w, "jungle_out"), "hidden", "barque cachée au départ")
    eq(state(w, "s1"), "hidden", "Souterrain caché au départ")
    -- 19/12/2026 : les 5 temples sont obligatoires. Dernier temple réussi sans les autres : fermé
    local out = world_map.leave_temple(w, { relics = {} }, "n5", { exit = 1, escaped = true })
    h.is_true(out.next_world == nil and not out.world_opened, "4 temples manquants : barque fermée")
    eq(#out.missing, 4, "temples restants")
    eq(state(w, "jungle_out"), "hidden", "barque toujours cachée")
    for _, id in ipairs({ "n1", "n2", "n4" }) do world_map.leave_temple(w, { relics = {} }, id, { escaped = true }) end
    out = world_map.leave_temple(w, { relics = {} }, "n3", { escaped = true })
    -- le dernier temple manquant réussi (pas forcément le n5) ouvre le passage
    eq(out.next_world and out.next_world.id, "souterrain", "monde 2 ouvert")
    h.is_true(out.world_opened, "passage ouvert")
    eq(state(w, "jungle_out"), "known", "barque de la jungle")
    eq(state(w, "souterrain_in"), "known", "barque du Souterrain")
    eq(state(w, "s1"), "known", "1er temple du Souterrain")
    eq(state(w, "s2"), "hidden", "les autres sous le brouillard")
    eq(world_map.find_node(w, "s1").world, "souterrain", "monde du temple")
    eq(world_map.world_of("s3").id, "souterrain", "world_of")
    h.is_true(world_map.gate_def("jungle_out").to == "souterrain", "passage")
    h.is_true(world_map.gate_def("n5") == nil, "un temple n'est pas un passage")
    out = world_map.leave_temple(w, { relics = {} }, "n5", { exit = 2 })
    h.is_true(out.next_world == nil, "annoncé une seule fois")
    -- Souterrain : dernier temple → l'escalier vers l'Égypte s'ouvre, une fois les 5 réussis (20/12/2026)
    for _, id in ipairs({ "s1", "s2", "s3", "s4" }) do world_map.leave_temple(w, { relics = {} }, id, { escaped = true }) end
    out = world_map.leave_temple(w, { relics = {} }, "s5", { exit = 1, escaped = true })
    eq(out.next_world and out.next_world.id, "egypte", "monde 3")
    h.is_true(out.world_opened, "Égypte ouverte")
    eq(state(w, "souterrain_out"), "known", "escalier du Souterrain visible")
    eq(state(w, "egypte_in"), "known", "escalier d'arrivée en Égypte")
    eq(state(w, "e1"), "known", "1er temple d'Égypte visible")
    -- Égypte : dernier monde (23/12/2026) : le dernier temple n'annonce plus de monde suivant
    for _, id in ipairs({ "e1", "e2", "e3", "e4" }) do world_map.leave_temple(w, { relics = {} }, id, { escaped = true }) end
    out = world_map.leave_temple(w, { relics = {} }, "e5", { exit = 1, escaped = true })
    eq(out.next_world, nil, "plus de monde après l'Égypte")
    h.is_true(not out.world_opened, "rien ne s'ouvre")
  end },
  { name = "carte : partie où le Souterrain était annoncé « à venir » : la barque s'ouvre au chargement", fn = function()
    local w = world_map.new_world(1)
    w.announced.souterrain = true
    world_map.upgrade(w)
    eq(state(w, "jungle_out"), "known", "barque visible")
    eq(state(w, "s1"), "known", "1er temple du Souterrain")
  end },
  { name = "carte : fragments remis en ordre au chargement, temple bonus de chaque monde (24/12/2026)", fn = function()
    local w = { world_seed = 7, current_node = "n1",
                nodes = { { id = "n1", state = "visited", difficulty = 1, temple_key = "n1" } } }
    world_map.upgrade(w)
    -- ancienne liste unique + temples dont le fragment est ramassé mais absent de la liste
    local prog = { relics = {}, fragments = { "n1", "n2" } }
    local temples = {}
    for _, k in ipairs({ "n3", "n4", "n5", "s1", "s2", "s3", "s4", "s5" }) do
      temples[#temples + 1] = { key = k, progress = { fragment_taken = true } }
    end
    world_map.repair_fragments(prog, temples)
    eq(world_map.fragments(prog, "jungle"), 5, "5 fragments de la jungle")
    eq(world_map.fragments(prog, "souterrain"), 5, "5 fragments du Souterrain")
    local seen = {}
    for _, wd in ipairs(world_map.data.worlds) do
      local id = world_map.reveal_hidden(w, prog, wd)
      if id then seen[id] = true end
    end
    h.is_true(seen.h1 and seen.h2 and not seen.h3, "temples bonus de la jungle et du Souterrain")
    eq(state(w, "h1"), "known", "h1 visible")
    world_map.repair_fragments(prog, temples)
    eq(world_map.fragments(prog, "jungle"), 5, "pas de doublon")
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
    eq(state(w, "h1"), "closed", "labyrinthe bonus fermé après la sortie")
    h.is_true(world_map.find_node(w, "h1").won, "réussi")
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
  { name = "carte : marche temple à temple (poussée vers un voisin, temple touché, demi-tour)", fn = function()
    -- 20/12/2026 : pousser en gros vers un temple voisin y emmène tout seul ; toucher un temple y va
    local MapWalker = require("src.world.map_walker")
    local W, H = 1019, 712
    local function route(a, b)
      local o = {}
      for i, q in ipairs(world_map.route(a, b)) do o[i] = { q[1] * W, q[2] * H } end
      return o
    end
    local function pos(id) local r = route(id, id == "s1" and "s2" or "s1") return r[1][1], r[1][2] end
    local paths = { { "souterrain_in", "s1" }, { "s1", "s2" }, { "s1", "s3" }, { "s2", "s3" }, { "s2", "s4" },
                    { "s3", "s4" }, { "s4", "s5" } }
    local function walk(w)
      for _ = 1, 10000 do local _, _, arr = w:advance(0.01, 200) if arr then return arr end end
    end
    -- depuis s1 : bas → la Fosse (s2, en bas à droite), droite → le Tombeau (s3)
    local w = MapWalker.new("s1")
    eq(w:pick(0.5, 0.86, paths, pos), "s2", "poussée vers le bas-droite")
    eq(w:pick(1, 0, paths, pos), "s3", "poussée à droite")
    eq(w:pick(0, -1, paths, pos), nil, "rien vers le haut")
    h.is_true(w:go("s2", route), "départ")
    eq(walk(w), "s2", "arrivé à la Fosse sans tenir la direction")
    -- plus court chemin : de s1 au Repaire (s5)
    local hop, at, n = nil, "s1", 0
    repeat hop = MapWalker.next_hop(paths, at, "s5"); if hop then at, n = hop, n + 1 end until not hop
    eq(at, "s5", "le Repaire est atteint")
    eq(n, 3, "en trois étapes (s1 → s2/s3 → s4 → s5)")
    eq(MapWalker.next_hop(paths, "s1", "h2"), nil, "temple sans chemin : rien")
    -- demi-tour à mi-chemin
    w = MapWalker.new("s1")
    w:go("s3", route)
    w:advance(0.2, 200)
    w:reverse()
    eq(walk(w), "s1", "demi-tour : retour au Sanctuaire")
  end },
  { name = "carte Souterrain : chaque chemin est praticable au joystick, arrêt aux temples traversés", fn = function()
    -- 18/12/2026 : la Fosse aux Puces Royales (s2) était hors d'atteinte. Le pilote pousse le long du
    -- tracé ; le chemin s3–s4 passe devant s2, où le chat s'arrête.
    local MapWalker = require("src.world.map_walker")
    local function route(a, b)
      local o = {}
      for i, q in ipairs(world_map.route(a, b)) do o[i] = { q[1] * 1019, q[2] * 712 } end
      return o
    end
    local paths = { { "souterrain_in", "s1" }, { "s1", "s2" }, { "s1", "s3" }, { "s2", "s3" }, { "s2", "s4" },
                    { "s3", "s4" }, { "s4", "s5" }, { "s5", "h2" } }
    local function steer(pts, x, y)
      local best, bi, bf = math.huge, 2, 0
      for i = 2, #pts do
        local ax, ay, dx, dy = pts[i - 1][1], pts[i - 1][2], pts[i][1] - pts[i - 1][1], pts[i][2] - pts[i - 1][2]
        local L = dx * dx + dy * dy
        local f = L > 0 and math.max(0, math.min(1, ((x - ax) * dx + (y - ay) * dy) / L)) or 0
        local d = (ax + dx * f - x) ^ 2 + (ay + dy * f - y) ^ 2
        if d < best - 1e-6 then best, bi, bf = d, i, f end
      end
      if bf > 0.98 and bi < #pts then bi = bi + 1 end
      local dx, dy = pts[bi][1] - pts[bi - 1][1], pts[bi][2] - pts[bi - 1][2]
      local L = math.sqrt(dx * dx + dy * dy)
      return dx / L, dy / L
    end
    local function walk(a, b)
      local pts, w = route(a, b), MapWalker.new(a)
      for _ = 1, 20000 do
        local x, y = w:position(function() return pts[1][1], pts[1][2] end)
        local ix, iy = steer(pts, x, y)
        local _, _, arr = w:update(0.01, ix, iy, paths, route, 60)
        if arr then return arr end
      end
    end
    for _, p in ipairs(paths) do
      for d = 1, 2 do
        local a, b = p[d], p[3 - d]
        local expect = ((a == "s3" and b == "s4") or (a == "s4" and b == "s3")) and "s2" or b
        eq(walk(a, b), expect, a .. " → " .. b)
      end
    end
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
  { name = "étagère : un étage par monde, artefacts dans l'ordre des visites de chaque monde", fn = function()
    local shelf = require("src.progression.artifact_shelf")
    eq(shelf.resolve(0).id, "golden_yarn", "jungle, 1er labyrinthe : pelote")
    eq(shelf.resolve(4, "jungle").id, "golden_cat_tree", "jungle, 5e : arbre à chat")
    eq(shelf.resolve(0, "souterrain").id, "silver_maneki", "Souterrain, 1er donjon : maneki-neko")
    eq(shelf.resolve(1, "souterrain").id, "silver_egypt_cat", "Souterrain, 2e donjon : chat égyptien")
    eq(shelf.resolve(2, "souterrain").id, "silver_sleeping_cat", "Souterrain, 3e donjon : chat endormi")
    eq(shelf.resolve(3, "souterrain").id, "silver_scholar_cat", "Souterrain, 4e donjon : chat érudit")
    eq(shelf.resolve(4, "souterrain").id, "silver_surfer_cat", "Souterrain, 5e donjon : chat surfeur")
    eq(shelf.resolve(0, "egypte").id, "royal_cushion", "Égypte, 1er temple : coussin royal (21/12/2026)")
    eq(shelf.resolve(1, "egypte").id, "crystal_fish", "Égypte, 2e temple : poisson de cristal")
    eq(shelf.resolve(2, "egypte").id, "crystal_egypt_cat", "Égypte, 3e temple : chat égyptien de cristal")
    eq(shelf.resolve(3, "egypte").id, "crystal_mouse", "Égypte, 4e temple : souris mécanique de cristal")
    eq(shelf.resolve(4, "egypte").id, "crystal_bowl", "Égypte, 5e temple : gamelle de cristal")
    local temples = {
      { key = "n1", progress = { artifact_taken = true } },
      { key = "h1", progress = { artifact_taken = true } },              -- bonus : pas d'artefact
      { key = "n3", progress = { artifact_taken = true } },
      { key = "s1", progress = { artifact_taken = true } },              -- 1er donjon du Souterrain
      { key = "n2", progress = {} },                                     -- pas encore rapporté
    }
    local floors = shelf.collected(temples, world_map.node_def)
    eq(#floors, 2, "deux étages : jungle et Souterrain")
    eq(floors[1].world.id, "jungle", "jungle en haut")
    eq(#floors[1].items, 2, "deux artefacts de la jungle")
    eq(floors[1].items[2].def.id, "golden_bowl", "2e de la jungle : gamelle")
    eq(floors[2].world.id, "souterrain", "Souterrain dessous")
    eq(floors[2].items[1].def.id, "silver_maneki", "1er du Souterrain : maneki-neko")
    eq(floors[2].items[1].key, "s1", "temple du maneki-neko")
  end },
  { name = "labyrinthe bonus : une seule tentative, grisé après la sortie comme après l'éboulement", fn = function()
    for _, info in ipairs({ { escaped = true }, {}, { quit = true } }) do
      local w = world_map.new_world(3)
      local prog = { relics = {}, badges_lost = {} }
      world_map.find_node(w, "h1").state = "known"
      local out = world_map.leave_temple(w, prog, "h1", info)
      eq(state(w, "h1"), "closed", "fermé")
      eq(out.closed, "h1", "annoncé sur la carte")
      eq(world_map.find_node(w, "h1").won == true, info.escaped == true, "réussi seulement avec le trésor")
      -- les 5 fragments ne le rouvrent pas
      prog.fragments = { jungle = { 1, 2, 3, 4, 5 } }
      world_map.leave_temple(w, prog, "n1", {})
      eq(state(w, "h1"), "closed", "reste fermé")
    end
  end },
}


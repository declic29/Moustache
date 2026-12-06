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
}

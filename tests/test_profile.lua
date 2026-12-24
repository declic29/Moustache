local h = require("tests.helpers")
local Memory = require("src.save.backend_memory")
local Profile = require("src.progression.profile")
local Settings = require("src.progression.settings")
local generator = require("src.gen.generator")
local world_map = require("src.world.world_map")

return {
  { name = "nouvelle partie, temple généré une fois puis relu à l'identique", fn = function()
    local mem = Memory.new()
    local p = Profile.new(mem:as_backend(), "test")
    h.is_true(p:new_game(123456), "nouvelle partie")
    local t = p:temple_for_node("n1")
    local expected = generator.fingerprint(generator.generate(world_map.temple_seed(123456, "n1"), 1))
    h.is_true(generator.fingerprint(t) == expected, "temple conforme à la seed")
    local p2 = Profile.new(mem:as_backend(), "test")
    h.is_true(p2:load(), "rechargement")
    local t2 = p2:temple_for_node("n1")
    h.is_true(generator.fingerprint(t2) == expected, "temple relu identique")
  end },
  { name = "un temple découvert n'est jamais régénéré", fn = function()
    local mem = Memory.new()
    local p = Profile.new(mem:as_backend(), "test")
    p:new_game(42)
    local _, entry = p:temple_for_node("n1")
    -- On altère la structure stockée : si le jeu régénérait, l'altération disparaîtrait
    local raw = entry.structure.tiles
    entry.structure.tiles = raw:sub(1, 1) .. string.char((raw:byte(2) + 1) % 6) .. raw:sub(3)
    p:save()
    local p2 = Profile.new(mem:as_backend(), "test"); p2:load()
    local t2 = p2:temple_for_node("n1")
    h.is_true(t2.tiles[2] == (raw:byte(2) + 1) % 6, "la structure sauvegardée fait foi")
  end },
  { name = "cases explorées conservées", fn = function()
    local mem = Memory.new()
    local p = Profile.new(mem:as_backend(), "test")
    p:new_game(7)
    local t, entry = p:temple_for_node("n1")
    local mask = p:explored_mask(entry, t.size)
    mask[5], mask[100] = true, true
    p:store_explored(entry, mask, t.size); p:save()
    local p2 = Profile.new(mem:as_backend(), "test"); p2:load()
    local t2, e2 = p2:temple_for_node("n1")
    local m2 = p2:explored_mask(e2, t2.size)
    h.is_true(m2[5] and m2[100] and not m2[6], "masque relu")
  end },
  { name = "reprise d'un run : instantané à usage unique", fn = function()
    local mem = Memory.new()
    local p = Profile.new(mem:as_backend(), "test")
    p:new_game(9); p:temple_for_node("n1")
    p:write_suspend({ temple_key = "n1", phase = "exploration", player = { x = 40.5, y = 60, facing = 3 } })
    local p2 = Profile.new(mem:as_backend(), "test"); p2:load()
    local s = p2:consume_suspend()
    h.is_true(s and s.player.x == 40.5 and s.player.facing == 3, "instantané relu")
    local p3 = Profile.new(mem:as_backend(), "test"); p3:load()
    h.is_true(p3:pending_suspend() == nil, "instantané consommé")
  end },
  { name = "nouvelle partie : l'ancienne reste en sauvegarde de secours", fn = function()
    local mem = Memory.new()
    local p = Profile.new(mem:as_backend(), "test")
    p:new_game(1); p:temple_for_node("n1"); p:save()
    p:new_game(2)
    h.is_true(p.data.world.world_seed == 2, "nouvelle partie")
    local found = false
    for _, name in ipairs(p.store:list_backups()) do
      local _, data = p.store:read_slot("save/backups/" .. name)
      if type(data) == "table" and data.world and data.world.world_seed == 1 then found = true end
    end
    h.is_true(found, "ancienne partie disponible en secours")
  end },
  { name = "réglages séparés et valeurs par défaut si corrompus", fn = function()
    local mem = Memory.new()
    local s = Settings.new(mem:as_backend()); s:load()
    s:set("lighting_preset", 2)
    local s2 = Settings.new(mem:as_backend()); s2:load()
    h.is_true(s2:get("lighting_preset") == 2, "réglage relu")
    mem.files["save/settings_A.sav"] = "abîmé"; mem.files["save/settings_B.sav"] = nil
    local s3 = Settings.new(mem:as_backend()); s3:load()
    h.is_true(s3:get("lighting_preset") == 1, "valeur par défaut")
  end },
  { name = "labyrinthe bonus de l'ancien réglage (60 s) jamais terminé : refait en 2 minutes, sauf s'il est fermé", fn = function()
    local mem = Memory.new()
    local p = Profile.new(mem:as_backend(), "test")
    p:new_game(77)
    local node = world_map.find_node(p.data.world, "h1")
    node.state = "known"
    local t, entry = p:temple_for_node("h1")
    h.is_true(t.bonus and t.collapse_plan.countdown == 120, "2 minutes")
    h.is_true(entry.bonus_version == generator.BONUS_VERSION, "version notée")
    entry.bonus_version = nil -- comme une partie d'avant le 17/12/2026
    p:save()
    local p2 = Profile.new(mem:as_backend(), "test"); p2:load()
    local _, e2 = p2:temple_for_node("h1")
    h.is_true(e2 ~= entry and e2.bonus_version == generator.BONUS_VERSION, "refait")
    -- fermé : jamais refait
    e2.bonus_version = nil
    world_map.find_node(p2.data.world, "h1").state = "closed"
    p2:save()
    local p3 = Profile.new(mem:as_backend(), "test"); p3:load()
    local _, e3 = p3:temple_for_node("h1")
    h.is_true(e3.bonus_version == nil, "fermé : gardé tel quel")
  end },
  { name = "Souterrain : temples générés, vies comptées à part de la jungle", fn = function()
    local mem = Memory.new()
    local p = Profile.new(mem:as_backend(), "test")
    p:new_game(9)
    for _, id in ipairs({ "n1", "n2", "n3", "n4" }) do world_map.find_node(p.data.world, id).state = "done" end
    world_map.leave_temple(p.data.world, p.data.progression, "n5", { exit = 1, escaped = true })
    h.is_true(p:travel("souterrain_in"), "barque du Souterrain")
    local t = p:temple_for_node("s1")
    h.is_true(t ~= nil and t.difficulty == 2, "temple s1 généré (difficulté 2)")
    h.is_true(p:lives("souterrain", 9) == 9 and p:lose_life("jungle", 9) == 8, "vies séparées")
    h.is_true(p:lives("souterrain", 9) == 9, "le Souterrain garde ses 9 vies")
  end },
  { name = "Souterrain : labyrinthes du donjon (ni rivière, ni serpent, ni scorpion), anciens refaits", fn = function()
    local mem = Memory.new()
    local p = Profile.new(mem:as_backend(), "test")
    p:new_game(31)
    world_map.leave_temple(p.data.world, p.data.progression, "n5", { exit = 1, escaped = true })
    local t, entry = p:temple_for_node("s1")
    h.is_true(t.world == nil or t.world == "souterrain", "monde noté")
    h.is_true(#t.rivers == 0, "ni rivière")
    for _, c in ipairs(t.creatures) do h.is_true(c.kind == "skeleton" or c.kind == "spider", "seulement des squelettes et des araignées") end
    h.is_true(entry.world_rules == 3, "règles du monde notées")
    entry.world_rules = nil -- comme un temple généré avant le 17/12/2026
    p:save()
    local p2 = Profile.new(mem:as_backend(), "test"); p2:load()
    local _, e2 = p2:temple_for_node("s1")
    h.is_true(e2.world_rules == 3, "refait avec les règles du Souterrain")
    -- la jungle n'est pas concernée
    local _, ej = p2:temple_for_node("n1")
    h.is_true(ej.world_rules == nil, "jungle : règles d'origine")
  end },
  { name = "Égypte : temples de grès sans rivière, anciens pas terminés refaits, Souterrain gardé (21/12/2026)", fn = function()
    local mem = Memory.new()
    local p = Profile.new(mem:as_backend(), "test")
    p:new_game(47)
    local t, entry = p:temple_for_node("e1")
    h.is_true(t ~= nil and #t.rivers == 0, "temple d'Égypte sans rivière")
    h.is_true(entry.world_rules == 5, "règles de l'Égypte notées")
    for _, c in ipairs(t.creatures) do h.is_true(c.kind == "scorpion" or c.kind == "mummy", "scorpions et momies") end
    for _, tr in ipairs(t.traps) do h.is_true(tr.kind == "flames", "seulement des bouches à flammes (ni piège à loup ni pics)") end
    local _, es = p:temple_for_node("s1")
    h.is_true(es.world_rules == 3, "Souterrain : ses règles")
    entry.world_rules = 3 -- comme un temple d'Égypte généré avec les règles de la jungle
    local _, e2 = p:temple_for_node("e2")
    e2.world_rules = 3; e2.progress.artifact_taken = true -- terminé : gardé
    p:save()
    local p2 = Profile.new(mem:as_backend(), "test"); p2:load()
    local _, r1 = p2:temple_for_node("e1")
    h.is_true(r1.world_rules == 5, "pas terminé : refait")
    local _, r2 = p2:temple_for_node("e2")
    h.is_true(r2.world_rules == 3, "terminé : gardé tel quel")
    local _, rs = p2:temple_for_node("s1")
    h.is_true(rs.world_rules == 3, "Souterrain pas refait")
  end },
}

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
}

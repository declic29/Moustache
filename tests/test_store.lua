local h = require("tests.helpers")
local Store = require("src.save.store")
local Memory = require("src.save.backend_memory")

local function make(mem, extra)
  local opts = { backend = mem:as_backend(), name = "profile", dir = "save",
                 validate = function(d) return type(d.gold) == "number", "or manquant" end }
  for k, v in pairs(extra or {}) do opts[k] = v end
  return Store.new(opts)
end

return {
  { name = "écritures alternées A/B et rechargement de la plus récente", fn = function()
    local mem = Memory.new()
    local s = make(mem)
    h.is_true(s:save({ format = 1, gold = 1 }), "save 1")
    h.is_true(s:save({ format = 1, gold = 2 }), "save 2")
    h.is_true(mem.files["save/profile_A.sav"] and mem.files["save/profile_B.sav"], "deux emplacements")
    local data, info = make(mem):load()
    h.is_true(data.gold == 2 and info.seq == 2, "dernière version chargée")
  end },
  { name = "fichier tronqué à 0 %, 50 %, 99 % → emplacement précédent", fn = function()
    for _, ratio in ipairs({ 0, 0.5, 0.99 }) do
      local mem = Memory.new()
      local s = make(mem)
      s:save({ format = 1, gold = 1 }) -- A
      s:save({ format = 1, gold = 2 }) -- B
      local full = mem.files["save/profile_B.sav"]
      mem.files["save/profile_B.sav"] = full:sub(1, math.floor(#full * ratio))
      local data = make(mem):load()
      h.is_true(data and data.gold == 1, "repli sur A attendu pour " .. ratio)
    end
  end },
  { name = "empreinte altérée → rejet et quarantaine (jamais de suppression)", fn = function()
    local mem = Memory.new()
    local s = make(mem)
    s:save({ format = 1, gold = 1 }); s:save({ format = 1, gold = 2 })
    mem.files["save/profile_B.sav"] = mem.files["save/profile_B.sav"]:gsub("gold=2", "gold=9")
    local data = make(mem):load()
    h.is_true(data.gold == 1, "repli sur A")
    h.is_true(#mem:list("save/corrupted") == 1, "fichier en quarantaine")
  end },
  { name = "la sauvegarde suivante écrit dans l'emplacement corrompu, pas dans le bon", fn = function()
    local mem = Memory.new()
    local s = make(mem)
    s:save({ format = 1, gold = 1 }); s:save({ format = 1, gold = 2 })
    mem.files["save/profile_B.sav"] = "abîmé"
    local s2 = make(mem)
    s2:load()
    local good_a = mem.files["save/profile_A.sav"]
    h.is_true(s2:save({ format = 1, gold = 3 }), "save")
    h.is_true(mem.files["save/profile_A.sav"] == good_a, "A intact")
    h.is_true(make(mem):load().gold == 3, "nouvelle version lisible")
  end },
  { name = "les deux emplacements corrompus → sauvegarde de secours", fn = function()
    local mem = Memory.new()
    local s = make(mem)
    s:save({ format = 1, gold = 5 }); s:backup()
    s:save({ format = 1, gold = 6 })
    mem.files["save/profile_A.sav"] = "x"; mem.files["save/profile_B.sav"] = "y"
    local data, info = make(mem):load()
    h.is_true(data and data.gold == 5 and info.restored, "restauration depuis le secours")
  end },
  { name = "rotation des secours (3 plus récents)", fn = function()
    local mem = Memory.new()
    local s = make(mem)
    for i = 1, 6 do s:save({ format = 1, gold = i }); s:backup() end
    h.is_true(#s:list_backups() == 3, "3 secours conservés")
  end },
  { name = "écriture impossible → échec signalé, ancienne version intacte", fn = function()
    local mem = Memory.new()
    local s = make(mem)
    s:save({ format = 1, gold = 1 })
    mem.fail_writes = true
    local ok = s:save({ format = 1, gold = 2 })
    h.is_true(not ok, "échec signalé")
    mem.fail_writes = false
    h.is_true(make(mem):load().gold == 1, "ancienne version lisible")
  end },
  { name = "données invalides refusées à l'écriture", fn = function()
    local s = make(Memory.new())
    h.is_true(not s:save({ format = 1 }), "refus attendu")
  end },
  { name = "format plus récent → chargement refusé et aucune écriture", fn = function()
    local mem = Memory.new()
    make(mem, { current = 5, steps = {} }):save({ format = 5, gold = 1 })
    local s = make(mem, { current = 1 })
    local data, info = s:load()
    h.is_true(data == nil and info.future, "refus attendu")
    h.is_true(not s:save({ format = 1, gold = 0 }), "écriture bloquée")
    h.is_true(#mem:list("save/corrupted") == 0, "pas de quarantaine pour une version future")
  end },
  { name = "migration v1 → v2 appliquée au chargement", fn = function()
    local mem = Memory.new()
    make(mem, { current = 1 }):save({ format = 1, gold = 3 })
    local steps = { [1] = function(d) d.relics = {}; return d end }
    local data = make(mem, { current = 2, steps = steps }):load()
    h.is_true(data.format == 2 and type(data.relics) == "table" and data.gold == 3, "migration")
  end },
}

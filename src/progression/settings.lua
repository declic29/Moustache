-- src/progression/settings.lua — Réglages du joueur, séparés de la progression (SAVE_SYSTEM.md §4.2) :
-- une corruption de l'un n'affecte jamais l'autre. Fichier invalide → valeurs par défaut.
local Store = require("src.save.store")
local schema = require("src.save.schema")

local Settings = {}
Settings.__index = Settings

local DEFAULTS = {
  format = 1,
  lighting_preset = 1,
  debug_overlay = false,
  music_volume = 1.0,   -- musiques (15/12/2026 ; réglage complet en Mission 10)
  sfx_volume = 1.0,
  muted = false,        -- tous les sons coupés (menu pause, 07/12/2026)
  vibrations = true,    -- vibrations du téléphone (héros touché, porte qui s'ouvre), 24/12/2026
  pad_bindings = "",    -- boutons de la manette, ex. « interact=a,item_1=x » (Options manette, 16/12/2026)
}

function Settings.new(backend)
  local self = setmetatable({}, Settings)
  self.store = Store.new({ backend = backend, name = "settings", dir = "save",
                           validate = schema.settings, max_backups = 0 })
  self.values = {}
  for k, v in pairs(DEFAULTS) do self.values[k] = v end -- copie : l'ordre est sans effet
  return self
end

function Settings:load()
  local data = self.store:load()
  if data then
    for k, v in pairs(data) do
      if DEFAULTS[k] ~= nil and type(v) == type(DEFAULTS[k]) then self.values[k] = v end
    end
  end
end

function Settings:get(key) return self.values[key] end

function Settings:set(key, value)
  self.values[key] = value
  self.store:save(self.values)
end

return Settings

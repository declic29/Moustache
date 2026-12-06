-- src/audio/sfx.lua — Bruitages (data/audio.lua). Chargés à la première demande, joués en copie
-- pour pouvoir se chevaucher (plusieurs pièces de suite). Sans périphérique audio (tests, serveur),
-- rien ne se passe : le jeu ne doit jamais s'arrêter pour un son.
local cfg = require("data.audio")

local sfx = {}
local sources = {}

local function volume_setting()
  local ok, session = pcall(require, "src.progression.session")
  local v = ok and session.settings and session.settings:get("sfx_volume")
  return type(v) == "number" and v or 1
end

local function source(name)
  if sources[name] ~= nil then return sources[name] end
  local def = cfg.sfx[name]
  local src = false
  if def and love.audio and love.filesystem.getInfo(def.file, "file") then
    local ok, s = pcall(love.audio.newSource, def.file, "static")
    if ok then src = s end
  end
  sources[name] = src
  return src
end

function sfx.play(name)
  local base = source(name)
  if not base then return end
  local ok, s = pcall(base.clone, base)
  if not ok then return end
  s:setVolume((cfg.sfx[name].volume or 1) * volume_setting())
  pcall(s.play, s)
end

return sfx

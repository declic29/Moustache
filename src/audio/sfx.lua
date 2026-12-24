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

-- gain (facultatif, 22/12/2026) : volume en plus, de 0 à 1 (ex. un son lointain plus faible)
function sfx.play(name, gain)
  local base = source(name)
  if not base then return end
  local ok, s = pcall(base.clone, base)
  if not ok then return end
  s:setVolume((cfg.sfx[name].volume or 1) * (gain or 1) * volume_setting())
  pcall(s.play, s)
  return s -- 24/12/2026 : pour pouvoir l'arrêter (paroles du marchand quand on ferme le Marché)
end

-- Bruitage en boucle (pas du héros, 17/12/2026) : appelé à chaque image avec playing = vrai tant que
-- le son doit durer ; il est mis en pause dès que playing est faux (et reprend où il en était).
-- pitch : vitesse de lecture (pas plus rapides quand le héros va plus vite).
local loops = {}
function sfx.loop(name, playing, pitch)
  local s = loops[name]
  if s == nil then
    if not playing then return end
    local base = source(name)
    s = false
    if base then
      local ok, c = pcall(base.clone, base)
      if ok then s = c; pcall(s.setLooping, s, true) end
    end
    loops[name] = s
  end
  if not s then return end
  if playing then
    s:setVolume((cfg.sfx[name].volume or 1) * volume_setting())
    pcall(s.setPitch, s, pitch or 1)
    if not s:isPlaying() then pcall(s.play, s) end
  elseif s:isPlaying() then
    pcall(s.pause, s)
  end
end

-- Coupe toutes les boucles (pause, changement de scène)
function sfx.stop_loops()
  for _, s in pairs(loops) do
    if s and s:isPlaying() then pcall(s.pause, s) end
  end
end

return sfx

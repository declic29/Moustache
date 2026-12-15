-- src/audio/music.lua — Musiques (15/12/2026 ; l'audio complet reste prévu en Mission 10).
-- La scène active « demande » un morceau à chaque image (music.want) ; tant qu'il est demandé, il
-- continue sans redémarrer (même après une vie perdue, qui recrée la scène). Plus demandé pendant
-- 0,3 s (carte, écran titre…) : fondu de sortie. Morceaux en boucle, lus en flux (« stream »).
-- Volume : data/audio.lua × réglage « music_volume » × coupure générale (menu pause).
-- Sans périphérique audio (tests, serveur), rien ne se passe.
local cfg = require("data.audio")

local music = {}
local current = nil          -- { name, src, gain }
local wanted, since, level = nil, math.huge, 1
local FADE_OUT, FADE_IN, HOLD = 0.8, 1.2, 0.3

local function setting()
  local ok, session = pcall(require, "src.progression.session")
  local v = ok and session.settings and session.settings:get("music_volume")
  return type(v) == "number" and v or 1
end

-- name : morceau de data/audio.lua (music) ; volume : 0 à 1 (ex. plus bas pendant la pause)
function music.want(name, volume)
  wanted, since, level = name, 0, volume or 1
end

-- Garde le morceau en cours (menus par-dessus le jeu), à un volume réduit
function music.hold(volume)
  if current then music.want(current.name, volume) end
end

function music.update(dt)
  since = since + dt
  local target = since < HOLD and wanted or nil
  if current and current.name ~= target then
    current.gain = current.gain - dt / FADE_OUT
    if current.gain <= 0 then
      pcall(current.src.stop, current.src)
      current = nil
    end
  elseif not current and target then
    local def = cfg.music and cfg.music[target]
    if def and love.audio and love.filesystem.getInfo(def.file, "file") then
      local ok, src = pcall(love.audio.newSource, def.file, "stream")
      if ok then
        src:setLooping(true)
        src:setVolume(0)
        pcall(src.play, src)
        current = { name = target, src = src, gain = 0 }
      end
    end
  elseif current then
    local goal = level
    if current.gain < goal then current.gain = math.min(goal, current.gain + dt / FADE_IN)
    else current.gain = math.max(goal, current.gain - dt / FADE_OUT) end
  end
  if current then
    current.src:setVolume(math.max(0, current.gain) * (cfg.music[current.name].volume or 1) * setting())
  end
end

function music.playing() return current and current.name end

return music

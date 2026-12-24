-- src/platform/haptics.lua — Vibrations du téléphone (24/12/2026, demande du développeur) : quand le
-- héros est touché et quand une porte s'ouvre. Seulement sur Android et iOS (love.system.vibrate) ;
-- réglage « Vibrations » du menu pause (activées par défaut).
local haptics = {}

local DURATION = { hit = 0.12, door = 0.07, big = 0.25 } -- secondes
local GAP = 0.18 -- s : pas deux vibrations collées (poison qui pique plusieurs fois)
local last = -1

function haptics.supported()
  local os = love.system and love.system.getOS and love.system.getOS()
  return os == "Android" or os == "iOS"
end

function haptics.enabled()
  local ok, session = pcall(require, "src.progression.session")
  local v = ok and session.settings and session.settings:get("vibrations")
  return v ~= false
end

-- kind : "hit" (héros touché), "door" (porte qui s'ouvre), "big" (grande porte, mur qui s'écroule)
function haptics.pulse(kind)
  if not (haptics.supported() and haptics.enabled() and love.system.vibrate) then return end
  local now = love.timer.getTime()
  if now - last < GAP then return end
  last = now
  pcall(love.system.vibrate, DURATION[kind] or DURATION.hit)
end

return haptics

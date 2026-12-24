-- src/ui/text.lua — Polices de l'interface, dimensionnées en millimètres physiques.
-- Provisoire : police par défaut de LÖVE. La police bitmap pixel art viendra en Mission 11.
local display = require("src.platform.display")

local text = {}

-- Taille cible en mm et minimum en unités (lisibilité sur bureau, où la densité est faible).
local SIZES = {
  small  = { mm = 2.4, min = 13 },
  normal = { mm = 3.0, min = 16 },
  title  = { mm = 6.0, min = 30 },
}

local fonts = {}

function text.refresh()
  for name, spec in pairs(SIZES) do -- ordre sans importance ici
    local size = math.max(spec.min, math.floor(display.mm(spec.mm) + 0.5))
    fonts[name] = love.graphics.newFont(size)
  end
end

function text.get(name)
  return fonts[name] or fonts.normal
end

-- Police réduite pour l'affichage tête haute (20/12/2026, display.ui_scale) ; identique à text.get à 1
local scaled = {}
function text.scaled(name, s)
  if not s or s >= 0.999 then return text.get(name) end
  local spec = SIZES[name] or SIZES.normal
  local size = math.max(11, math.floor(display.mm(spec.mm) * s + 0.5))
  local key = name .. ":" .. size
  if not scaled[key] then scaled[key] = love.graphics.newFont(size) end
  return scaled[key]
end

return text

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

return text

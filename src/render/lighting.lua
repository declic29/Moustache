-- src/render/lighting.lua — Obscurité et lumières (ART_DIRECTION.md §8).
-- Un canvas à la résolution logique est rempli de la couleur ambiante, les lumières y sont ajoutées,
-- puis il est appliqué au monde en mode multiplicatif. Texture de lumière à paliers (pixel art).
local display = require("src.platform.display")

local Lighting = {}
Lighting.__index = Lighting

-- Préréglages d'ambiance (le réglage « sombre » préfigure les zones obscures de la Mission 07)
Lighting.PRESETS = {
  { name = "Lumière : normale", ambient = { 0.58, 0.56, 0.62 } },
  { name = "Lumière : sombre", ambient = { 0.10, 0.09, 0.14 } },
  { name = "Lumière : désactivée", ambient = nil },
}

function Lighting.new(light_image)
  local self = setmetatable({}, Lighting)
  self.light_image = light_image
  self.light_radius = light_image:getWidth() / 2
  self.lights = {}
  self.count = 0
  self.preset = 1
  return self
end

function Lighting:enabled()
  return Lighting.PRESETS[self.preset].ambient ~= nil
end

function Lighting:cycle_preset()
  self.preset = self.preset % #Lighting.PRESETS + 1
  return Lighting.PRESETS[self.preset].name
end

function Lighting:preset_name()
  return Lighting.PRESETS[self.preset].name
end

function Lighting:ensure_canvas()
  local w, h = display.logical_w, display.logical_h
  if not self.canvas or self.canvas:getWidth() ~= w or self.canvas:getHeight() ~= h then
    if self.canvas then self.canvas:release() end
    self.canvas = love.graphics.newCanvas(w, h, { dpiscale = 1 })
  end
end

-- Les lumières sont réutilisées d'une image à l'autre (pas d'allocation par image)
function Lighting:begin_frame()
  self.count = 0
end

function Lighting:add(x, y, radius, r, g, b)
  self.count = self.count + 1
  local l = self.lights[self.count]
  if not l then
    l = {}
    self.lights[self.count] = l
  end
  l.x, l.y, l.radius, l.r, l.g, l.b = x, y, radius, r or 1, g or 1, b or 1
end

-- À appeler pendant le dessin du monde (canvas du monde actif), après tous les éléments éclairés.
function Lighting:apply()
  if not self:enabled() then return end
  self:ensure_canvas()
  local lg = love.graphics
  local ambient = Lighting.PRESETS[self.preset].ambient
  local world_canvas = lg.getCanvas()
  lg.push("all")
  lg.setCanvas(self.canvas)
  lg.origin()
  lg.clear(ambient[1], ambient[2], ambient[3], 1)
  lg.setBlendMode("add")
  for i = 1, self.count do
    local l = self.lights[i]
    local s = l.radius / self.light_radius
    lg.setColor(l.r, l.g, l.b, 1)
    lg.draw(self.light_image, math.floor(l.x - l.radius), math.floor(l.y - l.radius), 0, s, s)
  end
  lg.setCanvas(world_canvas)
  lg.setBlendMode("multiply", "premultiplied")
  lg.setColor(1, 1, 1, 1)
  lg.draw(self.canvas, 0, 0)
  lg.pop()
end

return Lighting

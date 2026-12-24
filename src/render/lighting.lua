-- src/render/lighting.lua — Obscurité et lumières (ART_DIRECTION.md §8).
-- Un canvas à la résolution logique est rempli de la couleur ambiante, les lumières y sont ajoutées,
-- puis il est appliqué au monde en mode multiplicatif. Texture de lumière à paliers (pixel art).
local display = require("src.platform.display")

local Lighting = {}
Lighting.__index = Lighting

-- Préréglages d'ambiance (le réglage « sombre » préfigure les zones obscures de la Mission 07)
Lighting.PRESETS = {
  { name = "Lumière : normale", ambient = { 0.62, 0.66, 0.58 } },
  { name = "Lumière : sombre", ambient = { 0.12, 0.15, 0.12 } },
  { name = "Lumière : désactivée", ambient = nil },
}

-- Pleine lumière (épée lumineuse, 18/12/2026) : lumière ambiante presque blanche
Lighting.FULL = { 0.92, 0.94, 0.98 }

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
  local fog = self.fog
  if fog then
    -- Brouillard (06/12/2026) : les lumières n'éclairent que les zones déjà vues (masque), puis
    -- lumière ambiante : presque noire partout, éclairée dans les zones découvertes.
    -- Image du masque : 1 pixel par case, blanc = vu, lissée (bords adoucis).
    -- épée lumineuse (18/12/2026) : les zones découvertes sont en pleine lumière
    local d, e = fog.dark, self.full_light and Lighting.FULL or fog.explored
    local fx, fy = math.floor(-fog.cam_x), math.floor(-fog.cam_y)
    lg.clear(0, 0, 0, 1)
    lg.setBlendMode("add")
    for i = 1, self.count do
      local l = self.lights[i]
      local s = l.radius / self.light_radius
      lg.setColor(l.r, l.g, l.b, 1)
      lg.draw(self.light_image, math.floor(l.x - l.radius), math.floor(l.y - l.radius), 0, s, s)
    end
    lg.setBlendMode("multiply", "premultiplied")
    lg.setColor(1, 1, 1, 1)
    lg.draw(fog.image, fx, fy, 0, fog.ts, fog.ts)
    lg.setBlendMode("add")
    lg.setColor(d[1], d[2], d[3], 1)
    lg.rectangle("fill", 0, 0, self.canvas:getWidth(), self.canvas:getHeight())
    lg.setColor(e[1] - d[1], e[2] - d[2], e[3] - d[3], 1)
    lg.draw(fog.image, fx, fy, 0, fog.ts, fog.ts)
    lg.setCanvas(world_canvas)
    lg.setBlendMode("multiply", "premultiplied")
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.canvas, 0, 0)
    lg.pop()
    return
  end
  if self.full_light then ambient = Lighting.FULL end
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

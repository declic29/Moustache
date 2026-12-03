-- src/render/camera.lua — Caméra 2D : suit une cible, bornée à la carte, secousse d'écran.
-- Position arrondie au pixel logique pour éviter le scintillement.
local Camera = {}
Camera.__index = Camera

function Camera.new()
  return setmetatable({ x = 0, y = 0, shake_amplitude = 0, shake_time = 0, shake_duration = 0,
                        shake_x = 0, shake_y = 0 }, Camera)
end

-- Secousse : amplitude en pixels logiques, durée en secondes (décroissance linéaire).
-- Désactivable pour l'accessibilité (option prévue en Mission 11).
function Camera:shake(amplitude, duration)
  if amplitude >= self.shake_amplitude * (self.shake_time / math.max(self.shake_duration, 1e-6)) then
    self.shake_amplitude, self.shake_duration, self.shake_time = amplitude, duration, duration
  end
end

function Camera:update(dt)
  if self.shake_time > 0 then
    self.shake_time = math.max(0, self.shake_time - dt)
    local a = self.shake_amplitude * self.shake_time / self.shake_duration
    -- Effet visuel uniquement : un tirage non déterministe est acceptable ici
    self.shake_x = math.floor((love.math.random() * 2 - 1) * a + 0.5)
    self.shake_y = math.floor((love.math.random() * 2 - 1) * a + 0.5)
  else
    self.shake_x, self.shake_y = 0, 0
  end
end

-- Centre la vue (view_w × view_h, pixels logiques) sur (tx, ty), bornée au monde (world_w × world_h).
-- Si le monde est plus petit que la vue, il est centré.
function Camera:follow(tx, ty, view_w, view_h, world_w, world_h)
  local x, y = tx - view_w / 2, ty - view_h / 2
  if world_w <= view_w then
    x = (world_w - view_w) / 2
  else
    x = math.max(0, math.min(world_w - view_w, x))
  end
  if world_h <= view_h then
    y = (world_h - view_h) / 2
  else
    y = math.max(0, math.min(world_h - view_h, y))
  end
  self.x = math.floor(x + 0.5) + self.shake_x
  self.y = math.floor(y + 0.5) + self.shake_y
end

return Camera

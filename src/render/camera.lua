-- src/render/camera.lua — Caméra 2D minimale (Mission 02) : suit une cible, bornée à la carte,
-- position arrondie au pixel logique pour éviter le scintillement. Étendue en Mission 04.
local Camera = {}
Camera.__index = Camera

function Camera.new()
  return setmetatable({ x = 0, y = 0 }, Camera)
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
  self.x, self.y = math.floor(x + 0.5), math.floor(y + 0.5)
end

return Camera

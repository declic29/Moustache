-- src/input/virtual_stick.lua — Joystick analogique virtuel dynamique (modèle, sans dessin).
-- Lua pur : testable sans LÖVE. Coordonnées en unités d'écran.
-- Le centre apparaît sous le pouce ; sortie (x, y) de norme ≤ 1 avec zone morte radiale remise à l'échelle.
local VirtualStick = {}
VirtualStick.__index = VirtualStick

-- options : radius, dead_zone, follow_beyond, axis_snap_deg
function VirtualStick.new(options)
  local self = setmetatable({}, VirtualStick)
  self.radius = options.radius or 60
  self.dead_zone = options.dead_zone or 0.12
  self.curve = options.curve or 1
  self.full_speed = options.full_speed == true
  self.follow_beyond = options.follow_beyond or 1.15
  self.axis_snap = math.rad(options.axis_snap_deg or 0)
  self.zone = { x = 0, y = 0, w = 0, h = 0 }  -- zone d'activation
  self.rest_x, self.rest_y = 0, 0             -- position au repos (affichage)
  self.owner = nil                            -- identifiant tactile capturé
  self.cx, self.cy = 0, 0                     -- centre courant
  self.fx, self.fy = 0, 0                     -- position du doigt
  self.out_x, self.out_y = 0, 0
  return self
end

function VirtualStick:set_layout(zone_x, zone_y, zone_w, zone_h, rest_x, rest_y, radius)
  local z = self.zone
  z.x, z.y, z.w, z.h = zone_x, zone_y, zone_w, zone_h
  self.rest_x, self.rest_y = rest_x, rest_y
  if radius then self.radius = radius end
  if not self.owner then
    self.cx, self.cy = rest_x, rest_y
  end
end

function VirtualStick:contains(x, y)
  local z = self.zone
  return x >= z.x and x <= z.x + z.w and y >= z.y and y <= z.y + z.h
end

-- Calcule la sortie à partir du centre et du doigt.
function VirtualStick:compute()
  local dx, dy = self.fx - self.cx, self.fy - self.cy
  local dist = math.sqrt(dx * dx + dy * dy)
  local r = self.radius
  local dz = self.dead_zone * r

  -- Le centre suit le doigt s'il s'éloigne trop : on ne « perd » jamais le joystick.
  local limit = r * self.follow_beyond
  if dist > limit then
    local excess = dist - limit
    self.cx = self.cx + dx / dist * excess
    self.cy = self.cy + dy / dist * excess
    dx, dy = self.fx - self.cx, self.fy - self.cy
    dist = limit
  end

  if dist <= dz then
    self.out_x, self.out_y = 0, 0
    return
  end
  local amplitude = (dist - dz) / (r - dz)
  if amplitude > 1 then amplitude = 1 end
  if self.curve ~= 1 then amplitude = amplitude ^ self.curve end
  if self.full_speed then amplitude = 1 end -- pleine vitesse dès la sortie de la zone morte (20/12/2026)

  local angle = math.atan2(dy, dx)
  if self.axis_snap > 0 then
    local quarter = math.pi / 2
    local nearest = math.floor(angle / quarter + 0.5) * quarter
    if math.abs(angle - nearest) <= self.axis_snap then
      angle = nearest
    end
  end
  self.out_x = math.cos(angle) * amplitude
  self.out_y = math.sin(angle) * amplitude
  -- Nettoyage des résidus flottants (ex. cos(π/2))
  if math.abs(self.out_x) < 1e-9 then self.out_x = 0 end
  if math.abs(self.out_y) < 1e-9 then self.out_y = 0 end
end

-- Interface du routeur tactile -------------------------------------------

function VirtualStick:try_capture(id, x, y)
  if self.owner ~= nil or not self:contains(x, y) then
    return false
  end
  self.owner = id
  self.cx, self.cy = x, y
  self.fx, self.fy = x, y
  self:compute()
  return true
end

function VirtualStick:moved(id, x, y)
  if self.owner ~= id then return end
  self.fx, self.fy = x, y
  self:compute()
end

function VirtualStick:released(id)
  if self.owner ~= id then return end
  self:cancel()
end

function VirtualStick:cancel()
  self.owner = nil
  self.cx, self.cy = self.rest_x, self.rest_y
  self.fx, self.fy = self.rest_x, self.rest_y
  self.out_x, self.out_y = 0, 0
end

function VirtualStick:output()
  return self.out_x, self.out_y
end

return VirtualStick

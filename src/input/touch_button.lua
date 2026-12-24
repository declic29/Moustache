-- src/input/touch_button.lua — Bouton tactile rond de gameplay (modèle, sans dessin).
-- Déclenchement à l'APPUI (réactivité) ; le bouton capture un seul identifiant tactile.
local TouchButton = {}
TouchButton.__index = TouchButton

-- options : action (nom dans input/actions), on_press / on_release (facultatifs), hit_expand
function TouchButton.new(options)
  local self = setmetatable({}, TouchButton)
  self.action = options.action
  self.on_press = options.on_press
  self.on_release = options.on_release
  self.hit_expand = options.hit_expand or 0.25
  self.x, self.y, self.radius = 0, 0, 20
  self.owner = nil
  self.down = false
  self.enabled = true
  return self
end

-- hw, hh (facultatifs, 21/12/2026) : bouton en gélule de demi-largeur hw et demi-hauteur hh (le bouton
-- pause) ; sinon bouton rond de rayon radius
function TouchButton:set_layout(x, y, radius, hw, hh)
  self.x, self.y, self.radius = x, y, radius
  self.hw, self.hh = hw, hh
end

function TouchButton:contains(px, py, expand)
  local e = 1 + (expand or 0)
  local dx, dy = px - self.x, py - self.y
  if self.hw then -- gélule : rectangle aux bouts arrondis
    local hw, hh = self.hw * e, self.hh * e
    local cx = math.max(0, math.abs(dx) - (hw - hh))
    return math.abs(dy) <= hh and cx * cx + dy * dy <= hh * hh
  end
  local r = self.radius * e
  return dx * dx + dy * dy <= r * r
end

function TouchButton:try_capture(id, px, py)
  if not self.enabled or self.owner ~= nil or not self:contains(px, py) then
    return false
  end
  self.owner = id
  self.down = true
  if self.on_press then self.on_press(self) end
  return true
end

-- Glisser hors du bouton ne relâche pas l'action (le joueur peut maintenir en bougeant le pouce),
-- mais l'aspect « enfoncé » suit la position du doigt.
function TouchButton:moved(id, px, py)
  if self.owner ~= id then return end
  self.down = self:contains(px, py, self.hit_expand)
end

function TouchButton:released(id)
  if self.owner ~= id then return end
  self:cancel()
end

function TouchButton:cancel()
  local was_owned = self.owner ~= nil
  self.owner = nil
  self.down = false
  if was_owned and self.on_release then self.on_release(self) end
end

return TouchButton

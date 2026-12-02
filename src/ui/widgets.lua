-- src/ui/widgets.lua — Widgets d'interface simples.
-- Les pointeurs (doigt ou souris) sont identifiés par un id : un bouton capture
-- l'id qui l'a pressé et ignore les autres jusqu'au relâchement (multitouch).
local widgets = {}

local Button = {}
Button.__index = Button

-- options : label, on_press, enabled (défaut true)
function widgets.button(options)
  local self = setmetatable({}, Button)
  self.label = options.label or ""
  self.on_press = options.on_press
  self.enabled = options.enabled ~= false
  self.x, self.y, self.w, self.h = 0, 0, 0, 0
  self.owner = nil   -- id du pointeur qui a capturé le bouton
  self.down = false
  return self
end

function Button:set_rect(x, y, w, h)
  self.x, self.y, self.w, self.h = x, y, w, h
end

-- margin : tolérance autour du bouton (doigt qui glisse légèrement)
function Button:contains(px, py, margin)
  margin = margin or 0
  return px >= self.x - margin and px <= self.x + self.w + margin
     and py >= self.y - margin and py <= self.y + self.h + margin
end

function Button:pointer_pressed(id, px, py)
  if not self.enabled or self.owner ~= nil or not self:contains(px, py) then
    return false
  end
  self.owner = id
  self.down = true
  return true
end

function Button:pointer_moved(id, px, py)
  if self.owner == id then
    self.down = self:contains(px, py, self.h * 0.25)
    return true
  end
  return false
end

-- Les boutons de menu se déclenchent au relâchement (les boutons de gameplay le feront à l'appui).
function Button:pointer_released(id, px, py)
  if self.owner ~= id then
    return false
  end
  local fire = self.down and self:contains(px, py, self.h * 0.25)
  self.owner = nil
  self.down = false
  if fire and self.on_press then
    self.on_press()
  end
  return true
end

function Button:cancel()
  self.owner = nil
  self.down = false
end

function Button:draw(font)
  local r = math.min(self.w, self.h) * 0.15
  if self.down then
    love.graphics.setColor(0.95, 0.75, 0.30, 0.95)
  elseif self.enabled then
    love.graphics.setColor(0.18, 0.14, 0.10, 0.85)
  else
    love.graphics.setColor(0.25, 0.25, 0.25, 0.6)
  end
  love.graphics.rectangle("fill", self.x, self.y, self.w, self.h, r, r)
  love.graphics.setColor(0.95, 0.80, 0.45, 1)
  love.graphics.setLineWidth(2)
  love.graphics.rectangle("line", self.x, self.y, self.w, self.h, r, r)

  love.graphics.setFont(font)
  if self.down then
    love.graphics.setColor(0.10, 0.08, 0.05, 1)
  else
    love.graphics.setColor(1, 1, 1, 1)
  end
  local ty = math.floor(self.y + (self.h - font:getHeight()) / 2)
  love.graphics.printf(self.label, math.floor(self.x), ty, math.floor(self.w), "center")
end

-- Utilitaires pour une liste de boutons.
function widgets.dispatch(buttons, method, id, px, py)
  for i = 1, #buttons do
    if buttons[i][method](buttons[i], id, px, py) then
      return true
    end
  end
  return false
end

function widgets.cancel_all(buttons)
  for i = 1, #buttons do
    buttons[i]:cancel()
  end
end

return widgets

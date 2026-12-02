-- src/scenes/pause.lua — Pause (empilée au-dessus d'une scène « pausable »).
-- Échap / bouton retour Android : reprendre.
local scenes = require("src.core.scene_manager")
local display = require("src.platform.display")
local text = require("src.ui.text")
local widgets = require("src.ui.widgets")

local Pause = {}
Pause.__index = Pause

function Pause.new()
  local self = setmetatable({}, Pause)
  self.transparent = true
  self.pausable = false
  self.buttons = {
    widgets.button({ label = "Reprendre", on_press = function() scenes.pop() end }),
  }
  -- Apple déconseille de quitter une application par programme : pas de bouton sur iOS.
  if love.system.getOS() ~= "iOS" then
    self.buttons[#self.buttons + 1] = widgets.button({
      label = "Quitter",
      on_press = function() love.event.quit() end,
    })
  end
  self:layout()
  return self
end

function Pause:layout()
  local safe = display.safe
  local w = math.floor(display.mm(40))
  local h = math.floor(display.mm(12))
  local gap = math.floor(display.mm(4))
  local total = #self.buttons * h + (#self.buttons - 1) * gap
  local x = math.floor(safe.x + (safe.w - w) / 2)
  local y = math.floor(safe.y + safe.h / 2 - total / 2 + display.mm(6))
  for i, button in ipairs(self.buttons) do
    button:set_rect(x, y + (i - 1) * (h + gap), w, h)
  end
end

function Pause:display_changed()
  self:layout()
end

function Pause:keypressed(key)
  if key == "escape" then
    scenes.pop()
  end
end

function Pause:pointer_pressed(id, x, y) widgets.dispatch(self.buttons, "pointer_pressed", id, x, y) end
function Pause:pointer_moved(id, x, y) widgets.dispatch(self.buttons, "pointer_moved", id, x, y) end
function Pause:pointer_released(id, x, y) widgets.dispatch(self.buttons, "pointer_released", id, x, y) end
function Pause:pointer_cancel_all() widgets.cancel_all(self.buttons) end

function Pause:draw()
  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setColor(0, 0, 0, 0.6)
  love.graphics.rectangle("fill", 0, 0, display.units_w, display.units_h)

  local safe = display.safe
  local title = text.get("title")
  love.graphics.setFont(title)
  love.graphics.setColor(0.95, 0.80, 0.45, 1)
  local first = self.buttons[1]
  love.graphics.printf("PAUSE", math.floor(safe.x), math.floor(first.y - title:getHeight() - display.mm(5)),
    math.floor(safe.w), "center")

  local font = text.get("normal")
  for _, button in ipairs(self.buttons) do
    button:draw(font)
  end
  love.graphics.pop()
end

return Pause

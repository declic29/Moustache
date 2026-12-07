-- src/scenes/pause.lua — Pause (empilée au-dessus d'une scène « pausable »).
-- Échap / bouton retour Android : reprendre.
local scenes = require("src.core.scene_manager")
local display = require("src.platform.display")
local text = require("src.ui.text")
local widgets = require("src.ui.widgets")
local overlay = require("src.ui.debug_overlay")

local Pause = {}
Pause.__index = Pause

local function sound_label()
  return love.audio.getVolume() > 0 and "Son : activé" or "Son : coupé"
end

local function debug_label()
  return overlay.visible and "Débogage : oui" or "Débogage : non"
end

-- extra (facultatif) : liste d'entrées { label = ..., on_press = function() ... end }
function Pause.new(extra)
  local self = setmetatable({}, Pause)
  self.transparent = true
  self.pausable = false
  self.buttons = {
    widgets.button({ label = "Reprendre", on_press = function() scenes.pop() end }),
  }
  for _, entry in ipairs(extra or {}) do
    -- label_fn : libellé recalculé après chaque appui (réglages à bascule)
    if entry.label_fn then
      local button
      button = widgets.button({ label = entry.label_fn(), on_press = function()
        entry.on_press()
        button.label = entry.label_fn()
      end })
      self.buttons[#self.buttons + 1] = button
    else
      self.buttons[#self.buttons + 1] = widgets.button(entry)
    end
  end
  -- Couper / remettre tous les sons du jeu (volume général), mémorisé dans les réglages
  local sound_button
  sound_button = widgets.button({ label = sound_label(), on_press = function()
    local muted = love.audio.getVolume() > 0
    love.audio.setVolume(muted and 0 or 1)
    require("src.progression.session").settings:set("muted", muted)
    sound_button.label = sound_label()
  end })
  self.buttons[#self.buttons + 1] = sound_button
  local debug_button
  debug_button = widgets.button({ label = debug_label(), on_press = function()
    overlay.toggle()
    require("src.progression.session").settings:set("debug_overlay", overlay.visible)
    debug_button.label = debug_label()
  end })
  self.buttons[#self.buttons + 1] = debug_button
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
  -- Grille : 1 colonne jusqu'à 2 boutons, 2 colonnes au-delà (l'écran paysage est peu haut)
  local safe = display.safe
  local n = #self.buttons
  local cols = n > 2 and 2 or 1
  local rows = math.ceil(n / cols)
  local w = math.floor(display.mm(42))
  local h = math.floor(display.mm(11))
  local gap = math.floor(display.mm(4))
  local total_w = cols * w + (cols - 1) * gap
  local total_h = rows * h + (rows - 1) * gap
  local x0 = math.floor(safe.x + (safe.w - total_w) / 2)
  local y0 = math.floor(safe.y + safe.h / 2 - total_h / 2 + display.mm(6))
  for i, button in ipairs(self.buttons) do
    local col = (i - 1) % cols
    local row = math.floor((i - 1) / cols)
    button:set_rect(x0 + col * (w + gap), y0 + row * (h + gap), w, h)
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

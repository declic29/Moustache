-- src/scenes/pause.lua — Pause (empilée au-dessus d'une scène « pausable »).
-- Échap / bouton retour Android : reprendre.
local scenes = require("src.core.scene_manager")
local display = require("src.platform.display")
local text = require("src.ui.text")
local widgets = require("src.ui.widgets")
local overlay = require("src.ui.debug_overlay")
local sfx = require("src.audio.sfx")
local music = require("src.audio.music")

local Pause = {}
Pause.__index = Pause

-- Panneau illustré (stèle de la jungle, 07/12/2026) : 6 cases = 6 boutons, texte en lettrage BD
local PANEL_IMAGE = "assets/gfx/pause_panel.png"
local SLOTS = require("data.pause_panel_layout")
local FONT_PATH = "assets/fonts/Bangers-Regular.ttf"
local panel, fonts = nil, {}

local function panel_image()
  if panel == nil then
    panel = false
    if love.filesystem.getInfo(PANEL_IMAGE, "file") then
      panel = love.graphics.newImage(PANEL_IMAGE)
      panel:setFilter("nearest", "nearest")
    end
  end
  return panel or nil
end

local function bd_font(size)
  if not fonts[size] then
    fonts[size] = love.filesystem.getInfo(FONT_PATH, "file") and love.graphics.newFont(FONT_PATH, size)
      or love.graphics.newFont(size)
  end
  return fonts[size]
end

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
  self.pad_menu = true -- menus à la manette / au clavier (16/12/2026)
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
  if require("data.game").dev_tools then -- bouton réservé au développement (20/12/2026)
    local debug_button
    debug_button = widgets.button({ label = debug_label(), on_press = function()
      overlay.toggle()
      require("src.progression.session").settings:set("debug_overlay", overlay.visible)
      debug_button.label = debug_label()
    end })
    self.buttons[#self.buttons + 1] = debug_button
  end
  -- Vibrations du téléphone (24/12/2026) : seulement là où le téléphone vibre
  local haptics = require("src.platform.haptics")
  if haptics.supported() then
    local vib_button
    vib_button = widgets.button({ label = haptics.enabled() and "Vibrations : oui" or "Vibrations : non", on_press = function()
      local s = require("src.progression.session").settings
      s:set("vibrations", not haptics.enabled())
      vib_button.label = haptics.enabled() and "Vibrations : oui" or "Vibrations : non"
      haptics.pulse("door")
    end })
    self.buttons[#self.buttons + 1] = vib_button
  end
  -- « Sortir du jeu » (« Quitter » jusqu'au 24/12/2026) : ferme l'application ; la partie est déjà
  -- sauvegardée à l'ouverture de la pause (et le jeu sauvegarde en se fermant).
  -- Apple déconseille de quitter une application par programme : pas de bouton sur iOS.
  if love.system.getOS() ~= "iOS" then
    self.buttons[#self.buttons + 1] = widgets.button({
      label = "Sortir du jeu",
      on_press = function()
        local ok, session = pcall(require, "src.progression.session")
        if ok and session.profile and session.profile.data then pcall(session.profile.save, session.profile) end
        love.event.quit()
      end,
    })
  end
  -- son de validation sur chaque option (14/12/2026)
  for _, b in ipairs(self.buttons) do
    local press = b.on_press
    b.on_press = function(...) sfx.play("menu_select"); return press(...) end
  end
  -- 6 cases sur le panneau : sans place pour tout, le débogage (aussi au clavier) passe en dernier
  if panel_image() and #self.buttons > #SLOTS then
    for i, b in ipairs(self.buttons) do
      if b == debug_button then table.remove(self.buttons, i) break end
    end
    while #self.buttons > #SLOTS do table.remove(self.buttons, #self.buttons - 1) end
  end
  self:layout()
  require("src.ui.menu_nav").init(self)
  return self
end

-- Manette : B ou Start referment la pause
function Pause:menu_back() scenes.pop() end
function Pause:menu_start() scenes.pop() end

function Pause:layout()
  local img = panel_image()
  if img then
    -- panneau centré, agrandi d'un facteur entier (pixel art), les boutons sur les cases
    local safe = display.safe
    local iw, ih = img:getDimensions()
    local k = math.max(1, math.floor(math.min(safe.h * 0.96 / ih, safe.w * 0.9 / iw)))
    self.k = k
    self.px = math.floor(safe.x + (safe.w - iw * k) / 2)
    self.py = math.floor(safe.y + (safe.h - ih * k) / 2)
    for i, button in ipairs(self.buttons) do
      local s = SLOTS[i]
      button:set_rect(self.px + s.x * k, self.py + s.y * k, s.w * k, s.h * k)
    end
    return
  end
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

-- La musique du jeu continue, plus bas, pendant la pause
function Pause:update(dt)
  music.hold(0.35)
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

  local img = panel_image()
  if img then
    local lg, k = love.graphics, self.k
    lg.setColor(1, 1, 1, 1)
    lg.draw(img, self.px, self.py, 0, k, k)
    for _, button in ipairs(self.buttons) do
      local font = bd_font(math.max(14, math.floor(button.h * 0.78)))
      if button.down then -- appui : la case s'éclaire
        lg.setColor(1, 1, 0.85, 0.35)
        lg.rectangle("fill", button.x, button.y, button.w, button.h, 2 * k, 2 * k)
      end
      lg.setFont(font)
      local ty = math.floor(button.y + (button.h - font:getHeight()) / 2 + k * 0.5)
      lg.setColor(1, 0.92, 0.7, 0.6) -- léger reflet clair sous le texte, gravé dans la pierre
      lg.printf(button.label, math.floor(button.x), ty + k, math.floor(button.w), "center")
      lg.setColor(0.28, 0.13, 0.04, 1)
      lg.printf(button.label, math.floor(button.x), ty, math.floor(button.w), "center")
      if button.focused then require("src.ui.menu_nav").draw_focus(button.x, button.y, button.w, button.h) end
    end
    lg.pop()
    return
  end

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

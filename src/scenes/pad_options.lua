-- src/scenes/pad_options.lua — Commandes (« Options manette » du 16/12/2026, renommé le 24/12/2026) :
-- les touches du clavier (rappel) et le choix du bouton de chaque action à la manette.
-- PC et mobile : toute manette reconnue par le système (USB, Bluetooth). Choisir une action (toucher,
-- clic, ou A sur la manette), puis appuyer sur le bouton voulu de la manette : il lui est attribué
-- (l'action qui l'avait prend l'ancien bouton). Le déplacement reste au stick gauche et à la croix.
-- Enregistré dans les réglages (« pad_bindings »).
local display = require("src.platform.display")
local scenes = require("src.core.scene_manager")
local widgets = require("src.ui.widgets")
local text = require("src.ui.text")
local gamepad = require("src.input.gamepad")
local StoneButton = require("src.ui.stone_button")
local menu_nav = require("src.ui.menu_nav")
local sfx = require("src.audio.sfx")

local PadOptions = {}
PadOptions.__index = PadOptions

local FONT_PATH = "assets/fonts/Bangers-Regular.ttf"

function PadOptions.new()
  local self = setmetatable({}, PadOptions)
  self.pausable = false
  self.pad_menu = true
  self.waiting = nil -- action en attente d'un bouton
  self.notice = nil
  self:build_buttons()
  menu_nav.init(self)
  return self
end

function PadOptions:label_for(a)
  if self.waiting == a.id then return a.label .. " : appuie sur un bouton…" end
  return a.label .. " : " .. gamepad.label(gamepad.binding(a.id))
end

function PadOptions:build_buttons()
  self.buttons = {}
  local function add(label, fn)
    self.buttons[#self.buttons + 1] = widgets.button({ label = label,
      on_press = function(...) sfx.play("menu_select"); return fn(...) end })
  end
  for _, a in ipairs(gamepad.ACTIONS) do
    add(self:label_for(a), function() self:start_capture(a) end)
  end
  add("Par défaut", function()
    gamepad.capture(nil)
    self.waiting = nil
    gamepad.reset_defaults()
    self.notice = "Boutons d'origine remis."
    self:refresh()
  end)
  add("Retour", function() self:menu_back() end)
  self:layout()
end

function PadOptions:refresh()
  for i, a in ipairs(gamepad.ACTIONS) do self.buttons[i].label = self:label_for(a) end
  self:layout()
end

function PadOptions:start_capture(a)
  self.waiting = a.id
  self.notice = nil
  self:refresh()
  gamepad.capture(function(button)
    self.waiting = nil
    if gamepad.reserved(button) then
      self.notice = "La croix sert au déplacement : choisis un autre bouton."
    elseif gamepad.set_binding(a.id, button) then
      self.notice = "C'est noté : " .. a.label .. " = " .. gamepad.label(button)
      sfx.play("menu_select")
    end
    self:refresh()
  end)
end

function PadOptions:menu_back()
  gamepad.capture(nil)
  scenes.switch(require("src.scenes.title").new())
end

function PadOptions:keypressed(key)
  if key == "escape" then
    if self.waiting then
      gamepad.capture(nil); self.waiting = nil; self:refresh()
    else
      self:menu_back()
    end
  end
end

function PadOptions:fonts()
  self.font_cache = self.font_cache or {}
  local function bd(size)
    if not self.font_cache[size] then
      self.font_cache[size] = love.filesystem.getInfo(FONT_PATH, "file") and love.graphics.newFont(FONT_PATH, size)
        or love.graphics.newFont(size)
    end
    return self.font_cache[size]
  end
  local safe = display.safe
  return bd(math.floor(math.max(36, safe.h * 0.08) + 0.5))
end

function PadOptions:layout()
  local safe, mm = display.safe, display.mm
  local k = StoneButton.image() and StoneButton.scale_for(math.max(mm(8), safe.h * 0.07)) or 1
  self.button_k = StoneButton.image() and k or nil
  local h, bw = 0, 0
  if self.button_k then h, bw = StoneButton.size(k) else h, bw = math.floor(mm(10)), math.floor(mm(60)) end
  local w = bw
  for _, b in ipairs(self.buttons) do
    if self.button_k then w = math.max(w, math.ceil(StoneButton.width_for(b.label, k))) end
  end
  -- largeur stable pendant l'attente (libellé plus long)
  if self.button_k then
    w = math.max(w, math.ceil(StoneButton.width_for("Antidote : appuie sur un bouton…", k)))
  end
  local gap = math.floor(math.max(mm(1), k * 2))
  local total = #self.buttons * h + (#self.buttons - 1) * gap
  local top = math.floor(safe.y + math.max(safe.h * 0.2, (safe.h - total) / 2 + safe.h * 0.05))
  local x = math.floor(safe.x + safe.w * 0.06)
  for i, b in ipairs(self.buttons) do
    b:set_rect(x, top + (i - 1) * (h + gap), w, h)
  end
  self.panel_x = x + w + mm(6)
end

function PadOptions:display_changed() self:layout() end

function PadOptions:update(dt) end

function PadOptions:draw()
  local lg = love.graphics
  local safe, mm = display.safe, display.mm
  lg.clear(0.06, 0.09, 0.05, 1)
  if self.background == nil then
    local path = "assets/gfx/title_background.jpg"
    self.background = love.filesystem.getInfo(path, "file") and love.graphics.newImage(path) or false
  end
  if self.background then
    local iw, ih = self.background:getDimensions()
    local sw, sh = display.units_w, display.units_h
    local s = math.max(sw / iw, sh / ih)
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.background, math.floor((sw - iw * s) / 2), math.floor((sh - ih * s) / 2), 0, s, s)
    lg.setColor(0, 0, 0, 0.6)
    lg.rectangle("fill", 0, 0, sw, sh)
  end
  -- titre
  local tf = self:fonts()
  lg.setFont(tf)
  lg.setColor(0.08, 0.04, 0.02, 0.9)
  lg.print("Commandes", safe.x + safe.w * 0.06 + 3, safe.y + mm(4) + 3)
  lg.setColor(0.98, 0.78, 0.30, 1)
  lg.print("Commandes", safe.x + safe.w * 0.06, safe.y + mm(4))
  -- boutons
  local bf = text.get("normal")
  for _, b in ipairs(self.buttons) do
    if not (self.button_k and StoneButton.draw(b, self.button_k)) then b:draw(bf) end
  end
  -- explications à droite
  local f = text.get("small")
  lg.setFont(f)
  local px = self.panel_x
  local pw = safe.x + safe.w - px - mm(4)
  local name = gamepad.connected()
  local kl = require("data.input").key_labels
  local lines = {
    "Clavier :",
    "Déplacement : Z Q S D (W A S D en QWERTY) ou flèches",
    string.format("%s : action (ouvrir, prendre, parler…)", kl.interact),
    string.format("%s ou Espace : sablier   %s : torche   %s : antidote", kl.item_1, kl.item_2, kl.item_3),
    "Échap : pause   M : marché (sur la carte)",
    "",
    name and ("Manette : " .. name) or "Aucune manette détectée.",
    name and "" or "Branche une manette (USB) ou associe-la en Bluetooth, sur PC comme sur téléphone.",
    "",
    "Pour changer un bouton : choisis l'action, puis appuie sur le bouton voulu de la manette.",
    "",
    "Déplacement : stick gauche ou croix.",
    "Menus : croix ou stick pour choisir, A pour valider, B pour revenir.",
  }
  if self.notice then lines[#lines + 1] = ""; lines[#lines + 1] = self.notice end
  local body = table.concat(lines, "\n")
  local _, wrapped = f:getWrap(body, pw)
  local ph = #wrapped * f:getHeight() + mm(6)
  local py = self.buttons[1] and self.buttons[1].y or safe.y + safe.h * 0.25
  lg.setColor(0.05, 0.03, 0.02, 0.6)
  lg.rectangle("fill", px - mm(3), py - mm(3), pw + mm(6), ph, mm(2), mm(2))
  lg.setColor(0.95, 0.9, 0.8, 1)
  lg.printf(body, px, py, pw)
end

function PadOptions:pointer_pressed(id, x, y) widgets.dispatch(self.buttons, "pointer_pressed", id, x, y) end
function PadOptions:pointer_moved(id, x, y) widgets.dispatch(self.buttons, "pointer_moved", id, x, y) end
function PadOptions:pointer_released(id, x, y) widgets.dispatch(self.buttons, "pointer_released", id, x, y) end
function PadOptions:pointer_cancel_all() widgets.cancel_all(self.buttons) end

return PadOptions

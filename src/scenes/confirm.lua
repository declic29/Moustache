-- src/scenes/confirm.lua — Petite question avec « Confirmer » et « Annuler » (21/12/2026), empilée
-- au-dessus d'une scène. Même habillage que le menu pause et l'écran « une vie perdue » : la stèle de
-- pierre (assets/gfx/pause_panel.png), une ligne par case orange en lettrage gravé ; les deux dernières
-- cases sont les boutons (un peu plus claires, elles s'éclairent à l'appui).
-- Premier usage : revenir dans un temple déjà réussi depuis la carte du monde.
--   Entrée / Espace / A : bouton choisi (sans choix : Confirmer) ; Échap / Retour / B : Annuler.
--
-- options : lines = { "titre", "ligne 2", "ligne 3", "ligne 4" } (4 au plus, la 1re en rouge),
--           confirm_label, cancel_label, on_confirm(), on_cancel() (facultatif)
local scenes = require("src.core.scene_manager")
local display = require("src.platform.display")
local text = require("src.ui.text")
local widgets = require("src.ui.widgets")
local sfx = require("src.audio.sfx")

local Confirm = {}
Confirm.__index = Confirm

local PANEL_IMAGE = "assets/gfx/pause_panel.png"
local SLOTS = require("data.pause_panel_layout")
local FONT_PATH = "assets/fonts/Bangers-Regular.ttf"
local POP_TIME = 0.3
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
  size = math.max(8, math.floor(size))
  if fonts[size] == nil then
    fonts[size] = love.filesystem.getInfo(FONT_PATH, "file") and love.graphics.newFont(FONT_PATH, size) or false
  end
  return fonts[size] or text.get("normal")
end

function Confirm.new(options)
  local self = setmetatable({}, Confirm)
  self.transparent = true
  self.pausable = false
  self.pad_menu = true
  self.t = 0
  self.lines = options.lines or {}
  self.on_confirm, self.on_cancel = options.on_confirm, options.on_cancel
  self.buttons = {
    widgets.button({ label = options.confirm_label or "Confirmer", on_press = function() self:confirm() end }),
    widgets.button({ label = options.cancel_label or "Annuler", on_press = function() self:cancel() end }),
  }
  self:layout()
  require("src.ui.menu_nav").init(self)
  return self
end

function Confirm:confirm()
  if self.closed then return end
  self.closed = true
  sfx.play("menu_select")
  scenes.pop()
  if self.on_confirm then self.on_confirm() end
end

function Confirm:cancel()
  if self.closed then return end
  self.closed = true
  sfx.play("menu_select")
  scenes.pop()
  if self.on_cancel then self.on_cancel() end
end

function Confirm:menu_back() self:cancel() end
function Confirm:menu_start() self:cancel() end

-- Échelle de la stèle : comme l'écran « une vie perdue » (libre sur téléphone, demi-entière sur grand écran)
function Confirm:layout()
  local safe = display.safe
  local img = panel_image()
  if img then
    local iw, ih = img:getDimensions()
    local k = math.min(safe.h * 0.94 / ih, safe.w * 0.6 / iw)
    if k >= 1 then k = math.floor(k * 2) / 2 end
    self.k = k
    self.px = safe.x + (safe.w - iw * k) / 2
    self.py = safe.y + (safe.h - ih * k) / 2
    for i, b in ipairs(self.buttons) do
      local s = SLOTS[#SLOTS - #self.buttons + i]
      b:set_rect(self.px + s.x * k, self.py + s.y * k, s.w * k, s.h * k)
    end
    return
  end
  -- repli sans image : deux boutons côte à côte sous le texte
  local w, h, gap = math.floor(display.mm(40)), math.floor(display.mm(11)), math.floor(display.mm(4))
  local x0 = math.floor(safe.x + (safe.w - 2 * w - gap) / 2)
  local y0 = math.floor(safe.y + safe.h * 0.62)
  for i, b in ipairs(self.buttons) do b:set_rect(x0 + (i - 1) * (w + gap), y0, w, h) end
end

function Confirm:display_changed() self:layout() end

function Confirm:update(dt)
  self.t = self.t + dt
end

function Confirm:keypressed(key)
  if key == "escape" then self:cancel() end
end

function Confirm:pointer_pressed(id, x, y)
  if self.t < 0.15 then return end -- le doigt qui a ouvert la question ne la valide pas
  widgets.dispatch(self.buttons, "pointer_pressed", id, x, y)
end
function Confirm:pointer_moved(id, x, y) widgets.dispatch(self.buttons, "pointer_moved", id, x, y) end
function Confirm:pointer_released(id, x, y) widgets.dispatch(self.buttons, "pointer_released", id, x, y) end
function Confirm:pointer_cancel_all() widgets.cancel_all(self.buttons) end

function Confirm:draw()
  local lg = love.graphics
  local safe = display.safe
  local a = math.min(1, self.t / 0.2)
  lg.push("all")
  lg.origin()
  lg.setColor(0, 0, 0, 0.6 * a)
  lg.rectangle("fill", 0, 0, lg.getDimensions())
  local img = panel_image()
  if not img then -- repli : texte simple
    lg.setFont(text.get("normal"))
    lg.setColor(1, 0.9, 0.6, a)
    lg.printf(table.concat(self.lines, "\n"), safe.x, safe.y + safe.h * 0.25, safe.w, "center")
    for _, b in ipairs(self.buttons) do b:draw(text.get("normal")) end
    lg.pop()
    return
  end

  -- arrivée : léger rebond autour du centre (les boutons restent à leur place pour le toucher)
  local t = self.t
  local pop = t < POP_TIME and (0.85 + 0.15 * (t / POP_TIME)) + 0.06 * math.sin(t / POP_TIME * math.pi) or 1
  local iw, ih = img:getDimensions()
  local cx, cy = safe.x + safe.w / 2, safe.y + safe.h / 2
  lg.translate(cx, cy)
  lg.scale(pop, pop)
  lg.translate(-cx, -cy)
  local k, px, py = self.k, self.px, self.py
  lg.setColor(1, 1, 1, a)
  lg.draw(img, px, py, 0, k, k)

  local function engraved(x, y, w, h, str, color, scale)
    local size = math.floor(h * (scale or 0.72))
    local f = bd_font(size)
    while f:getWidth(str) > w * 0.92 and size > 8 do size = size - 1; f = bd_font(size) end
    lg.setFont(f)
    local ty = math.floor(y + (h - f:getHeight()) / 2 + k * 0.5)
    lg.setColor(1, 0.92, 0.7, 0.6 * a) -- reflet clair : texte gravé dans la pierre
    lg.printf(str, math.floor(x), ty + math.max(1, math.floor(k)), math.floor(w), "center")
    lg.setColor(color[1], color[2], color[3], a)
    lg.printf(str, math.floor(x), ty, math.floor(w), "center")
  end
  local brown, red = { 0.28, 0.13, 0.04 }, { 0.55, 0.12, 0.02 }
  local text_slots = #SLOTS - #self.buttons
  for i = 1, math.min(#self.lines, text_slots) do
    local s = SLOTS[i]
    engraved(px + s.x * k, py + s.y * k, s.w * k, s.h * k, self.lines[i], i == 1 and red or brown, i == 1 and 0.8 or 0.66)
  end
  for _, b in ipairs(self.buttons) do
    -- cases-boutons : un peu plus claires (on devine qu'on peut les toucher), éclairées à l'appui
    local glow = 0.16 + 0.06 * math.sin(self.t * 3)
    lg.setColor(1, 1, 0.85, (b.down and 0.4 or glow) * a)
    lg.rectangle("fill", b.x, b.y, b.w, b.h, 2 * k, 2 * k)
    lg.setColor(0.28, 0.13, 0.04, 0.8 * a) -- liseré sombre autour du bouton
    lg.setLineWidth(math.max(1, k))
    lg.rectangle("line", b.x, b.y, b.w, b.h, 2 * k, 2 * k)
    engraved(b.x, b.y, b.w, b.h, b.label, brown, 0.78)
    if b.focused then require("src.ui.menu_nav").draw_focus(b.x, b.y, b.w, b.h) end
  end
  lg.pop()
end

return Confirm

-- src/scenes/result.lua — Écran de résultat d'une évasion réussie (Mission 08, GAME_RULES §9.4).
-- data : { score, medal, points, escape_time, countdown, exit_label, gold, secrets, relics, hearts,
--          beaten = { "score", "time", … }, first_escape = bool }
-- on_continue : appelé par le bouton (pour l'instant : retour au titre ; carte du monde en Mission 09)
local display = require("src.platform.display")
local text = require("src.ui.text")
local StoneButton = require("src.ui.stone_button")
local widgets = require("src.ui.widgets")

local Result = {}
Result.__index = Result

local MEDALS = {
  bronze = { label = "Bronze", color = { 0.80, 0.50, 0.25 } },
  silver = { label = "Argent", color = { 0.80, 0.84, 0.90 } },
  gold = { label = "Or", color = { 1.00, 0.82, 0.30 } },
}

local function fmt_time(s)
  return string.format("%d:%04.1f", math.floor(s / 60), s % 60)
end

function Result.new(data, on_continue)
  local self = setmetatable({}, Result)
  self.data = data
  self.pausable = false
  self.pad_menu = true -- « Continuer » à la manette (A) ou au clavier (Entrée), 16/12/2026
  self.time = 0
  self.buttons = { widgets.button({ label = "Continuer", on_press = function() on_continue() end }) }
  local def = require("data.tilesets.jungle").artifact
  local art = data.artifact_image or (def and def.image) or "assets/gfx/artifact_angel.png"
  if data.bonus then art = "assets/gfx/gold_icon.png" end -- labyrinthe bonus : les pièces (16/12/2026)
  if love.filesystem.getInfo(art, "file") then
    self.artifact = love.graphics.newImage(art)
    self.artifact:setFilter("nearest", "nearest")
  end
  self.beaten = {}
  for _, b in ipairs(data.beaten or {}) do self.beaten[b] = true end
  self:layout()
  require("src.ui.menu_nav").init(self)
  return self
end

function Result:layout()
  local safe, mm = display.safe, display.mm
  local w, h = math.floor(mm(42)), math.floor(mm(11))
  if StoneButton.image() then -- bouton « pierre orange » comme l'écran titre (16/12/2026)
    local k = StoneButton.scale_for(math.max(mm(11), safe.h * 0.085))
    self.button_k = k
    local bw
    h, bw = StoneButton.size(k)
    w = math.max(bw, math.ceil(StoneButton.width_for("Continuer", k)))
  end
  self.buttons[1]:set_rect(math.floor(safe.x + safe.w - w - mm(6)), math.floor(safe.y + safe.h - h - mm(5)), w, h)
end

function Result:display_changed() self:layout() end
function Result:update(dt) self.time = self.time + dt end

function Result:keypressed(key)
  if key == "return" or key == "space" or key == "kpenter" then self.buttons[1].on_press() end
end

function Result:pointer_pressed(id, x, y) widgets.dispatch(self.buttons, "pointer_pressed", id, x, y) end
function Result:pointer_moved(id, x, y) widgets.dispatch(self.buttons, "pointer_moved", id, x, y) end
function Result:pointer_released(id, x, y) widgets.dispatch(self.buttons, "pointer_released", id, x, y) end
function Result:pointer_cancel_all() widgets.cancel_all(self.buttons) end

function Result:draw()
  local lg = love.graphics
  local safe, mm = display.safe, display.mm
  local d = self.data
  lg.push("all")
  lg.origin()
  lg.clear(0.08, 0.10, 0.06, 1)
  local title = text.get("title")
  local font = text.get("normal")
  local fh = font:getHeight()
  -- Fond (16/12/2026) : ruines au coucher du soleil (illustration du développeur), couvre l'écran,
  -- légèrement assombri ; panneaux sombres translucides sous l'artefact et sous le détail du score
  if self.background == nil then
    local path = "assets/gfx/result_background.jpg"
    self.background = love.filesystem.getInfo(path, "file") and love.graphics.newImage(path) or false
  end
  if self.background then
    local iw, ih = self.background:getDimensions()
    local sw, sh = display.units_w, display.units_h
    local s = math.max(sw / iw, sh / ih)
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.background, math.floor((sw - iw * s) / 2), math.floor((sh - ih * s) / 2), 0, s, s)
    lg.setColor(0, 0, 0, 0.2)
    lg.rectangle("fill", 0, 0, sw, sh)
  end
  local function panel(x, y, w, h) -- cartouche sombre translucide, à la taille de son contenu
    if not self.background then return end
    lg.setColor(0.05, 0.03, 0.02, 0.58)
    lg.rectangle("fill", x, y, w, h, mm(2), mm(2))
    lg.setColor(0.95, 0.75, 0.4, 0.35)
    lg.setLineWidth(math.max(1, mm(0.3)))
    lg.rectangle("line", x, y, w, h, mm(2), mm(2))
  end

  -- Titre
  lg.setFont(title)
  lg.setColor(0, 0, 0, 0.75)
  local heading = d.bonus and "Trésor récupéré !" or "Évasion réussie !"
  lg.printf(heading, safe.x + mm(0.6), safe.y + mm(5.6), safe.w, "center")
  lg.setColor(1, 0.85, 0.45, 1)
  lg.printf(heading, safe.x, safe.y + mm(5), safe.w, "center")

  -- Artefact (à gauche, agrandi par multiple entier) et médaille dessous
  local left_w = safe.w * 0.32
  local cx = safe.x + left_w / 2
  local top = safe.y + safe.h * 0.2
  do -- cartouche de gauche : artefact + médaille
    local ah = 0
    if self.artifact then
      local k = math.max(1, math.floor(math.min(safe.h * 0.38 / self.artifact:getHeight(), left_w * 0.6 / self.artifact:getWidth())))
      ah = self.artifact:getHeight() * k + mm(3)
    end
    local ph = ah + mm(10) + mm(2) + fh * (self.beaten.medal and 2 or 1) + mm(1) + mm(6)
    panel(safe.x + left_w * 0.12, top - mm(3), left_w * 0.76, ph)
  end
  if self.artifact then
    local k = math.max(1, math.floor(math.min(safe.h * 0.38 / self.artifact:getHeight(), left_w * 0.6 / self.artifact:getWidth())))
    local aw, ah = self.artifact:getWidth() * k, self.artifact:getHeight() * k
    local pulse = 0.5 + 0.5 * math.sin(self.time * 2.5)
    lg.setColor(1, 0.8, 0.35, 0.12 + 0.08 * pulse)
    lg.ellipse("fill", cx, top + ah / 2, aw * 0.8, ah * 0.6)
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.artifact, math.floor(cx - aw / 2), math.floor(top), 0, k, k)
    top = top + ah + mm(3)
  end
  local medal = MEDALS[d.medal] or MEDALS.bronze
  local r = mm(5)
  lg.setColor(medal.color[1], medal.color[2], medal.color[3], 1)
  lg.circle("fill", cx, top + r, r)
  lg.setColor(0.25, 0.15, 0.05, 1)
  lg.setLineWidth(math.max(1, mm(0.5)))
  lg.circle("line", cx, top + r, r)
  lg.setFont(font)
  lg.setColor(1, 1, 1, 1)
  lg.printf("Médaille : " .. medal.label, safe.x, top + r * 2 + mm(2), left_w, "center")
  if self.beaten.medal then
    lg.setColor(0.5, 1, 0.5, 1)
    lg.printf("Meilleure médaille !", safe.x, top + r * 2 + mm(2) + fh + mm(1), left_w, "center")
  end

  -- Détail du score (à droite)
  local x = math.floor(safe.x + left_w + mm(4))
  local y = math.floor(safe.y + safe.h * 0.22)
  local p = d.points or {}
  local rows = {
    { "Temps d'évasion :", fmt_time(d.escape_time) .. " / " .. fmt_time(d.countdown), p.time, self.beaten.time },
    { "Or ramassé :", string.format("%d / %d", d.gold[1], d.gold[2]), p.gold },
    { "Secrets trouvés :", string.format("%d / %d", d.secrets[1], d.secrets[2]), p.secrets },
    { "Reliques :", string.format("%d / %d", d.relics[1], d.relics[2]), p.relics },
    { "Cœurs restants :", string.format("%d / %d", d.hearts[1], d.hearts[2]), p.health },
  }
  if d.bonus then table.remove(rows, 4); table.remove(rows, 3) end -- labyrinthe bonus : ni secret ni relique
  local widest = 0
  for _, r in ipairs(rows) do widest = math.max(widest, font:getWidth(r[1]) + mm(1) + font:getWidth(r[2])) end
  local col2 = math.floor(x + widest + mm(5))
  do -- cartouche de droite : détail du score
    local any_record = self.beaten.time or self.beaten.score
    local pw = col2 + font:getWidth("+0000") - x + mm(6)
    if any_record then pw = pw + font:getWidth("Nouveau record !") + mm(3) end
    local ph = #rows * (fh + mm(2)) + mm(2) + title:getHeight() + mm(3) + fh + mm(6)
    panel(x - mm(3), y - mm(3), pw, ph)
  end
  local function line(label, value, pts, new)
    lg.setColor(1, 0.95, 0.85, 1)
    lg.print(label, x, y)
    lg.print(value, x + font:getWidth(label) + mm(1), y)
    if pts then
      lg.setColor(1, 0.85, 0.45, 1)
      lg.print("+" .. pts, col2, y)
    end
    if new then
      lg.setColor(0.5, 1, 0.5, 1)
      lg.print("Nouveau record !", col2 + font:getWidth("+000") + mm(3), y)
    end
    y = y + fh + mm(2)
  end
  for _, r in ipairs(rows) do line(r[1], r[2], r[3], r[4]) end
  y = y + mm(2)
  lg.setColor(0.95, 0.80, 0.45, 0.6)
  lg.rectangle("fill", x, y - mm(1.5), col2 + font:getWidth("+0000") - x, math.max(1, mm(0.3)))
  lg.setFont(title)
  lg.setColor(1, 0.85, 0.45, 1)
  lg.print(string.format("Score : %d", d.score), x, y)
  if self.beaten.score then
    lg.setFont(font)
    lg.setColor(0.5, 1, 0.5, 1)
    lg.print("Nouveau record !", x + title:getWidth(string.format("Score : %d", d.score)) + mm(3), y + (title:getHeight() - fh) / 2)
  end
  lg.setFont(font)
  y = y + title:getHeight() + mm(3)
  lg.setColor(0.85, 0.85, 0.8, 1)
  lg.print("Sortie : " .. (d.exit_label or "?"), x, y)

  for _, b in ipairs(self.buttons) do
    if not (self.button_k and StoneButton.draw(b, self.button_k)) then b:draw(font) end
  end
  lg.pop()
end

return Result

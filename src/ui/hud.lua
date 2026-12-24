-- src/ui/hud.lua — Affichage tête haute de l'exploration (Mission 06) :
-- or, clés anciennes, messages courts, et libellé du bouton contextuel.
-- Placeholders vectoriels + police par défaut (police bitmap en Mission 11).
local display = require("src.platform.display")
local text = require("src.ui.text")
local cfg = require("data.interactions")
local pcfg = require("data.dangers").portraits
local SpeechBubble = require("src.ui.speech_bubble")
local MAX_LIVES = require("data.dangers").health.lives_per_world
local FADE = 1.2 -- s : fondu d'un cœur de vie perdu

local Hud = {}
Hud.__index = Hud

-- mm réduits pour les petits écrans (20/12/2026, display.ui_scale) ; police à la même échelle
local function hmm(v) return display.mm(v) * display.ui_scale() end
local function hfont(name) return text.scaled(name, display.ui_scale()) end
-- Échelle du portrait et des cadres : entière (≥ 2) sur ordinateur ; sur petit écran, libre (le minimum
-- ×2 gardait un portrait énorme sur téléphone, 20/12/2026)
local function frame_k(fw)
  local v = hmm(pcfg.size_mm) / fw
  if display.ui_scale() < 1 then return math.max(0.75, v) end
  return math.max(2, math.floor(v))
end

local function load_image(path)
  if not love.filesystem.getInfo(path, "file") then return nil end
  local img = love.graphics.newImage(path)
  img:setFilter("nearest", "nearest")
  return img
end

function Hud.new()
  local self = setmetatable({}, Hud)
  self.messages = {}
  self.bubble = SpeechBubble.new() -- les messages sont dits par le héros, dans une bulle de BD
  self.portraits = load_image(pcfg.image)
  self.frame = load_image(pcfg.frame)
  -- Compteur d'or : pile de pièces (illustration du développeur) dans un cadre du même style
  self.gold_icon = load_image("assets/gfx/gold_icon.png")
  self.gold_frame = load_image("assets/gfx/gold_frame.png")
  self.hourglass_icon = load_image("assets/gfx/hourglass_icon.png") -- compteurs d'accessoires (07/12/2026)
  self.antidote_icon = load_image("assets/gfx/antidote_icon.png")
  self.portrait_quads = {}
  if self.portraits then
    for i, name in ipairs(pcfg.order) do
      self.portrait_quads[name] = love.graphics.newQuad((i - 1) * pcfg.size, 0, pcfg.size, pcfg.size,
        self.portraits:getDimensions())
    end
  end
  self.portrait_bottom = 0
  return self
end

-- Portrait dans son cadre, en haut à gauche ; à droite : cœurs et vies. Retourne le bas du cadre.
function Hud:draw_portrait(info, font)
  local lg = love.graphics
  local safe, mm = display.safe, hmm
  local fw = self.frame and self.frame:getWidth() or (pcfg.size + pcfg.border * 2)
  local k = frame_k(fw)
  local x, y = math.floor(safe.x + mm(2)), math.floor(safe.y + mm(2))
  if self.frame then lg.setColor(1, 1, 1, 1); lg.draw(self.frame, x, y, 0, k, k) end
  local name = info.portrait or pcfg.by_lives[info.lives or 9] or "neutral"
  local q = self.portrait_quads[name]
  if q then
    if info.poisoned then lg.setColor(0.75, 1, 0.65, 1) else lg.setColor(1, 1, 1, 1) end
    lg.draw(self.portraits, q, x + pcfg.border * k, y + pcfg.border * k, 0, k, k)
  end
  -- À droite du cadre : 9 cœurs de vies (04/12/2026), puis les pattes de santé du temple
  local fh = font:getHeight()
  local hx = x + fw * k + mm(2)
  if info.lives then
    local s = fh * 0.95
    lg.setColor(0, 0, 0, 0.35)
    lg.rectangle("fill", hx - mm(0.8), y - mm(0.3), MAX_LIVES * s * 1.08 + mm(1), s + mm(0.8), mm(0.8))
    for i = 1, MAX_LIVES do
      self:draw_life_heart(i, info.lives, hx + (i - 1) * s * 1.08, y, s)
    end
  end
  if info.max_hearts then
    local s = fh * 1.05
    local py = y + fh * 1.3
    lg.setColor(0, 0, 0, 0.35)
    lg.rectangle("fill", hx - mm(0.8), py - mm(0.3), info.max_hearts * s * 1.15 + mm(1), s + mm(0.8), mm(0.8))
    for i = 1, info.max_hearts do
      self.paw(hx + (i - 1) * s * 1.15, py, s, i <= info.hearts, info.poisoned)
    end
  end
  self.portrait_bottom = y + fw * k
  -- bord droit du bloc portrait + vies + pattes (le compteur d'or se place juste à côté)
  local right = x + fw * k
  if info.lives then right = math.max(right, hx + MAX_LIVES * fh * 0.95 * 1.08 + mm(0.2)) end
  if info.max_hearts then right = math.max(right, hx + info.max_hearts * fh * 1.05 * 1.15 + mm(0.2)) end
  self.portrait_right = right
  return self.portrait_bottom
end

-- Cadre décoratif étirable (découpe en 9 du cadre du compteur d'or : coins, bords, fond)
function Hud:draw_frame(x, y, w, h, k)
  local img = self.gold_frame
  local iw, ih = img:getDimensions()
  local b = 6 -- px de la bordure dans l'image
  if not self.frame_quads then
    local q = function(qx, qy, qw, qh) return love.graphics.newQuad(qx, qy, qw, qh, iw, ih) end
    self.frame_quads = {
      tl = q(0, 0, b, b), t = q(b, 0, iw - 2 * b, b), tr = q(iw - b, 0, b, b),
      l = q(0, b, b, ih - 2 * b), c = q(b, b, iw - 2 * b, ih - 2 * b), r = q(iw - b, b, b, ih - 2 * b),
      bl = q(0, ih - b, b, b), bm = q(b, ih - b, iw - 2 * b, b), br = q(iw - b, ih - b, b, b),
    }
  end
  local Q, lg = self.frame_quads, love.graphics
  local bk = b * k
  local sx, sy = (w - 2 * bk) / (iw - 2 * b), (h - 2 * bk) / (ih - 2 * b)
  lg.draw(img, Q.c, x + bk, y + bk, 0, sx, sy)
  lg.draw(img, Q.t, x + bk, y, 0, sx, k)
  lg.draw(img, Q.bm, x + bk, y + h - bk, 0, sx, k)
  lg.draw(img, Q.l, x, y + bk, 0, k, sy)
  lg.draw(img, Q.r, x + w - bk, y + bk, 0, k, sy)
  lg.draw(img, Q.tl, x, y, 0, k, k)
  lg.draw(img, Q.tr, x + w - bk, y, 0, k, k)
  lg.draw(img, Q.bl, x, y + h - bk, 0, k, k)
  lg.draw(img, Q.br, x + w - bk, y + h - bk, 0, k, k)
end

-- Une vie vient d'être perdue : le cœur n° index s'efface en fondu (en montant et en rétrécissant)
function Hud:lose_life(index)
  self.fade = { index = index, t0 = love.timer.getTime() }
end

-- Cœur de vie n° i (lives = vies restantes) : plein, en fondu, ou absent
function Hud:draw_life_heart(i, lives, x, y, s)
  if i <= lives then
    self.heart(x, y, s, true, false)
    return
  end
  local f = self.fade
  if f and f.index == i then
    local age = love.timer.getTime() - f.t0
    if age < FADE then
      local p = age / FADE
      local lg = love.graphics
      local sc = 1 - 0.4 * p
      local cx, cy = x + s / 2, y + s / 2 - p * s * 0.8
      lg.push()
      lg.translate(cx, cy)
      lg.scale(sc, sc)
      lg.translate(-s / 2, -s / 2)
      local r, g, b = 0.92, 0.18, 0.20
      local alpha = 1 - p
      -- éclat blanc au début du fondu
      if p < 0.25 then r, g, b = 1, 0.6 + p, 0.6 + p end
      self.heart(0, 0, s, true, false, { r, g, b, alpha })
      lg.pop()
    end
  end
end

-- Patte de chat (santé dans le temple) : coussinet et quatre doigts
function Hud.paw(x, y, s, full, poisoned)
  local lg = love.graphics
  if full then
    if poisoned then lg.setColor(0.45, 0.85, 0.30, 1) else lg.setColor(1.0, 0.72, 0.30, 1) end
  else
    lg.setColor(0.15, 0.10, 0.10, 0.8)
  end
  lg.ellipse("fill", x + s * 0.5, y + s * 0.66, s * 0.27, s * 0.22)
  lg.circle("fill", x + s * 0.2, y + s * 0.38, s * 0.11)
  lg.circle("fill", x + s * 0.38, y + s * 0.2, s * 0.11)
  lg.circle("fill", x + s * 0.62, y + s * 0.2, s * 0.11)
  lg.circle("fill", x + s * 0.8, y + s * 0.38, s * 0.11)
  if full then
    lg.setColor(0.4, 0.2, 0.08, 0.9)
    lg.setLineWidth(math.max(1, s * 0.06))
    lg.ellipse("line", x + s * 0.5, y + s * 0.66, s * 0.27, s * 0.22)
  end
end

-- Message urgent : remplace la bulle en cours et celles qui attendent
function Hud:message_now(str, important)
  if self.essential_only and not important then return end
  self.bubble.queue, self.bubble.current = {}, nil
  self:message(str, important)
end

-- important : info principale. Avec essential_only (écran tactile, 20/12/2026), seules celles-là sont dites,
-- pour ne pas gêner la vue
function Hud:message(str, important)
  if self.essential_only and not important then return end
  self.bubble:say(str)
  -- un même message répété remet simplement son minuteur à zéro
  for _, m in ipairs(self.messages) do
    if m.text == str then m.time = cfg.message_duration; return end
  end
  table.insert(self.messages, { text = str, time = cfg.message_duration })
  while #self.messages > 3 do table.remove(self.messages, 1) end
end

function Hud:update(dt)
  self.bubble:update(dt)
  for i = #self.messages, 1, -1 do
    local m = self.messages[i]
    m.time = m.time - dt
    if m.time <= 0 then table.remove(self.messages, i) end
  end
end

function Hud.shadowed(str, x, y)
  local lg = love.graphics
  local r, g, b, a = lg.getColor()
  lg.setColor(0, 0, 0, 0.8 * a)
  lg.print(str, x + 1, y + 1)
  lg.setColor(r, g, b, a)
  lg.print(str, x, y)
end

local exit_key_image
-- Clé des sorties (06/12/2026), à la hauteur du texte
local function exit_key_icon(x, y, s)
  if exit_key_image == nil then
    exit_key_image = false
    if love.filesystem.getInfo("assets/gfx/key_exit.png", "file") then
      exit_key_image = love.graphics.newImage("assets/gfx/key_exit.png")
      exit_key_image:setFilter("nearest", "nearest")
    end
  end
  if not exit_key_image then return 0 end
  local k = math.max(1, math.floor(s * 1.6 / exit_key_image:getHeight() + 0.5))
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(exit_key_image, math.floor(x), math.floor(y + (s - exit_key_image:getHeight() * k) / 2), 0, k, k)
  return exit_key_image:getWidth() * k
end

local key_image
local function key_icon(x, y, s)
  if key_image == nil then
    key_image = false
    if love.filesystem.getInfo("assets/gfx/key_ancient.png", "file") then
      key_image = love.graphics.newImage("assets/gfx/key_ancient.png")
      key_image:setFilter("nearest", "nearest")
    end
  end
  if key_image then -- clé du développeur, à la hauteur du texte
    local k = s * 1.1 / key_image:getHeight()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(key_image, x, y - s * 0.05, 0, k, k)
    return
  end
  local lg = love.graphics
  lg.setColor(1.0, 0.82, 0.30, 1)
  lg.setLineWidth(math.max(1, s * 0.18))
  lg.circle("line", x + s * 0.3, y + s * 0.5, s * 0.25)
  lg.rectangle("fill", x + s * 0.5, y + s * 0.42, s * 0.5, s * 0.16)
  lg.rectangle("fill", x + s * 0.82, y + s * 0.5, s * 0.12, s * 0.25)
end

function Hud.heart(x, y, s, full, poisoned, color)
  local lg = love.graphics
  local r = s * 0.27
  local function shape(mode)
    lg.circle(mode, x + s * 0.3, y + s * 0.35, r)
    lg.circle(mode, x + s * 0.7, y + s * 0.35, r)
    lg.polygon(mode, x + s * 0.06, y + s * 0.45, x + s * 0.94, y + s * 0.45, x + s * 0.5, y + s * 0.92)
  end
  if color then
    lg.setColor(color)
  elseif full then
    if poisoned then lg.setColor(0.45, 0.85, 0.30, 1) else lg.setColor(0.92, 0.18, 0.20, 1) end
  else
    lg.setColor(0.15, 0.10, 0.10, 0.8)
  end
  shape("fill")
end

local function cat_head(x, y, s)
  local lg = love.graphics
  lg.setColor(0.95, 0.62, 0.20, 1)
  lg.circle("fill", x + s * 0.5, y + s * 0.58, s * 0.36)
  lg.polygon("fill", x + s * 0.16, y + s * 0.5, x + s * 0.22, y + s * 0.08, x + s * 0.45, y + s * 0.3)
  lg.polygon("fill", x + s * 0.84, y + s * 0.5, x + s * 0.78, y + s * 0.08, x + s * 0.55, y + s * 0.3)
  lg.setColor(0.1, 0.07, 0.05, 1)
  lg.rectangle("fill", x + s * 0.34, y + s * 0.5, s * 0.08, s * 0.12)
  lg.rectangle("fill", x + s * 0.58, y + s * 0.5, s * 0.08, s * 0.12)
end

local heart, shadowed = Hud.heart, Hud.shadowed

-- Écran « une vie perdue » (D28). 20/12/2026 (demande du développeur) : dans le cadre du menu pause
-- (tablette de pierre, chapeau, torche, boussole), une ligne par case orange en lettrage gravé :
-- titre, les 9 cœurs sur deux cases (celui qui vient d'être perdu s'efface en montant), vies restantes,
-- ce qui se passe ensuite. Le cadre arrive avec un petit rebond sur un fond assombri.
local DEATH_PANEL = "assets/gfx/pause_panel.png"
local DEATH_SLOTS = require("data.pause_panel_layout")
local BANGERS = "assets/fonts/Bangers-Regular.ttf"
local death_fonts = {}
local function bangers(size)
  size = math.max(8, math.floor(size))
  if death_fonts[size] == nil then
    death_fonts[size] = love.filesystem.getInfo(BANGERS, "file") and love.graphics.newFont(BANGERS, size) or false
  end
  return death_fonts[size] or text.get("normal")
end

function Hud:draw_death(dying, duration)
  local lg = love.graphics
  local safe = display.safe
  local t = duration - dying.timer
  local a = math.min(1, t / 0.35)
  lg.push("all")
  lg.origin()
  lg.setColor(0, 0, 0, 0.65 * a)
  lg.rectangle("fill", 0, 0, lg.getDimensions())
  if self.death_panel == nil then
    self.death_panel = love.filesystem.getInfo(DEATH_PANEL, "file") and love.graphics.newImage(DEATH_PANEL) or false
    if self.death_panel then self.death_panel:setFilter("nearest", "nearest") end
  end

  local title = dying.lives_left > 0 and "Une vie perdue…" or "Plus de vies !"
  if dying.reason == "timeout" then title = "Le temple s'est effondré !" end
  local left = dying.lives_left
  local lives_line = left > 0 and string.format("Il reste %d vie%s", left, left > 1 and "s" or "") or "Les 9 vies reviennent"
  local next_line, keep_line
  if left <= 0 then
    next_line, keep_line = "Retour à la carte", "Le temple est à refaire"
  elseif dying.respawn then
    next_line, keep_line = "Je me relève ici", "L'idole toujours en main"
  else
    next_line, keep_line = "Retour à l'entrée", "Pièces, clés et reliques gardées"
  end

  if not self.death_panel then -- repli : texte simple
    local font = text.get("title")
    lg.setFont(font)
    lg.setColor(1, 0.85, 0.5, a)
    lg.printf(title, safe.x, safe.y + safe.h * 0.36, safe.w, "center")
    lg.setFont(text.get("normal"))
    lg.setColor(1, 1, 1, a)
    lg.printf(lives_line .. " — " .. next_line, safe.x, safe.y + safe.h * 0.36 + font:getHeight() + display.mm(3), safe.w, "center")
    lg.pop()
    return
  end

  local img = self.death_panel
  local iw, ih = img:getDimensions()
  local k = math.min(safe.h * 0.94 / ih, safe.w * 0.6 / iw)
  if k >= 1 then k = math.floor(k * 2) / 2 end -- demi-entier sur grand écran : pixels réguliers
  -- arrivée : léger rebond d'échelle
  local pop = t < 0.3 and (0.85 + 0.15 * (t / 0.3)) + 0.06 * math.sin(math.min(1, t / 0.3) * math.pi) or 1
  local kk = k * pop
  local cx, cy = safe.x + safe.w / 2, safe.y + safe.h / 2
  local px, py = cx - iw * kk / 2, cy - ih * kk / 2
  lg.setColor(1, 1, 1, a)
  lg.draw(img, px, py, 0, kk, kk)

  local function slot(i)
    local sl = DEATH_SLOTS[i]
    return px + sl.x * kk, py + sl.y * kk, sl.w * kk, sl.h * kk
  end
  local brown, red = { 0.28, 0.13, 0.04 }, { 0.55, 0.12, 0.02 }
  local function engraved(i, str, color, scale)
    local x, y, w, h = slot(i)
    local size = math.floor(h * (scale or 0.72))
    local f = bangers(size)
    while f:getWidth(str) > w * 0.92 and size > 8 do size = size - 1; f = bangers(size) end
    lg.setFont(f)
    local ty = math.floor(y + (h - f:getHeight()) / 2 + kk * 0.5)
    lg.setColor(1, 0.92, 0.7, 0.6 * a) -- reflet clair : texte gravé dans la pierre
    lg.printf(str, math.floor(x), ty + math.max(1, math.floor(kk)), math.floor(w), "center")
    lg.setColor(color[1], color[2], color[3], a)
    lg.printf(str, math.floor(x), ty, math.floor(w), "center")
  end
  engraved(1, title, red, 0.8)
  engraved(4, lives_line, brown)
  engraved(5, next_line, brown)
  engraved(6, keep_line, brown, 0.62)

  -- Les 9 cœurs sur les cases 2 (5 cœurs) et 3 (4 cœurs) ; celui qui vient d'être perdu s'efface
  local lost = left + 1
  local age = t - 0.45
  for i = 1, MAX_LIVES do
    local row = i <= 5 and 2 or 3
    local n = row == 2 and 5 or (MAX_LIVES - 5)
    local idx = row == 2 and i or (i - 5)
    local x, y, w, h = slot(row)
    local s = h * 0.78
    local step = s * 1.25
    local hx = x + w / 2 - (n * step - (step - s)) / 2 + (idx - 1) * step
    local hy = y + (h - s) / 2
    if i < lost then
      self.heart(hx, hy, s, true, false, { 0.85, 0.12, 0.12, a })
    elseif i == lost then
      local p = math.max(0, math.min(1, age / FADE))
      local sc = 1 + 0.5 * p
      lg.push()
      lg.translate(hx + s / 2, hy + s / 2 - p * s * 1.6)
      lg.scale(sc, sc)
      lg.translate(-s / 2, -s / 2)
      local c = p < 0.2 and { 1, 0.75, 0.6, a } or { 0.85, 0.12, 0.12, a * (1 - p) }
      self.heart(0, 0, s, true, false, c)
      lg.pop()
      if p > 0 then -- place vide laissée par le cœur
        self.heart(hx, hy, s, false, false, { 0.35, 0.18, 0.08, 0.6 * a * p })
      end
    else
      self.heart(hx, hy, s, false, false, { 0.35, 0.18, 0.08, 0.6 * a })
    end
  end
  lg.pop()
end

-- info : { gold, keys, hearts, max_hearts, poisoned, lives, items, prompt, controls }
function Hud:draw(info)
  local lg = love.graphics
  local safe, mm = display.safe, hmm
  local font = hfont("normal")
  lg.push("all")
  lg.origin()
  lg.setFont(font)
  local fh = font:getHeight()

  -- Cœurs, vies, or et clés : en haut, au centre
  -- Or du temple : pièces trouvées / pièces du temple (motive la recherche) ; sinon or de la partie
  local parts = info.temple_gold and string.format("%d / %d", info.temple_gold[1], info.temple_gold[2])
    or string.format("%d", info.gold or 0)
  local icon_w = math.floor(fh * 0.9)
  local with_portrait = self.portraits ~= nil and info.lives ~= nil
  if with_portrait then self:draw_portrait(info, font); lg.setFont(font) end
  local hearts_w = (info.max_hearts and not with_portrait) and (info.max_hearts * fh * 1.05 + mm(2)) or 0
  local lives_text = info.lives and string.format("×%d", info.lives) or ""
  local lives_w = (info.lives and not with_portrait) and (fh + font:getWidth(lives_text) + mm(3)) or 0
  local w = icon_w + font:getWidth(parts)
  local key_step = fh * 2.3 -- la clé est environ deux fois plus large que haute
  local key_w = (info.keys or 0) > 0 and (key_step * info.keys + mm(2)) or 0
  if info.exit_key then key_w = key_w + key_step * 1.6 + mm(2) end
  local total = hearts_w + lives_w + w + key_w
  local x0 = math.floor(safe.x + (safe.w - total) / 2)
  local x = x0 + hearts_w + lives_w
  local y = math.floor(safe.y + mm(2))
  local framed = with_portrait and self.gold_frame ~= nil and self.gold_icon ~= nil
  if framed then
    -- Cadre décoratif + pile de pièces, compteur en grands chiffres, clés à droite (même échelle que le portrait)
    local pfw = self.frame and self.frame:getWidth() or 58
    local k = frame_k(pfw)
    local gw, gh = self.gold_frame:getWidth() * k, self.gold_frame:getHeight() * k
    local big = hfont("title")
    local tw = big:getWidth(parts)
    -- 06/12/2026 : contre le bloc du chat (portrait, vies, pattes), en haut à gauche
    local bx = math.floor((self.portrait_right or safe.x) + mm(3))
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.gold_frame, bx, y, 0, k, k)
    local iw, ih = self.gold_icon:getWidth() * k, self.gold_icon:getHeight() * k
    lg.draw(self.gold_icon, math.floor(bx + (gw - iw) / 2), math.floor(y + (gh - ih) / 2), 0, k, k)
    local tx = bx + gw + mm(2)
    local ty = math.floor(y + (gh - big:getHeight()) / 2)
    lg.setColor(0, 0, 0, 0.45)
    lg.rectangle("fill", tx - mm(1), ty - mm(0.5), tw + key_w + mm(2), big:getHeight() + mm(1), mm(1))
    self.gold_right = tx + tw + key_w + mm(1) -- le chrono se décale s'il touche ce bloc
    self.gold_center = (bx + self.gold_right) / 2 -- bulle du héros sur l'écran tactile (20/12/2026)
    lg.setFont(big)
    local done = info.temple_gold and info.temple_gold[1] >= info.temple_gold[2] and info.temple_gold[2] > 0
    if done then lg.setColor(0.6, 1, 0.5, 1) else lg.setColor(1, 0.86, 0.35, 1) end
    shadowed(parts, tx, ty)
    lg.setFont(font)
    for kk = 1, info.keys or 0 do
      key_icon(tx + tw + mm(2) + (kk - 1) * key_step, y + (gh - fh) / 2, fh)
    end
    if info.exit_key then
      exit_key_icon(tx + tw + mm(2) + (info.keys or 0) * key_step + mm(1), y + (gh - fh) / 2, fh)
    end
    -- Accessoires à la suite de l'or, dans le même cadre (07/12/2026) : sabliers puis antidotes.
    -- Grisé sans charge ; lueur qui pulse : bleue pendant le sablier, verte si empoisonné avec un antidote.
    local it = info.items
    local function counter(icon, charges, label, glow, label_color)
      local hx = math.floor(self.gold_right + mm(3))
      if glow then
        lg.setColor(glow[1], glow[2], glow[3], 0.35 + 0.15 * math.sin(love.timer.getTime() * 6))
        lg.rectangle("fill", hx - k, y - k, gw + 2 * k, gh + 2 * k, 3 * k, 3 * k)
      end
      lg.setColor(1, 1, 1, 1)
      lg.draw(self.gold_frame, hx, y, 0, k, k)
      local hw, hh = icon:getWidth() * k, icon:getHeight() * k
      if charges == 0 and not glow then lg.setColor(0.45, 0.45, 0.45, 1) end
      lg.draw(icon, math.floor(hx + (gw - hw) / 2), math.floor(y + (gh - hh) / 2), 0, k, k)
      local lw = big:getWidth(label)
      local lx = hx + gw + mm(2)
      lg.setColor(0, 0, 0, 0.45)
      lg.rectangle("fill", lx - mm(1), ty - mm(0.5), lw + mm(2), big:getHeight() + mm(1), mm(1))
      lg.setFont(big)
      if label_color then lg.setColor(label_color)
      elseif charges == 0 then lg.setColor(0.6, 0.6, 0.6, 1)
      else lg.setColor(1, 0.86, 0.35, 1) end
      shadowed(label, lx, ty)
      lg.setFont(font)
      self.gold_right = lx + lw + mm(1)
    end
    -- sablier : pas de bouton tactile (20/12/2026), compteur masqué sur l'écran tactile
    local touch = info.controls and info.controls.visible
    if it and self.hourglass_icon and not touch then
      local charges = it.charges.hourglass or 0
      local active = (it.hourglass or 0) > 0
      counter(self.hourglass_icon, charges, active and string.format("%d s", math.ceil(it.hourglass)) or ("×" .. charges),
        active and { 0.4, 0.6, 1 } or nil, active and { 0.6, 0.8, 1, 1 } or nil)
    end
    if it and self.antidote_icon then
      local charges = it.charges.antidote or 0
      local needed = info.poisoned and charges > 0
      counter(self.antidote_icon, charges, "×" .. charges, needed and { 0.3, 1, 0.3 } or nil,
        needed and { 0.6, 1, 0.55, 1 } or nil)
    end
    -- le chrono reste en haut au centre ; minuteur et messages passent sous le cadre de l'or
    y = y + gh - fh
  else
  lg.setColor(0, 0, 0, 0.45)
  lg.rectangle("fill", x0 - mm(1.5), y - mm(0.8), total + mm(3), fh + mm(1.6), mm(1))
  if info.max_hearts and not with_portrait then
    for k = 1, info.max_hearts do
      heart(x0 + (k - 1) * fh * 1.05, y, fh, k <= info.hearts, info.poisoned)
    end
  end
  if info.lives and not with_portrait then
    local lx = x0 + hearts_w
    cat_head(lx, y, fh)
    lg.setColor(1, 1, 1, 1)
    shadowed(lives_text, lx + fh + mm(0.5), y)
  end
  lg.setColor(1.0, 0.85, 0.35, 1)
  lg.circle("fill", x + fh * 0.35, y + fh * 0.5, fh * 0.3)
  lg.setColor(0.6, 0.4, 0.1, 1)
  lg.circle("line", x + fh * 0.35, y + fh * 0.5, fh * 0.3)
  lg.setColor(1, 1, 1, 1)
  shadowed(parts, x + icon_w, y)
  for k = 1, info.keys or 0 do
    key_icon(x + w + mm(2) + (k - 1) * key_step, y, fh)
  end
  end -- framed

  -- Salle au trésor ouverte : temps avant que ses pièces disparaissent
  if info.vault_time then
    local label = string.format("Pièces : %d s", math.ceil(info.vault_time))
    local lw = font:getWidth(label)
    local lx = math.floor(safe.x + (safe.w - lw) / 2)
    local ly = math.floor(y + fh + mm(1.5))
    lg.setColor(0, 0, 0, 0.5)
    lg.rectangle("fill", lx - mm(1.5), ly - mm(0.5), lw + mm(3), fh + mm(1), mm(1))
    if info.vault_time < 4 and math.floor(info.vault_time * 4) % 2 == 0 then lg.setColor(1, 0.3, 0.2, 1)
    else lg.setColor(1, 0.85, 0.35, 1) end
    shadowed(label, lx, ly)
    y = ly
  end

  -- Compte à rebours de l'évasion : gros chiffres en haut au centre, dans un cadre décoratif
  -- (même cadre que le portrait et le compteur d'or, 06/12/2026), rouges et clignotants sous 10 s
  if info.countdown then
    local big = hfont("title")
    lg.setFont(big)
    local tl = info.countdown
    local label = string.format("%d:%02d", math.floor(tl / 60), math.floor(tl % 60))
    local bw = big:getWidth(label)
    local bx = math.floor(safe.x + (safe.w - bw) / 2)
    local by = math.floor(y + fh + mm(2))
    local urgent = tl < 10
    local bottom = nil
    if self.gold_frame then
      local pfw = self.frame and self.frame:getWidth() or 58
      local k = frame_k(pfw)
      local pad = mm(2.5)
      local fw2 = bw + pad * 2 + 12 * k
      local fh2 = math.max(big:getHeight() + pad, self.gold_frame:getHeight() * k * 0.75)
      local fx = math.floor(safe.x + (safe.w - fw2) / 2)
      if self.gold_right and fx < self.gold_right + mm(3) then fx = math.floor(self.gold_right + mm(3)) end
      local fy = math.floor(safe.y + mm(2))
      local pulse = urgent and (0.5 + 0.5 * math.sin(love.timer.getTime() * 12)) or 0
      lg.setColor(1, 1 - 0.5 * pulse, 1 - 0.6 * pulse, 1)
      self:draw_frame(fx, fy, fw2, fh2, k)
      bx = math.floor(fx + (fw2 - bw) / 2)
      by = math.floor(fy + (fh2 - big:getHeight()) / 2)
      bottom = fy + fh2 + mm(1)
    else
      lg.setColor(0, 0, 0, 0.5)
      lg.rectangle("fill", bx - mm(2), by - mm(0.5), bw + mm(4), big:getHeight() + mm(1), mm(1))
    end
    if urgent and math.floor(tl * 4) % 2 == 0 then lg.setColor(1, 0.25, 0.15, 1)
    elseif urgent then lg.setColor(1, 0.6, 0.4, 1)
    else lg.setColor(1, 0.92, 0.6, 1) end
    shadowed(label, bx, by)
    lg.setFont(font)
    y = (bottom or (by + big:getHeight())) - fh -- les messages passent sous le chrono
  end

  -- Accessoires au clavier (sur mobile, les charges sont sur les boutons)
  local controls = info.controls
  if info.items and not (controls and controls.visible) then
    local small = hfont("small")
    lg.setFont(small)
    local names = { "Sablier", "Torche", "Antidote" }
    local kl = require("data.input").key_labels
    local keys = { kl.item_1, kl.item_2, kl.item_3 }
    local sx, sy = math.floor(safe.x + mm(2)), math.floor(safe.y + safe.h - small:getHeight() - mm(2))
    local it = info.items
    for i, name in ipairs({ "hourglass", "torch", "antidote" }) do
      local remaining = (name == "hourglass" and it.hourglass) or (name == "torch" and it.torch) or 0
      local label = string.format("%s %s ×%d%s", keys[i], names[i], it.charges[name],
        remaining > 0 and string.format(" (%d s)", math.ceil(remaining)) or "")
      local lw = small:getWidth(label)
      lg.setColor(0, 0, 0, 0.45)
      lg.rectangle("fill", sx - mm(0.8), sy - mm(0.4), lw + mm(1.6), small:getHeight() + mm(0.8), mm(0.8))
      if it.charges[name] > 0 or remaining > 0 then lg.setColor(1, 0.95, 0.8, 1) else lg.setColor(0.6, 0.6, 0.6, 1) end
      shadowed(label, sx, sy)
      sx = sx + lw + mm(3)
    end
    lg.setFont(font)
  end

  -- Messages : dans une bulle de BD au-dessus du héros (info.speaker : sa tête à l'écran) ; sinon
  -- sous l'or, au centre
  local my = y + fh + mm(3)
  local in_bubble = info.speaker and self.bubble.image
  for _, m in ipairs(in_bubble and {} or self.messages) do
    local a = math.min(1, m.time / 0.3)
    local mw = font:getWidth(m.text)
    local mx = math.floor(safe.x + (safe.w - mw) / 2)
    lg.setColor(0, 0, 0, 0.5 * a)
    lg.rectangle("fill", mx - mm(1.5), my - mm(0.5), mw + mm(3), fh + mm(1), mm(1))
    lg.setColor(1, 0.95, 0.8, a)
    shadowed(m.text, mx, my)
    my = my + fh + mm(1.5)
  end

  -- Libellé du bouton contextuel : au-dessus du bouton tactile, ou en bas au centre au clavier
  if info.prompt then
    local b = controls and controls.visible and controls.interact
    local label = b and info.prompt or (require("data.input").key_labels.interact .. " : " .. info.prompt)
    local lw = font:getWidth(label)
    local lx, ly
    if b then
      lx = math.floor(b.x - lw / 2)
      ly = math.floor(b.y - b.radius - fh - mm(1.5))
      lx = math.min(lx, math.floor(safe.x + safe.w - lw - mm(1)))
    else
      lx = math.floor(safe.x + (safe.w - lw) / 2)
      ly = math.floor(safe.y + safe.h - fh - mm(4))
    end
    lg.setColor(0, 0, 0, 0.55)
    lg.rectangle("fill", lx - mm(1.2), ly - mm(0.5), lw + mm(2.4), fh + mm(1), mm(1))
    lg.setColor(1.0, 0.86, 0.40, 1)
    shadowed(label, lx, ly)
  end
  lg.pop()
end

-- Bulle de BD du héros (dessinée par la scène après la mini-carte, pour passer par-dessus) :
-- speaker = tête du héros à l'écran ; la bulle reste sous la rangée du haut (cœurs, or)
-- top (20/12/2026, écran tactile) : bulle en haut, par-dessus le compteur de pièces, queue vers le bas
function Hud:draw_bubble(speaker, top_mode)
  if not (speaker and self.bubble.image) then return end
  local safe, mm = display.safe, hmm
  local top = safe.y + mm(14)
  love.graphics.push("all")
  love.graphics.origin()
  if top_mode then
    self.bubble:draw(0, 0, { x = safe.x + mm(2), y = safe.y + mm(1), w = safe.w - mm(4), h = safe.h - mm(2) },
      { top = true, cx = self.gold_center })
  else
    self.bubble:draw(speaker[1], speaker[2],
      { x = safe.x + mm(2), y = top, w = safe.w - mm(4), h = safe.y + safe.h - top - mm(2) })
  end
  love.graphics.pop()
end

return Hud

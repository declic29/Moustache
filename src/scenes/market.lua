-- src/scenes/market.lua — Marché de la carte du monde (23/12/2026, demande du développeur), empilé
-- au-dessus de la carte. Cadre doré, lettrage BD ; une ligne par objet (icône, nom, effet, prix).
-- Toucher une ligne (ou Action sur la ligne choisie) : achat. Haut / Bas : choisir. Échap / Retour /
-- B / « Fermer » : retour à la carte.
-- 24/12/2026 : le marchand grenouille et son stand (planche du développeur) à gauche du cadre ; il parle
-- dans une bulle (accueil, achat, refus) et s'anime : repos, geste de présentation après un achat,
-- main au menton quand ce n'est pas possible.
local scenes = require("src.core.scene_manager")
local display = require("src.platform.display")
local text = require("src.ui.text")
local session = require("src.progression.session")
local actions = require("src.input.actions")
local sfx = require("src.audio.sfx")
local market = require("src.progression.market")
local Hud = require("src.ui.hud")
local StoneButton = require("src.ui.stone_button")
local widgets = require("src.ui.widgets")
local dcfg = require("data.dangers")

local Market = {}
Market.__index = Market

local FONT_PATH = "assets/fonts/Bangers-Regular.ttf"
local POP_TIME = 0.25
-- Animations du marchand (images de assets/gfx/market_merchant.png, 1 à 12) : { images, durée d'une image }
local MERCHANT_ANIMS = {
  idle = { frames = { 1, 2, 3, 4, 3, 2 }, dt = 0.28, loop = true },
  hello = { frames = { 5, 6, 7, 8, 7, 8, 7, 6, 5 }, dt = 0.13 },
  sold = { frames = { 9, 7, 8, 7, 11, 11, 11, 12, 12 }, dt = 0.13 },
  no = { frames = { 10, 10, 10, 10, 10, 10, 9 }, dt = 0.16 },
}
local WELCOME = "Bienvenue, cher chat ! Tout se paie en pièces d'or."
local fonts = {}
local function bd_font(size)
  size = math.max(8, math.floor(size))
  if fonts[size] == nil then
    fonts[size] = love.filesystem.getInfo(FONT_PATH, "file") and love.graphics.newFont(FONT_PATH, size) or false
  end
  return fonts[size] or text.get("normal")
end

local function image(path)
  if not love.filesystem.getInfo(path, "file") then return nil end
  local img = love.graphics.newImage(path)
  img:setFilter("nearest", "nearest")
  return img
end

-- world_id : monde de la carte (vies de ce monde)
function Market.new(world_id, ambience)
  local self = setmetatable({}, Market)
  self.transparent = true
  self.pausable = false
  self.t = 0
  self.world_id = world_id
  self.ambience = ambience -- bruit de fond de la carte, gardé pendant le marché
  self.selected = 1
  self.flash = {} -- id → { t, ok } : clignotement après un achat (vert) ou un refus (rouge)
  self.hud = Hud.new()
  self.icons = {
    antidote = image("assets/gfx/antidote_icon.png"),
    hourglass = image("assets/gfx/hourglass_icon.png"),
  }
  local sheet = image("assets/gfx/market_icons.png")
  if sheet then
    local h = sheet:getHeight()
    for i, id in ipairs({ "life", "compass", "map" }) do
      self.icons[id] = { img = sheet, quad = love.graphics.newQuad((i - 1) * h, 0, h, h, sheet:getDimensions()) }
    end
  end
  self.gold_icon = image("assets/gfx/gold_icon.png")
  local mimg = love.filesystem.getInfo("assets/gfx/market_merchant.png", "file") and love.graphics.newImage("assets/gfx/market_merchant.png")
  if mimg then
    mimg:setFilter("linear", "linear")
    local n = 12
    local fw, fh = mimg:getWidth() / n, mimg:getHeight()
    self.merchant = { img = mimg, w = fw, h = fh, quads = {} }
    for i = 1, n do self.merchant.quads[i] = love.graphics.newQuad((i - 1) * fw, 0, fw, fh, mimg:getDimensions()) end
  end
  self:play("hello")
  self.talk = sfx.play("merchant_talk") -- la grenouille parle (son du développeur, 24/12/2026)
  self.note, self.note_t = WELCOME, nil
  self.close = widgets.button({ label = "Fermer", on_press = function() self:leave() end })
  self:layout()
  actions.reset()
  return self
end

function Market:play(name) self.anim, self.anim_t = MERCHANT_ANIMS[name], 0 end

function Market:merchant_frame()
  local a = self.anim
  local i = math.floor(self.anim_t / a.dt) + 1
  if i > #a.frames then
    if a.loop then i = (i - 1) % #a.frames + 1 else self:play("idle") return self:merchant_frame() end
  end
  return a.frames[i]
end

function Market:prog() return session.profile.data.progression end
function Market:ctx() return { world = self.world_id, max_lives = dcfg.health.lives_per_world } end

function Market:layout()
  local safe, mm = display.safe, display.mm
  local H = love.graphics.getHeight()
  self.bw = math.min(safe.w * 0.9, H * 1.55)
  self.bh = safe.h * 0.9
  self.bx = math.floor(safe.x + (safe.w - self.bw) / 2)
  self.by = math.floor(safe.y + (safe.h - self.bh) / 2)
  self.k = math.max(2, math.floor(mm(1.2)))
  local inner = self.bh - 12 * self.k
  self.title_h = inner * 0.16
  self.foot_h = inner * 0.15
  self.row_h = (inner - self.title_h - self.foot_h) / #market.items
  -- colonne du marchand à gauche, objets à droite
  self.mw = math.floor((self.bw - 20 * self.k) * 0.34)
  self.rows = {}
  local y = self.by + 6 * self.k + self.title_h
  local rx = self.bx + 10 * self.k + self.mw + 4 * self.k
  for i = 1, #market.items do
    self.rows[i] = { x = rx, y = y + (i - 1) * self.row_h, w = self.bx + self.bw - 10 * self.k - rx, h = self.row_h }
  end
  local bk = StoneButton.image() and StoneButton.scale_for(math.min(mm(9), self.foot_h * 0.8)) or nil
  self.button_k = bk
  local bh = bk and StoneButton.size(bk) or math.floor(self.foot_h * 0.7)
  local bw = bk and math.ceil(StoneButton.width_for("Fermer", bk)) or math.floor(mm(26))
  self.close:set_rect(math.floor(self.bx + self.bw - 10 * self.k - bw),
    math.floor(self.by + self.bh - 6 * self.k - self.foot_h + (self.foot_h - bh) / 2), bw, bh)
end

function Market:display_changed() self:layout() end

function Market:leave()
  if self.closed then return end
  self.closed = true
  if self.talk then pcall(self.talk.stop, self.talk) end -- elle se tait quand on part
  sfx.play("menu_select")
  session.profile:save()
  scenes.pop()
end

function Market:buy(i)
  local it = market.items[i]
  self.selected = i
  local ok, why = market.buy(self:prog(), it.id, self:ctx())
  self.flash[it.id] = { t = 0, ok = ok }
  if ok then
    sfx.play("shelf_drop")
    session.profile:save()
    self:play("sold")
    self.note = it.id == "life" and "Une vie toute neuve ! Prenez-en soin, cher chat."
      or (it.name .. " : excellent choix ! Il vous servira dans le prochain labyrinthe.")
  else
    sfx.play("door_blocked")
    self:play("no")
    local missing = market.price(self:prog(), it.id) - market.purse(self:prog())
    self.note = (why == "poor" and string.format("Hélas, il vous manque %d pièce%s…", missing, missing > 1 and "s" or ""))
      or (why == "owned" and "Vous l'avez déjà ! Il vous attend dans le prochain labyrinthe.")
      or (why == "full" and "Vos 9 vies sont au complet, cher chat !") or "Impossible, j'en ai peur."
  end
  self.note_t = 0
end

function Market:update(dt)
  self.t = self.t + dt
  self.anim_t = self.anim_t + dt
  if self.ambience then require("src.audio.music").want_ambience(self.ambience) end
  if self.note_t then self.note_t = self.note_t + dt end
  for _, f in pairs(self.flash) do f.t = f.t + dt end
  if actions.consume("pause") then self:leave() return end
  -- manette / joystick : haut et bas changent de ligne (un pas par poussée)
  local my = actions.move_y()
  if math.abs(my) > 0.6 then
    if not self.nav_held then
      self.nav_held = true
      self.selected = (self.selected - 1 + (my > 0 and 1 or -1)) % #market.items + 1
    end
  elseif math.abs(my) < 0.3 then
    self.nav_held = false
  end
  if actions.consume("interact") then self:buy(self.selected) end
end

function Market:keypressed(key)
  if key == "up" or key == "w" or key == "z" then
    self.selected = (self.selected - 2) % #market.items + 1
  elseif key == "down" or key == "s" then
    self.selected = self.selected % #market.items + 1
  elseif key == "escape" or key == "backspace" or key == "m" then
    self:leave()
  end
end

function Market:menu_back() self:leave() end

function Market:pointer_pressed(id, x, y)
  if self.close:pointer_pressed(id, x, y) then return end
  for i, r in ipairs(self.rows) do
    if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h then self:buy(i) return end
  end
  -- toucher en dehors du cadre : fermer
  if x < self.bx or x > self.bx + self.bw or y < self.by or y > self.by + self.bh then self:leave() end
end
function Market:pointer_moved(id, x, y) self.close:pointer_moved(id, x, y) end
function Market:pointer_released(id, x, y) self.close:pointer_released(id, x, y) end
function Market:pointer_cancel_all() widgets.cancel_all({ self.close }) end

local function outlined(str, x, y, font, color, align, w)
  local lg = love.graphics
  lg.setFont(font)
  local o = math.max(1, math.floor(font:getHeight() / 16))
  lg.setColor(0.12, 0.06, 0.02, color[4] or 1)
  for dx = -o, o, o do
    for dy = -o, o, o do
      if dx ~= 0 or dy ~= 0 then lg.printf(str, x + dx, y + dy, w, align) end
    end
  end
  lg.setColor(color)
  lg.printf(str, x, y, w, align)
end

function Market:draw_icon(id, cx, cy, size)
  local ic = self.icons[id]
  if not ic then return end
  local lg = love.graphics
  lg.setColor(1, 1, 1, 1)
  if ic.quad then
    local _, _, qw, qh = ic.quad:getViewport()
    local s = math.max(1, math.floor(size / math.max(qw, qh) + 0.5))
    lg.draw(ic.img, ic.quad, math.floor(cx - qw * s / 2), math.floor(cy - qh * s / 2), 0, s, s)
  else
    local s = math.max(1, math.floor(size / math.max(ic:getDimensions()) + 0.5))
    lg.draw(ic, math.floor(cx - ic:getWidth() * s / 2), math.floor(cy - ic:getHeight() * s / 2), 0, s, s)
  end
end

-- Marchand en bas de sa colonne, bulle de paroles au-dessus
function Market:draw_merchant()
  local lg = love.graphics
  local k = self.k
  local cx0 = self.bx + 8 * k
  local top = self.by + 6 * k + self.title_h
  local bottom = self.by + self.bh - 7 * k
  local colw = self.mw
  local m = self.merchant
  local mh = 0
  if m then
    local s = math.min(colw / m.w, (bottom - top) * 0.62 / m.h)
    mh = m.h * s
    lg.setColor(0, 0, 0, 0.35)
    lg.ellipse("fill", cx0 + colw / 2, bottom - mh * 0.03, m.w * s * 0.42, mh * 0.05)
    lg.setColor(1, 1, 1, 1)
    lg.draw(m.img, m.quads[self:merchant_frame()], math.floor(cx0 + (colw - m.w * s) / 2), math.floor(bottom - mh), 0, s, s)
  end
  -- bulle
  local msg = self.note or WELCOME
  local bf = bd_font(math.max(display.mm(3.2), self.row_h * 0.26))
  local pad = bf:getHeight() * 0.45
  local bw = colw - 2 * k
  local _, wrapped = bf:getWrap(msg, bw - 2 * pad)
  local bh = #wrapped * bf:getHeight() + 2 * pad
  local bx = cx0 + k
  local by = math.max(top + k, bottom - mh - bh - bf:getHeight() * 0.9)
  local pop = math.min(1, (self.note_t or 1) / 0.15)
  lg.push()
  lg.translate(bx + bw / 2, by + bh)
  lg.scale(0.85 + 0.15 * pop, 0.85 + 0.15 * pop)
  lg.translate(-(bx + bw / 2), -(by + bh))
  local tail_x = bx + bw * 0.55
  lg.setColor(0.2, 0.1, 0.04, 1)
  lg.rectangle("fill", bx - 2, by - 2, bw + 4, bh + 4, pad, pad)
  lg.polygon("fill", tail_x - pad - 2, by + bh, tail_x + pad + 2, by + bh, tail_x + 2, by + bh + pad * 1.6 + 3)
  lg.setColor(1, 0.96, 0.86, 1)
  lg.rectangle("fill", bx, by, bw, bh, pad, pad)
  lg.polygon("fill", tail_x - pad, by + bh - 1, tail_x + pad, by + bh - 1, tail_x, by + bh + pad * 1.6)
  lg.setColor(0.25, 0.13, 0.05, 1)
  lg.setFont(bf)
  lg.printf(msg, bx + pad, by + pad, bw - 2 * pad, "center")
  lg.pop()
end

function Market:draw()
  local lg = love.graphics
  local W, H = lg.getDimensions()
  local pop = math.min(1, self.t / POP_TIME)
  lg.push("all")
  lg.setColor(0, 0, 0, 0.55 * pop)
  lg.rectangle("fill", 0, 0, W, H)
  -- petit « pop » d'ouverture
  local sc = 0.9 + 0.1 * pop
  lg.translate(W / 2, H / 2)
  lg.scale(sc, sc)
  lg.translate(-W / 2, -H / 2)
  local k = self.k
  if self.hud.gold_frame then
    lg.setColor(1, 1, 1, 1)
    self.hud:draw_frame(self.bx, self.by, self.bw, self.bh, k)
  end
  lg.setColor(0.10, 0.06, 0.03, 0.82)
  lg.rectangle("fill", self.bx + 6 * k, self.by + 6 * k, self.bw - 12 * k, self.bh - 12 * k)
  -- titre et bourse
  local x0, w0 = self.bx + 10 * k, self.bw - 20 * k
  local tf = bd_font(self.title_h * 0.72)
  outlined("Le Marché", x0, self.by + 6 * k + (self.title_h - tf:getHeight()) / 2, tf, { 1, 0.82, 0.3, 1 }, "left", w0)
  local purse = market.purse(self:prog())
  local pf = bd_font(self.title_h * 0.5)
  local ptxt = purse .. " pièces"
  local pw = pf:getWidth(ptxt)
  local py = self.by + 6 * k + (self.title_h - pf:getHeight()) / 2
  outlined(ptxt, x0, py, pf, { 1, 0.9, 0.45, 1 }, "right", w0)
  if self.gold_icon then
    local gs = math.max(1, math.floor(self.title_h * 0.55 / self.gold_icon:getHeight()))
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.gold_icon, math.floor(x0 + w0 - pw - self.gold_icon:getWidth() * gs - k * 3),
      math.floor(self.by + 6 * k + (self.title_h - self.gold_icon:getHeight() * gs) / 2), 0, gs, gs)
  end
  -- lignes
  local prog, ctx = self:prog(), self:ctx()
  local nf, df = bd_font(self.row_h * 0.36), bd_font(self.row_h * 0.27)
  for i, it in ipairs(market.items) do
    local r = self.rows[i]
    local ok, why = market.can_buy(prog, it.id, ctx)
    local fl = self.flash[it.id]
    if i == self.selected then
      local pulse = 0.5 + 0.5 * math.sin(self.t * 4)
      lg.setColor(1, 0.85, 0.4, 0.10 + 0.06 * pulse)
      lg.rectangle("fill", r.x, r.y + 2, r.w, r.h - 4, 4, 4)
      lg.setColor(1, 0.85, 0.4, 0.5)
      lg.rectangle("line", r.x + 0.5, r.y + 2.5, r.w - 1, r.h - 5, 4, 4)
    elseif i % 2 == 0 then
      lg.setColor(1, 0.85, 0.5, 0.05)
      lg.rectangle("fill", r.x, r.y + 2, r.w, r.h - 4)
    end
    if fl and fl.t < 0.6 then
      local a = (1 - fl.t / 0.6) * 0.35
      if fl.ok then lg.setColor(0.3, 1, 0.4, a) else lg.setColor(1, 0.2, 0.15, a) end
      lg.rectangle("fill", r.x, r.y + 2, r.w, r.h - 4, 4, 4)
    end
    local isz = r.h * 0.72
    self:draw_icon(it.id, r.x + r.h * 0.55, r.y + r.h / 2, isz)
    local tx = r.x + r.h * 1.15
    local dim = (not ok and why == "poor") and 0.55 or 1
    outlined(it.name, tx, r.y + r.h * 0.12, nf, { 1 * dim, 0.95 * dim, 0.82 * dim, 1 }, "left", r.w)
    outlined(it.line, tx, r.y + r.h * 0.12 + nf:getHeight() * 0.95, df, { 0.92 * dim, 0.8 * dim, 0.62 * dim, 1 }, "left", r.w * 0.62)
    -- prix ou état, à droite
    local label, col
    if why == "owned" then label, col = "Dans mon sac", { 0.45, 1, 0.5, 1 }
    elseif why == "full" then label, col = "9 vies", { 0.7, 0.7, 0.7, 1 }
    else
      label = market.price(prog, it.id) .. " pièces"
      col = ok and { 1, 0.85, 0.3, 1 } or { 0.95, 0.4, 0.3, 1 }
    end
    outlined(label, r.x, r.y + (r.h - nf:getHeight()) / 2, nf, col, "right", r.w - k * 2)
  end
  self:draw_merchant()
  -- pied : rappel des règles et bouton « Fermer »
  local ff = bd_font(self.foot_h * 0.25)
  local fy = self.by + self.bh - 6 * k - self.foot_h + (self.foot_h - ff:getHeight()) / 2
  local fx = self.rows[1].x
  outlined("Chaque objet sert dans le prochain labyrinthe ; son prix monte à chaque achat.", fx, fy, ff,
    { 1, 0.95, 0.85, 0.8 }, "left", self.close.x - fx - k * 4)
  if not (self.button_k and StoneButton.draw(self.close, self.button_k)) then self.close:draw(text.get("normal")) end
  lg.pop()
end

return Market

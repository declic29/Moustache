-- src/scenes/result.lua — Écran de résultat d'une évasion réussie (Mission 08, GAME_RULES §9.4).
-- data : { score, medal, points, escape_time, countdown, exit_label, gold, secrets, relics, hearts,
--          beaten = { "score", "time", … }, first_escape = bool,
--          shelf = étages de l'étagère, un par monde commencé (17/12/2026, étages 18/12/2026) :
--          { { world, items = { { def, key } } } } ; shelf_new = { étage, place } de l'artefact qui vient
--          d'être rapporté (il tombe sur l'étagère) }
-- on_continue : appelé par le bouton (pour l'instant : retour au titre ; carte du monde en Mission 09)
local display = require("src.platform.display")
local text = require("src.ui.text")
local StoneButton = require("src.ui.stone_button")
local widgets = require("src.ui.widgets")
local sfx = require("src.audio.sfx")

-- Étagère des artefacts (17/12/2026, _sources/ui/make_shelf.py) : 5 places de 48 px à partir de 8 px,
-- dessus de la planche à 3 px du haut de l'image
local SHELF = { image = "assets/gfx/artifact_shelf.png", slots = 5, slot_w = 48, margin = 8, top_y = 3 }
local DROP_TIME = 0.55 -- le nouvel artefact tombe sur l'étagère
-- Les artefacts déjà rapportés apparaissent un par un (20/12/2026), puis le nouveau tombe
local APPEAR_START, APPEAR_STEP, APPEAR_TIME = 0.35, 0.12, 0.25
-- Cadre du tableau des scores (20/12/2026) : le panneau du menu pause, une ligne par case
local PANEL_IMAGE = "assets/gfx/pause_panel.png"
local SLOTS = require("data.pause_panel_layout")
local FONT_PATH = "assets/fonts/Bangers-Regular.ttf"
local bd_fonts = {}
local function bd_font(size)
  if bd_fonts[size] == nil then
    bd_fonts[size] = love.filesystem.getInfo(FONT_PATH, "file") and love.graphics.newFont(FONT_PATH, size) or false
  end
  return bd_fonts[size] or text.get("normal")
end

local Result = {}
Result.__index = Result

local function fmt_time(s)
  s = math.floor(s + 0.5)
  return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

function Result.new(data, on_continue)
  local self = setmetatable({}, Result)
  self.data = data
  self.pausable = false
  self.pad_menu = true -- « Continuer » à la manette (A) ou au clavier (Entrée), 16/12/2026
  self.time = 0
  self.buttons = { widgets.button({ label = "Continuer", on_press = function() on_continue() end }) }
  -- titre illustré « Évasion réussie » (20/12/2026, image du développeur, _sources/ui/make_result_title.py)
  local banner = "assets/gfx/result_title.png"
  if not data.bonus and love.filesystem.getInfo(banner, "file") then
    self.banner = love.graphics.newImage(banner)
    self.banner:setFilter("linear", "linear")
  end
  -- titre illustré « Mes trésors » au-dessus de l'étagère (20/12/2026, image du développeur)
  if love.filesystem.getInfo("assets/gfx/shelf_title.png", "file") then
    self.shelf_title = love.graphics.newImage("assets/gfx/shelf_title.png")
    self.shelf_title:setFilter("linear", "linear")
  end
  if love.filesystem.getInfo(PANEL_IMAGE, "file") then
    self.panel = love.graphics.newImage(PANEL_IMAGE)
    self.panel:setFilter("nearest", "nearest")
  end
  self.beaten = {}
  for _, b in ipairs(data.beaten or {}) do self.beaten[b] = true end
  -- Étagère : un étage par monde commencé, images des artefacts rapportés
  self.floors = {}
  if data.shelf and #data.shelf > 0 and love.filesystem.getInfo(SHELF.image, "file") then
    self.shelf = love.graphics.newImage(SHELF.image)
    self.shelf:setFilter("nearest", "nearest")
    local cache = {}
    for fi, fl in ipairs(data.shelf) do
      local floor = { name = fl.world and fl.world.name or "", items = {} }
      for i, it in ipairs(fl.items or {}) do
        local img = it.def and it.def.image
        if img and not cache[img] and love.filesystem.getInfo(img, "file") then
          cache[img] = love.graphics.newImage(img)
          cache[img]:setFilter("nearest", "nearest")
        end
        floor.items[i] = img and cache[img] or false
      end
      self.floors[fi] = floor
    end
  end
  -- ordre d'apparition : étage par étage, de gauche à droite ; le nouvel artefact tombe en dernier
  self.appear = {}
  local n, new = 0, data.shelf_new
  for fi, fl in ipairs(self.floors) do
    self.appear[fi] = {}
    for i in ipairs(fl.items) do
      if not (new and new[1] == fi and new[2] == i) then
        self.appear[fi][i] = APPEAR_START + n * APPEAR_STEP
        n = n + 1
      end
    end
  end
  self.drop_delay = APPEAR_START + n * APPEAR_STEP + 0.3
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
function Result:update(dt)
  local before = self.time
  self.time = self.time + dt
  local land = self.drop_delay + DROP_TIME
  if self.data.shelf_new and before < land and self.time >= land then
    sfx.play("shelf_drop") -- l'artefact se pose sur l'étagère (« ding » scintillant, 23/12/2026 ; avant : la pièce)
  end
end

-- Étagère des artefacts rapportés (à gauche du tableau, 20/12/2026) : un étage par monde (jungle en
-- haut, puis Souterrain…), le nom du monde sur chaque planche ; tous les artefacts de tous les
-- labyrinthes, qui apparaissent un par un, puis le dernier rapporté tombe sur la sienne.
-- L'échelle est la plus grande qui tient dans la colonne (cx, largeur max_w, de top à bottom).
function Result:draw_shelf(cx, top, bottom, max_w)
  if not self.shelf or #self.floors == 0 then return end
  local lg = love.graphics
  local mm = display.mm
  local title_font = bd_font(math.max(14, math.floor(mm(6))))
  local small = bd_font(math.max(12, math.floor(mm(4.2)))) -- noms des mondes, même police que les titres
  local sw, sh = self.shelf:getDimensions()
  local tallest = 1
  for _, fl in ipairs(self.floors) do
    for _, im in ipairs(fl.items) do if im then tallest = math.max(tallest, im:getHeight()) end end
  end
  local label_h = small:getHeight()
  -- titre : l'emblème « Mes trésors », posé à cheval sur le haut de l'encadré (moitié dehors), ou texte
  local emb = self.shelf_title
  local function emb_h(k) return emb and math.min(sw * k * 0.85, max_w * 0.9) * emb:getHeight() / emb:getWidth() or 0 end
  local function title_h_for(k) return emb and emb_h(k) * 0.5 + mm(1) or title_font:getHeight() + mm(2) end
  local function floor_h(k) return (tallest + sh) * k + label_h + mm(1) end
  local k = 0.5
  for _, kk in ipairs({ 4, 3.5, 3, 2.5, 2, 1.5, 1.25, 1, 0.75, 0.5 }) do
    local avail = bottom - top - title_h_for(kk) - emb_h(kk) * 0.5 - mm(6)
    if sw * kk + mm(6) <= max_w and floor_h(kk) * #self.floors <= avail then k = kk break end
  end
  local title_h = title_h_for(k)
  local over = emb_h(k) * 0.5 -- partie de l'emblème au-dessus de l'encadré
  local fh = floor_h(k)
  local box_h = title_h + fh * #self.floors + mm(4)
  local x = math.floor(cx - sw * k / 2)
  local y0 = math.floor(top + over + (bottom - top - over - box_h) / 2) -- centrée verticalement
  -- cartouche sombre translucide, bordure dorée comme les cases du cadre des scores
  lg.setColor(0.10, 0.06, 0.03, 0.62)
  lg.rectangle("fill", x - mm(3), y0, sw * k + mm(6), box_h, mm(2), mm(2))
  lg.setColor(0.95, 0.70, 0.30, 0.55)
  lg.setLineWidth(math.max(1, mm(0.4)))
  lg.rectangle("line", x - mm(3), y0, sw * k + mm(6), box_h, mm(2), mm(2))
  if emb then -- emblème qui flotte très légèrement, en décalé du titre « Évasion réussie »
    local ew = math.min(sw * k * 0.85, max_w * 0.9)
    local s = ew / emb:getWidth()
    local eh = emb:getHeight() * s
    local bob = math.sin(self.time * 1.7 + 1.9) * eh * 0.03
    lg.setColor(1, 1, 1, 1)
    lg.draw(emb, cx, y0 + bob, math.sin(self.time * 1.1 + 2.4) * 0.01, s, s, emb:getWidth() / 2, emb:getHeight() / 2)
  else
    lg.setFont(title_font)
    lg.setColor(0, 0, 0, 0.6)
    lg.printf("Mes trésors", x + 1, y0 + mm(1.5) + 1, sw * k, "center")
    lg.setColor(1, 0.85, 0.45, 1)
    lg.printf("Mes trésors", x, y0 + mm(1.5), sw * k, "center")
  end
  local new = self.data.shelf_new
  for fi, fl in ipairs(self.floors) do
    local y = math.floor(y0 + mm(2) + title_h + fi * fh - sh * k)  -- haut de la planche
    lg.setFont(small) -- nom du monde, au-dessus de la planche, à gauche
    local ly = math.floor(y - tallest * k - label_h - mm(0.5))
    lg.setColor(0, 0, 0, 0.7)
    lg.print(fl.name, x + 1, ly + 1)
    lg.setColor(1, 0.80, 0.35, 1)
    lg.print(fl.name, x, ly)
    lg.setColor(0, 0, 0, 0.35) -- ombre portée sous la planche
    lg.rectangle("fill", x + 2 * k, y + 2 * k, sw * k, (sh - 2) * k)
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.shelf, x, y, 0, k, k)
    local n = #fl.items
    local slots = math.max(SHELF.slots, n)
    local slot_w = (sw - 2 * SHELF.margin) / slots
    local base = y + SHELF.top_y * k + 2 * k -- les artefacts posent leur base sur le dessus de la planche
    for i = 1, n do
      local im = fl.items[i]
      if im then
        local iw, ih = im:getDimensions()
        local ix = x + (SHELF.margin + (i - 0.5) * slot_w) * k - iw * k / 2
        local iy = base - ih * k
        local alpha, scale = 1, 1
        if new and new[1] == fi and new[2] == i then
          local t = (self.time - self.drop_delay) / DROP_TIME
          if t < 0 then
            alpha = 0
          elseif t < 1 then
            iy = iy - (1 - t * t) * (base - display.safe.y) -- chute (accélère)
          else
            local b = self.time - self.drop_delay - DROP_TIME -- petit rebond puis reflet doré
            if b < 0.25 then iy = iy - math.floor(math.sin(b / 0.25 * math.pi) * 4 * k) end
            local glow = math.max(0, 1 - b / 1.2)
            if glow > 0 then
              lg.setColor(1, 0.85, 0.4, 0.45 * glow)
              lg.ellipse("fill", ix + iw * k / 2, base - ih * k / 2, iw * k * (0.7 + 0.5 * (1 - glow)), ih * k * 0.7)
            end
          end
        else -- apparition : grandit depuis sa base, avec un léger dépassement
          local t = (self.time - (self.appear[fi][i] or 0)) / APPEAR_TIME
          if t <= 0 then
            alpha = 0
          elseif t < 1 then
            alpha = t
            scale = t < 0.7 and (t / 0.7) * 1.15 or 1.15 - 0.15 * (t - 0.7) / 0.3
          end
        end
        if alpha > 0 then
          local kk = k * scale
          lg.setColor(1, 1, 1, alpha)
          lg.draw(im, math.floor(ix + iw * k / 2 - iw * kk / 2), math.floor(iy + ih * k - ih * kk), 0, kk, kk)
        end
      end
    end
  end
  lg.setColor(1, 1, 1, 1)
end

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
  -- petit écran (téléphone, 20/12/2026) : titre et « Par la sortie » plus petits, le tableau prend la place
  local compact = display.ui_scale() < 1
  local small = bd_font(math.max(12, math.floor(mm(4.5) * (compact and 0.5 or 1)))) -- « Par la sortie … »
  -- Fond (16/12/2026) : ruines au coucher du soleil (illustration du développeur), couvre l'écran,
  -- légèrement assombri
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
    lg.setColor(0, 0, 0, 0.25)
    lg.rectangle("fill", 0, 0, sw, sh)
  end

  -- Titre : illustration « Évasion réussie » qui flotte très légèrement (20/12/2026) ; texte pour le
  -- labyrinthe bonus (« Trésor récupéré ! ») ou sans l'image
  local ty = safe.y + mm(2)
  local head_h
  if self.banner then
    local iw, ih = self.banner:getDimensions()
    local bh = math.min(safe.h * (compact and 0.16 or 0.2), safe.w * 0.42 * ih / iw)
    local s = bh / ih
    local bob = math.sin(self.time * 1.7) * bh * 0.025      -- montée et descente douces
    local tilt = math.sin(self.time * 1.1 + 0.6) * 0.008     -- à peine penché
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.banner, safe.x + safe.w / 2, ty + bh / 2 + bob, tilt, s, s, iw / 2, ih / 2)
    head_h = bh
  else
    lg.setFont(title)
    lg.setColor(0, 0, 0, 0.75)
    local heading = d.bonus and "Trésor récupéré !" or "Évasion réussie !"
    lg.printf(heading, safe.x + mm(0.6), ty + mm(0.6), safe.w, "center")
    lg.setColor(1, 0.85, 0.45, 1)
    lg.printf(heading, safe.x, ty, safe.w, "center")
    head_h = title:getHeight()
  end
  local sub_y = ty + head_h -- ligne « Par la sortie … » sous le titre
  local top = sub_y + small:getHeight() + mm(1)

  -- Tableau des scores au centre, dans le cadre du menu pause (20/12/2026) : une ligne par case,
  -- le score sur la dernière
  local p = d.points or {}
  local rows = {
    { "Temps", fmt_time(d.escape_time) .. " / " .. fmt_time(d.countdown), p.time, self.beaten.time },
    { d.bonus and "Pièces" or "Or", string.format("%d / %d", d.gold[1], d.gold[2]), p.gold },
    { "Secrets", string.format("%d / %d", d.secrets[1], d.secrets[2]), p.secrets },
    { "Reliques", string.format("%d / %d", d.relics[1], d.relics[2]), p.relics },
    { "Cœurs", string.format("%d / %d", d.hearts[1], d.hearts[2]), p.health },
  }
  if d.bonus then table.remove(rows, 4); table.remove(rows, 3) end -- labyrinthe bonus : ni secret ni relique
  local exit_in_table = #rows < #SLOTS - 1
  if exit_in_table then rows[#rows + 1] = { "Sortie", d.exit_label or "?" } end
  -- case encore libre (labyrinthe bonus) : un intitulé centré plutôt qu'une case vide
  if d.bonus and #rows < #SLOTS - 1 then rows[#rows + 1] = { "Labyrinthe bonus", "", center = true } end
  local px, py, pw, ph, k = safe.x + safe.w / 2, top, 0, 0, 1
  local panel_right = px
  if self.panel then
    local iw, ih = self.panel:getDimensions()
    local avail_h = safe.y + safe.h - top - mm(2)
    -- échelle entière ou demi-entière si elle tient ; sinon (téléphone : ~390 unités de haut) la plus
    -- grande qui tient, pour que le tableau reste lisible (20/12/2026 : il tombait à ×0,5)
    k = math.min(avail_h / ih, safe.w * 0.42 / iw)
    for _, kk in ipairs({ 3, 2.5, 2, 1.5, 1 }) do
      if ih * kk <= avail_h and iw * kk <= safe.w * 0.42 then k = kk break end
    end
    pw, ph = iw * k, ih * k
    px = math.floor(safe.x + (safe.w - pw) / 2)
    py = math.floor(top + (avail_h - ph) / 2)
    panel_right = px + pw
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.panel, px, py, 0, k, k)
    -- police : la plus grande qui fait tenir chaque ligne dans sa case. Marges proportionnelles à la
    -- case (20/12/2026 : en mm, elles prenaient presque toute la case sur un téléphone)
    local size = math.floor(SLOTS[1].h * k * (compact and 0.82 or 0.72))
    local pad = math.max(2, SLOTS[1].h * k * 0.3)
    local f
    while true do
      f = bd_font(size)
      local fits = true
      for _, r in ipairs(rows) do
        local need = r.center and f:getWidth(r[1]) + 2 * pad
          or f:getWidth(r[1]) + f:getWidth(r[2]) + f:getWidth("+000") + 4 * pad
        if need > SLOTS[1].w * k then fits = false break end
      end
      if fits or size <= 10 then break end
      size = size - 1
    end
    local function engraved(str, x, y, w, align, color)
      lg.setColor(1, 0.92, 0.7, 0.6) -- léger reflet clair sous le texte, gravé dans la pierre
      lg.printf(str, math.floor(x), math.floor(y) + math.max(1, math.floor(k)), math.floor(w), align)
      lg.setColor(color[1], color[2], color[3], 1)
      lg.printf(str, math.floor(x), math.floor(y), math.floor(w), align)
    end
    local brown, red = { 0.28, 0.13, 0.04 }, { 0.55, 0.12, 0.02 }
    local record_font = bd_font(math.max(12, math.floor(size * 0.95)))
    local function record(y, h) -- « Record ! » à droite du cadre, en face de la case
      lg.setFont(record_font)
      local rx, ry = panel_right + mm(2), math.floor(y + (h - record_font:getHeight()) / 2)
      lg.setColor(0, 0, 0, 0.7)
      lg.print("Nouveau record !", rx + 2, ry + 2)
      lg.setColor(0.55, 1, 0.45, 1)
      lg.print("Nouveau record !", rx, ry)
    end
    for i, r in ipairs(rows) do
      local sl = SLOTS[i]
      local bx, by, bw, bh = px + sl.x * k, py + sl.y * k, sl.w * k, sl.h * k
      local yy = by + (bh - f:getHeight()) / 2 + k * 0.5
      lg.setFont(f)
      local pts_w = f:getWidth("+000")
      if r.center then
        engraved(r[1], bx, yy, bw, "center", brown)
      else
        engraved(r[1], bx + pad, yy, bw, "left", brown)
        engraved(r[2], bx, yy, bw - pad * 2 - (r[3] and pts_w or 0), "right", brown)
      end
      if r[3] then engraved("+" .. r[3], bx, yy, bw - pad, "right", red) end
      if r[4] then record(by, bh) end
    end
    -- score : dernière case
    local sl = SLOTS[#SLOTS]
    local bx, by, bw, bh = px + sl.x * k, py + sl.y * k, sl.w * k, sl.h * k
    local sf = bd_font(math.floor(bh * 0.86))
    lg.setFont(sf)
    engraved(string.format("Score : %d", d.score), bx, by + (bh - sf:getHeight()) / 2 + k * 0.5, bw, "center", red)
    if self.beaten.score then record(by, bh) end
  else -- sans l'image du cadre : simple liste
    lg.setFont(font)
    local y = top + mm(4)
    for _, r in ipairs(rows) do
      lg.setColor(1, 0.95, 0.85, 1)
      lg.printf(r[1] .. " : " .. r[2] .. (r[3] and ("   +" .. r[3]) or ""), safe.x, y, safe.w, "center")
      y = y + font:getHeight() + mm(2)
    end
    lg.setColor(1, 0.85, 0.45, 1)
    lg.printf(string.format("Score : %d", d.score), safe.x, y, safe.w, "center")
  end
  if not exit_in_table then -- sortie empruntée : sous le titre
    lg.setFont(small)
    lg.setColor(0, 0, 0, 0.7)
    lg.printf("Par la " .. (d.exit_label or "sortie"), safe.x + 1, sub_y + 1, safe.w, "center")
    lg.setColor(1, 0.85, 0.45, 1)
    lg.printf("Par la " .. (d.exit_label or "sortie"), safe.x, sub_y, safe.w, "center")
  end

  -- Étagère (à gauche du cadre) : tous les artefacts de tous les labyrinthes
  local col_w = (self.panel and px or safe.x + safe.w / 3) - safe.x - mm(4)
  self:draw_shelf(safe.x + mm(2) + col_w / 2, top, safe.y + safe.h - mm(2), col_w)

  for _, b in ipairs(self.buttons) do
    if not (self.button_k and StoneButton.draw(b, self.button_k)) then b:draw(font) end
  end
  lg.pop()
end

return Result

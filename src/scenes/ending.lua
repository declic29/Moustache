-- src/scenes/ending.lua — Fin du jeu (23/12/2026), après la grande porte du Cœur de la Pyramide.
-- Trois temps, sur la musique de l'écran titre :
--   1. tableau des scores de l'Égypte (record et médaille de chaque temple) ;
--   2. tableau des scores de tout le jeu (temples réussis, points, médailles d'or par monde, or ramassé) ;
--   3. image de fin (Moustache au coin du feu) : « Bravo vous avez gagné » arrive en rebondissant,
--      puis s'efface en fondu pendant que le logo « Moustache et la Patte du Destin » apparaît.
-- Toucher l'écran / Action : étape suivante (pendant l'animation : passe directement au logo) ;
-- sur le logo : retour à l'écran titre (24/12/2026).
local scenes = require("src.core.scene_manager")
local display = require("src.platform.display")
local text = require("src.ui.text")
local session = require("src.progression.session")
local world_map = require("src.world.world_map")
local actions = require("src.input.actions")
local music = require("src.audio.music")
local sfx = require("src.audio.sfx")
local Hud = require("src.ui.hud")
local world_data = require("data.world")

local Ending = {}
Ending.__index = Ending

local FONT_PATH = "assets/fonts/Bangers-Regular.ttf"
local MEDALS = { bronze = "Bronze", silver = "Argent", gold = "Or" }
local MEDAL_COLORS = { bronze = { 0.85, 0.55, 0.3 }, silver = { 0.85, 0.88, 0.95 }, gold = { 1, 0.82, 0.25 } }
local MEDAL_RANK = { bronze = 1, silver = 2, gold = 3 }
local TABLE_FADE = 0.5
-- image de fin (s depuis son début)
local IMG_FADE = 1.0      -- l'image apparaît
local BRAVO_AT = 0.9      -- « Bravo » arrive
local BRAVO_POP = 0.9     -- durée du rebond
local LOGO_AT = 5.0       -- fondu Bravo → logo
local LOGO_FADE = 1.6

local fonts = {}
local function bd_font(size)
  size = math.max(8, math.floor(size))
  if fonts[size] == nil then
    fonts[size] = love.filesystem.getInfo(FONT_PATH, "file") and love.graphics.newFont(FONT_PATH, size) or false
  end
  return fonts[size] or text.get("normal")
end

local function image(path, filter)
  if not love.filesystem.getInfo(path, "file") then return nil end
  local img = love.graphics.newImage(path)
  img:setFilter(filter or "linear", filter or "linear")
  return img
end

-- Lignes des tableaux, calculées depuis la sauvegarde (fonction pure, testée)
-- Retourne egypt = { rows = { { name, score, medal } }, total }, game = { rows = { { name, done, count,
-- score, golds } }, total_score, gold, stats }
function Ending.tables(profile)
  local data = profile.data
  local function results(id)
    local node = world_map.find_node(data.world, id)
    local entry = node and profile:find_temple_entry(node.temple_key or id)
    return node, entry and entry.results
  end
  local out = { egypt = { rows = {}, total = 0 }, game = { rows = {}, total_score = 0 } }
  for _, w in ipairs(world_data.worlds) do
    if not w.locked and w.nodes then
      local row = { name = w.name, done = 0, count = 0, score = 0, golds = 0 }
      local list = {}
      for _, d in ipairs(w.nodes) do list[#list + 1] = d end
      if w.hidden then list[#list + 1] = w.hidden end
      for _, d in ipairs(list) do
        local node, res = results(d.id)
        row.count = row.count + 1
        local done = node and (node.state == "done" or (node.state == "closed" and node.won))
        if done then row.done = row.done + 1 end
        local score = res and res.best_score or 0
        row.score = row.score + math.max(0, score)
        if res and res.best_medal == "gold" then row.golds = row.golds + 1 end
        if w.id == "egypte" and not d.bonus then
          out.egypt.rows[#out.egypt.rows + 1] = { name = d.name, score = res and res.best_score, medal = res and res.best_medal }
          out.egypt.total = out.egypt.total + math.max(0, score)
        end
      end
      out.game.rows[#out.game.rows + 1] = row
      out.game.total_score = out.game.total_score + row.score
    end
  end
  local best
  for _, r in ipairs(out.egypt.rows) do
    if r.medal and (not best or MEDAL_RANK[r.medal] < MEDAL_RANK[best]) then best = r.medal end
  end
  out.egypt.worst_medal = best
  out.game.gold = data.progression.gold_total or 0
  out.game.stats = data.progression.stats or {}
  return out
end

function Ending.new()
  local self = setmetatable({}, Ending)
  self.pausable = false
  self.t = 0
  self.phase = 1 -- 1 Égypte, 2 tout le jeu, 3 image de fin
  self.hud = Hud.new()
  self.tables = session.profile and Ending.tables(session.profile)
    or { egypt = { rows = {}, total = 0 }, game = { rows = {}, total_score = 0, gold = 0, stats = {} } }
  local eg = world_map.world_def("egypte")
  self.backdrop = eg and eg.image and image(eg.image)
  self.ending = image("assets/gfx/ending.jpg")
  self.bravo = image("assets/gfx/ending_bravo.png")
  self.logo = image("assets/gfx/ending_logo.png")
  return self
end

function Ending:advance()
  if self.phase < 3 then
    self.phase, self.t = self.phase + 1, 0
    sfx.play("menu_select")
  elseif self.t < LOGO_AT + LOGO_FADE then
    self.t = LOGO_AT + LOGO_FADE -- passe l'animation : le logo tout de suite
  else
    scenes.switch(require("src.scenes.title").new()) -- retour à l'écran titre (24/12/2026 ; avant : la carte)
  end
end

function Ending:update(dt)
  music.want("title")
  self.t = self.t + dt
  if actions.consume("interact") or actions.consume("pause") then self:advance() end
end

function Ending:pointer_pressed() self:advance() end
function Ending:keypressed(key)
  if key == "return" or key == "space" or key == "escape" then self:advance() end
end

-- texte en lettrage BD avec contour sombre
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

-- fond (carte d'Égypte assombrie) et cadre doré du tableau ; retourne la zone intérieure
function Ending:draw_board(alpha)
  local lg = love.graphics
  local W, H = lg.getDimensions()
  lg.clear(0.05, 0.03, 0.02)
  if self.backdrop then
    local s = math.max(W / self.backdrop:getWidth(), H / self.backdrop:getHeight())
    lg.setColor(0.42, 0.36, 0.30, 1)
    lg.draw(self.backdrop, (W - self.backdrop:getWidth() * s) / 2, (H - self.backdrop:getHeight() * s) / 2, 0, s, s)
  end
  local safe = display.safe
  local bw = math.min(safe.w * 0.86, H * 1.6)
  local bh = safe.h * 0.86
  local bx, by = math.floor(safe.x + (safe.w - bw) / 2), math.floor(safe.y + (safe.h - bh) / 2)
  local k = math.max(2, math.floor(display.mm(1.2)))
  if self.hud.gold_frame then
    lg.setColor(1, 1, 1, alpha)
    self.hud:draw_frame(bx, by, bw, bh, k)
  end
  lg.setColor(0.10, 0.06, 0.03, 0.55 * alpha)
  lg.rectangle("fill", bx + 6 * k, by + 6 * k, bw - 12 * k, bh - 12 * k)
  return bx + 10 * k, by + 8 * k, bw - 20 * k, bh - 16 * k
end

local function columns(x, w, spec)
  local out, cx = {}, x
  for i, f in ipairs(spec) do out[i] = { x = cx, w = w * f }; cx = cx + w * f end
  return out
end

function Ending:draw_rows(x, y, w, h, title, head, rows, foot, alpha)
  local lg = love.graphics
  local n = #rows + 2 + (foot and 1 or 0)
  local line = math.min(h / (n + 2.4), display.mm(13))
  local tfont, hfont, font = bd_font(line * 1.35), bd_font(line * 0.62), bd_font(line * 0.72)
  -- bloc centré verticalement dans le cadre
  local block = tfont:getHeight() + line * 1.05 + #rows * line + (foot and line * 1.25 or 0)
  local y0 = y + math.max(0, (h - hfont:getHeight() - block) / 2)
  outlined(title, x, y0, tfont, { 1, 0.82, 0.3, alpha }, "center", w)
  local ty = y0 + tfont:getHeight() + line * 0.2
  local cols = columns(x, w, head.widths)
  for i, label in ipairs(head) do
    outlined(label, cols[i].x, ty, hfont, { 0.95, 0.75, 0.5, alpha }, i == 1 and "left" or "center", cols[i].w)
  end
  ty = ty + line * 0.85
  for r, row in ipairs(rows) do
    local appear = math.max(0, math.min(1, (self.t - 0.25 - r * 0.12) / 0.3)) * alpha
    if r % 2 == 1 then
      lg.setColor(1, 0.85, 0.5, 0.07 * appear)
      lg.rectangle("fill", x, ty - line * 0.08, w, line)
    end
    for i, cell in ipairs(row) do
      local c = row.colors and row.colors[i] or { 1, 0.95, 0.82 }
      outlined(cell, cols[i].x, ty + (line - font:getHeight()) / 2, font, { c[1], c[2], c[3], appear },
        i == 1 and "left" or "center", cols[i].w)
    end
    ty = ty + line
  end
  if foot then
    ty = ty + line * 0.25
    lg.setColor(1, 0.82, 0.3, 0.6 * alpha)
    lg.rectangle("fill", x, ty - line * 0.15, w, math.max(2, line * 0.05))
    local appear = math.max(0, math.min(1, (self.t - 0.4 - #rows * 0.12) / 0.4)) * alpha
    for i, cell in ipairs(foot) do
      outlined(cell, cols[i].x, ty, font, { 1, 0.85, 0.35, appear }, i == 1 and "left" or "center", cols[i].w)
    end
  end
  local blink = 0.55 + 0.45 * math.sin(self.t * 4)
  outlined("Touche l'écran pour continuer", x, y + h - hfont:getHeight(), hfont, { 1, 1, 1, blink * alpha }, "right", w)
end

function Ending:draw_egypt(alpha)
  local x, y, w, h = self:draw_board(alpha)
  local eg = self.tables.egypt
  local rows = {}
  for _, r in ipairs(eg.rows) do
    rows[#rows + 1] = {
      r.name, r.score and (r.score .. " pts") or "—", r.medal and MEDALS[r.medal] or "—",
      colors = { nil, nil, r.medal and MEDAL_COLORS[r.medal] or { 0.7, 0.65, 0.6 } },
    }
  end
  self:draw_rows(x, y, w, h, "Scores de l'Égypte", { "Temple", "Record", "Médaille", widths = { 0.56, 0.22, 0.22 } },
    rows, { "Total", eg.total .. " pts", "" }, alpha)
end

function Ending:draw_game(alpha)
  local x, y, w, h = self:draw_board(alpha)
  local g = self.tables.game
  local rows, done, count, golds = {}, 0, 0, 0
  for _, r in ipairs(g.rows) do
    rows[#rows + 1] = { r.name, r.done .. " / " .. r.count, r.score .. " pts", tostring(r.golds),
      colors = { nil, nil, nil, MEDAL_COLORS.gold } }
    done, count, golds = done + r.done, count + r.count, golds + r.golds
  end
  rows[#rows + 1] = { "Or ramassé", "", tostring(g.gold), "", colors = { nil, nil, MEDAL_COLORS.gold } }
  local st = g.stats or {}
  rows[#rows + 1] = { "Évasions / chutes", "", (st.escapes or 0) .. " / " .. (st.deaths or 0), "" }
  self:draw_rows(x, y, w, h, "Scores de l'aventure",
    { "Monde", "Temples", "Points", "Méd. d'or", widths = { 0.40, 0.18, 0.24, 0.18 } },
    rows, { "Total", done .. " / " .. count, g.total_score .. " pts", tostring(golds) }, alpha)
end

-- rebond « pop » : grossit au-delà de 1 puis se pose
local function pop(u)
  if u <= 0 then return 0 end
  if u >= 1 then return 1 end
  local c = 1.70158 * 1.4
  local v = u - 1
  return 1 + (c + 1) * v * v * v + c * v * v
end

function Ending:draw_final()
  local lg = love.graphics
  local W, H = lg.getDimensions()
  lg.clear(0, 0, 0)
  local t = self.t
  if self.ending then
    local iw, ih = self.ending:getDimensions()
    local s = math.max(W / iw, H / ih)
    local a = math.min(1, t / IMG_FADE)
    lg.setColor(a, a, a, 1)
    lg.draw(self.ending, (W - iw * s) / 2, (H - ih * s) / 2, 0, s, s)
  end
  local safe = display.safe
  local cx, cy = safe.x + safe.w / 2, safe.y + safe.h * 0.24
  local fade = math.max(0, math.min(1, (t - LOGO_AT) / LOGO_FADE))
  if self.bravo and fade < 1 then
    local u = (t - BRAVO_AT) / BRAVO_POP
    local sc = pop(u)
    if sc > 0 then
      local iw, ih = self.bravo:getDimensions()
      local base = math.min(safe.w * 0.7 / iw, safe.h * 0.36 / ih)
      local wob = u > 1 and math.sin((t - BRAVO_AT - BRAVO_POP) * 2.4) * 0.025 or 0 -- léger balancement
      local bob = u > 1 and math.sin((t - BRAVO_AT) * 3) * display.mm(0.8) or 0
      lg.setColor(1, 1, 1, (1 - fade) * math.min(1, u * 3))
      lg.draw(self.bravo, cx, cy + bob, wob, base * sc * (1 + 0.04 * (1 - fade)), base * sc, iw / 2, ih / 2)
      if u > 0.6 and u < 3 then -- étincelles dorées autour à l'arrivée
        for i = 1, 10 do
          local a = i * math.pi / 5 + t
          local r = (0.5 + (u - 0.6) * 0.6) * iw * base * 0.55
          local tw = math.max(0, math.sin(t * 7 + i * 1.9)) * (1 - fade) * math.max(0, 1 - (u - 0.6) / 2.4)
          local px, py = cx + math.cos(a) * r, cy + math.sin(a) * r * 0.45
          local q = display.mm(1)
          lg.setColor(1, 0.9, 0.5, tw)
          lg.rectangle("fill", px - q / 2, py - q * 1.5, q, q * 3)
          lg.rectangle("fill", px - q * 1.5, py - q / 2, q * 3, q)
        end
      end
    end
  end
  if self.logo and fade > 0 then
    local iw, ih = self.logo:getDimensions()
    local base = math.min(safe.w * 0.7 / iw, safe.h * 0.36 / ih)
    lg.setColor(1, 1, 1, fade)
    lg.draw(self.logo, cx, cy, 0, base * (0.94 + 0.06 * fade), base * (0.94 + 0.06 * fade), iw / 2, ih / 2)
    if fade >= 1 then
      local f = bd_font(display.mm(4))
      local blink = 0.5 + 0.5 * math.sin(t * 3)
      outlined("Merci d'avoir joué !", safe.x, safe.y + safe.h - f:getHeight() - display.mm(3), f,
        { 1, 0.92, 0.7, blink }, "center", safe.w)
    end
  end
end

function Ending:draw()
  local alpha = math.min(1, self.t / TABLE_FADE)
  if self.phase == 1 then self:draw_egypt(alpha)
  elseif self.phase == 2 then self:draw_game(alpha)
  else self:draw_final() end
  love.graphics.setColor(1, 1, 1, 1)
end

return Ending

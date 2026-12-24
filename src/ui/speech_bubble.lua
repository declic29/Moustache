-- src/ui/speech_bubble.lua — Bulles de BD animées : le héros « parle » (07/12/2026).
-- Planche du développeur (_sources/ui/make_bubbles.py → assets/gfx/speech_bubbles.png) :
--   bulles 1-3 : apparition (la bulle grossit depuis la tête du chat) ;
--   bulles 5-6 : bulle calme, 7-8 : avec des « ! » (textes qui finissent par « ! ») ;
--   bulles 10-12 : disparition.
-- La bulle pleine est étirée autour du texte : seules une colonne et une rangée au milieu du corps
-- sont allongées, le contour, la queue et les « ! » gardent leurs pixels.
-- Texte en police de lettrage BD (Bangers, licence OFL : assets/fonts/Bangers-OFL.txt).
-- Une bulle à la fois ; les suivantes attendent (au plus 5), la bulle en cours est alors écourtée.
local display = require("src.platform.display")
local cfg = require("data.interactions")

local SpeechBubble = {}
SpeechBubble.__index = SpeechBubble

local LAYOUT = require("data.speech_bubbles_layout")
local IN_FRAMES, OUT_FRAMES = { 1, 2, 3 }, { 10, 11, 12 }
local STEP = 0.07                 -- s par image d'apparition / de disparition
local FONT_PATH = "assets/fonts/Bangers-Regular.ttf"
local INK = { 0.12, 0.08, 0.06 }

function SpeechBubble.new()
  local self = setmetatable({ queue = {}, current = nil, fonts = {} }, SpeechBubble)
  if love.filesystem.getInfo("assets/gfx/speech_bubbles.png", "file") then
    self.image = love.graphics.newImage("assets/gfx/speech_bubbles.png")
    self.image:setFilter("nearest", "nearest")
    local iw, ih = self.image:getDimensions()
    self.quads = {}
    for i, f in ipairs(LAYOUT) do
      self.quads[i] = love.graphics.newQuad(f.x, f.y, f.w, f.h, iw, ih)
      -- découpe en 9 morceaux autour de la colonne et de la rangée du milieu du corps
      local cx, cy = f.bx + math.floor(f.bw / 2), f.by + math.floor(f.bh / 2)
      local xs = { f.x, cx, cx + 1, f.x + f.w }
      local ys = { f.y, cy, cy + 1, f.y + f.h }
      f.cut_x, f.cut_y = cx - f.x, cy - f.y
      f.pieces = {}
      for r = 1, 3 do
        for c = 1, 3 do
          local w, h = xs[c + 1] - xs[c], ys[r + 1] - ys[r]
          if w > 0 and h > 0 then
            f.pieces[#f.pieces + 1] = { c = c, r = r, w = w, h = h,
              quad = love.graphics.newQuad(xs[c], ys[r], w, h, iw, ih) }
          end
        end
      end
    end
  end
  return self
end

function SpeechBubble:font(size)
  if not self.fonts[size] then
    if love.filesystem.getInfo(FONT_PATH, "file") then
      self.fonts[size] = love.graphics.newFont(FONT_PATH, size)
    else
      self.fonts[size] = love.graphics.newFont(size)
    end
  end
  return self.fonts[size]
end

local function duration(text)
  return math.max(cfg.message_duration, 1.0 + 0.055 * #text)
end

function SpeechBubble:say(text)
  -- ponctuation française : jamais de « ! », « ? » ou « : » seul en début de ligne (espace insécable)
  text = text:gsub(" ([!?:;»])", "\194\160%1"):gsub("« ", "«\194\160")
  local c = self.current
  if c and c.text == text then c.show = math.max(c.show, c.t - #IN_FRAMES * STEP + duration(text)); return end
  for _, q in ipairs(self.queue) do if q == text then return end end
  if not c then
    self.current = { text = text, t = 0, show = duration(text) }
  else
    self.queue[#self.queue + 1] = text
    while #self.queue > 5 do table.remove(self.queue, 1) end
  end
end

function SpeechBubble:busy()
  return self.current ~= nil
end

function SpeechBubble:update(dt)
  local c = self.current
  if not c then return end
  c.t = c.t + dt
  local t_in = #IN_FRAMES * STEP
  -- d'autres bulles attendent : celle-ci reste au moins 1,2 s
  if #self.queue > 0 then c.show = math.min(c.show, math.max(1.2, c.t - t_in)) end
  if c.t >= t_in + c.show + #OUT_FRAMES * STEP then
    self.current = nil
    local nxt = table.remove(self.queue, 1)
    if nxt then self.current = { text = nxt, t = 0, show = duration(nxt) } end
  end
end

-- Taille de la police et des pixels de la bulle (texte assez grand, façon BD)
function SpeechBubble:metrics()
  local s = display.ui_scale() -- plus petite sur un téléphone (20/12/2026), et encore un peu en bas d'écran
  if self.bottom_mode then s = s * 0.78 end
  local size = math.max(s < 1 and 18 or 30, math.floor(display.mm(5.5) * s + 0.5))
  local font = self:font(size)
  local k = math.max(2, math.floor(font:getHeight() / 11 + 0.5))
  return font, k
end

-- ax, ay : pointe de la queue (au-dessus de la tête du héros), en unités d'écran.
-- bounds : zone sûre { x, y, w, h } où la bulle doit rester.
-- opts.bottom (20/12/2026, écran tactile) : bulle en bas au centre, retournée (queue vers le haut, vers
-- le héros toujours au centre de l'écran), pour laisser voir le labyrinthe autour de lui.
function SpeechBubble:draw(ax, ay, bounds, opts)
  local c = self.current
  if not c or not self.image then return end
  if opts and (opts.bottom or opts.top) then return self:draw_bottom(bounds, opts) end
  local lg = love.graphics
  local font, k = self:metrics()
  local t_in, t_out = #IN_FRAMES * STEP, #OUT_FRAMES * STEP
  ax, ay = math.floor(ax), math.floor(ay)
  lg.push("all")
  lg.setColor(1, 1, 1, 1)

  -- Près du bord droit, la bulle est retournée (queue à droite) pour que la queue reste sur le héros
  local mirror = false
  local function place(fw, tail)       -- largeur dessinée, distance de la queue au bord gauche
    local ox = ax - tail
    if ox + fw > bounds.x + bounds.w and ax - (fw - tail) >= bounds.x then
      mirror = true
      ox = ax - (fw - tail)
    end
    return math.floor(math.max(bounds.x, math.min(ox, bounds.x + bounds.w - fw)))
  end
  local function draw_piece(quad, ox, x, y, w, sx, sy)
    if mirror then lg.draw(self.image, quad, ox + (self.draw_w - x), y, 0, -sx, sy)
    else lg.draw(self.image, quad, ox + x, y, 0, sx, sy) end
  end

  -- Apparition et disparition : petites bulles à leur taille, queue sur la tête du chat
  local small
  if c.t < t_in then small = IN_FRAMES[math.floor(c.t / STEP) + 1]
  elseif c.t >= t_in + c.show then small = OUT_FRAMES[math.min(#OUT_FRAMES, math.floor((c.t - t_in - c.show) / STEP) + 1)] end
  if small then
    local f = LAYOUT[small]
    local oy = ay - (f.ty - f.y) * k
    local ox = place(f.w * k, (f.tx - f.x) * k)
    self.draw_w = f.w * k
    draw_piece(self.quads[small], ox, 0, math.max(bounds.y, oy), f.w * k, k, k)
    lg.pop()
    return
  end

  -- Bulle pleine étirée autour du texte
  local shown = c.t - t_in
  local exclaim = c.text:find("!") ~= nil
  local frame
  if exclaim then frame = (math.floor(shown / 0.22) % 2 == 0) and 8 or 7
  else frame = (math.floor(shown / 0.45) % 2 == 0) and 5 or 6 end
  local f = LAYOUT[frame]
  local max_w = math.floor(math.min(bounds.w * 0.42, font:getHeight() * 9, font:getWidth(c.text) + 1))
  local width, lines = font:getWrap(c.text, max_w)
  local tw, th = width, #lines * font:getHeight()
  local inner_w, inner_h = f.bw * 0.74, f.bh * 0.56 -- zone de texte du corps, en pixels de la planche
  local dx = math.max(0, math.ceil(tw / k - inner_w))
  local dy = math.max(0, math.ceil(th / k - inner_h))
  local W, H = (f.w + dx) * k, (f.h + dy) * k
  local oy = ay - (f.ty - f.y + dy) * k
  local want_y = oy
  oy = math.floor(math.max(bounds.y, math.min(oy, bounds.y + bounds.h - H)))
  local ox = place(W, (f.tx - f.x) * k)
  -- pas la place au-dessus du héros (haut de l'écran) : la bulle passe à côté de lui pour ne pas le cacher
  if oy > want_y + 2 * k then
    ox = mirror and (ax - W - 6 * k) or (ax + 6 * k)
    ox = math.floor(math.max(bounds.x, math.min(ox, bounds.x + bounds.w - W)))
  end
  self.draw_w = W
  -- léger rebond à l'arrivée
  local pop = shown < 0.12 and 1 or 0
  oy = oy - pop * k
  local col_x = { 0, f.cut_x, f.cut_x + 1 + dx }
  local row_y = { 0, f.cut_y, f.cut_y + 1 + dy }
  for _, p in ipairs(f.pieces) do
    local sx = (p.c == 2) and (1 + dx) or 1
    local sy = (p.r == 2) and (1 + dy) or 1
    draw_piece(p.quad, ox, col_x[p.c] * k, oy + row_y[p.r] * k, nil, sx * k, sy * k)
  end
  -- texte centré dans le corps
  local cx = ox + (f.bx - f.x + f.bw / 2 + dx / 2) * k
  if mirror then cx = ox + W - (cx - ox) end
  local cy = oy + (f.by - f.y + f.bh / 2 + dy / 2) * k
  lg.setFont(font)
  lg.setColor(INK[1], INK[2], INK[3], 1)
  lg.printf(c.text, math.floor(cx - tw / 2) - 1, math.floor(cy - th / 2), math.ceil(tw) + 2, "center")
  lg.pop()
end

-- Bulle en bas au centre, retournée verticalement (queue en haut) ; texte à l'endroit. Apparition et
-- disparition en fondu (les petites bulles de la planche partent de la tête du héros).
-- opts.top (20/12/2026) : en haut, à l'endroit (queue vers le bas), centrée sur opts.cx si donné.
function SpeechBubble:draw_bottom(bounds, opts)
  local top = opts and opts.top
  local c = self.current
  local lg = love.graphics
  self.bottom_mode = true
  local font, k = self:metrics()
  self.bottom_mode = false
  local t_in, t_out = #IN_FRAMES * STEP, #OUT_FRAMES * STEP
  local alpha = 1
  if c.t < t_in then alpha = c.t / t_in
  elseif c.t >= t_in + c.show then alpha = math.max(0, 1 - (c.t - t_in - c.show) / t_out) end
  local shown = math.max(0, c.t - t_in)
  local exclaim = c.text:find("!") ~= nil
  local frame
  if exclaim then frame = (math.floor(shown / 0.22) % 2 == 0) and 8 or 7
  else frame = (math.floor(shown / 0.45) % 2 == 0) and 5 or 6 end
  local f = LAYOUT[frame]
  local max_w = math.floor(math.min(bounds.w * 0.36, font:getHeight() * 11, font:getWidth(c.text) + 1))
  local width, lines = font:getWrap(c.text, max_w)
  local tw, th = width, #lines * font:getHeight()
  local inner_w, inner_h = f.bw * 0.74, f.bh * 0.56
  local dx = math.max(0, math.ceil(tw / k - inner_w))
  local dy = math.max(0, math.ceil(th / k - inner_h))
  local W, H = (f.w + dx) * k, (f.h + dy) * k
  -- centrée à l'écran, entre le joystick et les boutons ; la queue pointe vers le héros, au-dessus
  local ox = math.floor((top and opts.cx) and (opts.cx - W / 2) or (bounds.x + (bounds.w - W) / 2))
  ox = math.max(bounds.x, math.min(ox, bounds.x + bounds.w - W))
  local oy = math.floor(top and bounds.y or (bounds.y + bounds.h - H))
  lg.push("all")
  lg.setColor(1, 1, 1, alpha)
  local col_x = { 0, f.cut_x, f.cut_x + 1 + dx }
  local row_y = { 0, f.cut_y, f.cut_y + 1 + dy }
  for _, p in ipairs(f.pieces) do
    local sx = (p.c == 2) and (1 + dx) or 1
    local sy = (p.r == 2) and (1 + dy) or 1
    if top then
      lg.draw(self.image, p.quad, ox + col_x[p.c] * k, oy + row_y[p.r] * k, 0, sx * k, sy * k)
    else -- retournement vertical : le morceau [y, y + h] va en [H - y - h, H - y]
      lg.draw(self.image, p.quad, ox + col_x[p.c] * k, oy + H - row_y[p.r] * k, 0, sx * k, -sy * k)
    end
  end
  local cx = ox + (f.bx - f.x + f.bw / 2 + dx / 2) * k
  local by = (f.by - f.y + f.bh / 2 + dy / 2) * k
  local cy = top and (oy + by) or (oy + H - by)
  lg.setFont(font)
  lg.setColor(INK[1], INK[2], INK[3], alpha)
  lg.printf(c.text, math.floor(cx - tw / 2) - 1, math.floor(cy - th / 2), math.ceil(tw) + 2, "center")
  lg.pop()
end

return SpeechBubble

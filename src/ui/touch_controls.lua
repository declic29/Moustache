-- src/ui/touch_controls.lua — Commandes tactiles de gameplay : joystick + boutons (MOBILE_CONTROLS.md §1).
-- Crée les modèles (input/), les place selon la zone sûre et les tailles physiques, les dessine
-- (placeholders vectoriels), et relaie les pointeurs via le routeur tactile.
local cfg = require("data.input")
local display = require("src.platform.display")
local actions = require("src.input.actions")
local VirtualStick = require("src.input.virtual_stick")
local TouchButton = require("src.input.touch_button")
local TouchRouter = require("src.input.touch_router")

local TouchControls = {}
TouchControls.__index = TouchControls

local function action_button(action)
  return TouchButton.new({
    action = action,
    hit_expand = cfg.buttons.hit_expand,
    on_press = function(b) actions.press(b.action) end,
    on_release = function(b) actions.release(b.action) end,
  })
end

-- options.items = false : sans boutons d'accessoires (carte du monde)
function TouchControls.new(options)
  options = options or {}
  local self = setmetatable({}, TouchControls)
  local os_name = love.system.getOS()
  local mobile = os_name == "Android" or os_name == "iOS"
  self.visible = cfg.show_touch_controls == true or (cfg.show_touch_controls == "auto" and mobile)

  self.stick = VirtualStick.new({
    dead_zone = cfg.stick.dead_zone,
    curve = cfg.stick.curve,
    follow_beyond = cfg.stick.follow_beyond,
    axis_snap_deg = cfg.stick.axis_snap_deg,
    full_speed = cfg.stick.full_speed,
  })
  self.interact = action_button("interact")
  -- 20/12/2026 (demande du développeur) : sur l'écran tactile, seulement l'antidote en plus du bouton
  -- d'action et de la pause ; sablier et torche restent au clavier et à la manette (cfg.touch_items)
  self.items = {}
  if options.items ~= false then
    for _, action in ipairs(cfg.touch_items or { "item_3" }) do self.items[#self.items + 1] = action_button(action) end
  end
  self.pause = TouchButton.new({
    on_press = function() actions.press("pause"); actions.release("pause") end,
  })

  -- Priorité : boutons d'abord, joystick ensuite (sa zone est large)
  self.router = TouchRouter.new()
  self.router:add(self.pause)
  self.router:add(self.interact)
  for _, b in ipairs(self.items) do self.router:add(b) end
  self.router:add(self.stick)

  self.flash = {} -- retour visuel bref par bouton
  self:layout()
  return self
end

function TouchControls:layout()
  local safe = display.safe
  local mm = display.mm

  -- Joystick : zone = partie gauche-basse de la zone sûre ; repos en bas à gauche
  local s = cfg.stick
  local radius = mm(s.radius_mm)
  local zx = safe.x + mm(s.edge_margin_mm)
  local zy = safe.y + safe.h * s.zone_top
  local zw = safe.w * s.zone_width - mm(s.edge_margin_mm)
  local zh = safe.y + safe.h - zy
  local rest_x = zx + radius + mm(2)
  local rest_y = safe.y + safe.h - mm(s.bottom_margin_mm) - radius
  self.stick:set_layout(zx, zy, zw, zh, rest_x, rest_y, radius)

  -- Bouton contextuel en bas à droite, accessoires en arc autour
  local b = cfg.buttons
  local ri = mm(b.interact_mm) / 2
  local ra = mm(b.item_mm) / 2
  local ix = safe.x + safe.w - mm(b.margin_mm) - ri
  local iy = safe.y + safe.h - mm(b.margin_mm) - ri
  self.interact:set_layout(ix, iy, ri)
  local d = ri + ra + mm(b.gap_mm)
  local dirs = #self.items == 1 and { { -0.7071, -0.7071 } } -- un seul : en diagonale
    or { { -1, 0 }, { -0.7071, -0.7071 }, { 0, -1 } }           -- gauche, diagonale, haut
  for i, button in ipairs(self.items) do
    button:set_layout(ix + dirs[i][1] * d, iy + dirs[i][2] * d, ra)
  end

  -- Pause : dans le coin en haut à droite (20/12/2026 : plus d'overlay de débogage à éviter)
  local rp = mm(b.pause_mm) / 2
  -- 21/12/2026 : bouton « PAUSE » en gélule (image du développeur), aussi haut que l'ancien bouton rond
  local ph = rp
  local pw = ph * (b.pause_aspect or 2.22)
  self.pause:set_layout(safe.x + safe.w - mm(b.margin_mm) - pw, safe.y + mm(3) + ph, rp, pw, ph)
end

function TouchControls:set_visible(visible)
  if not visible then
    self:cancel_all()
  end
  self.visible = visible
end

function TouchControls:update(dt)
  if not self.visible then
    actions.set_move_source("stick", 0, 0)
    return
  end
  local x, y = self.stick:output()
  actions.set_move_source("stick", x, y)

  -- Réconciliation avec les touchers réellement présents (relâchements perdus)
  if self.router:capture_count() > 0 and love.touch then
    local active = {}
    local touches = love.touch.getTouches()
    for i = 1, #touches do active[touches[i]] = true end
    self.router:reconcile(active)
  end
end

function TouchControls:pointer_pressed(id, x, y)
  if not self.visible then return false end
  return self.router:pressed(id, x, y)
end

function TouchControls:pointer_moved(id, x, y)
  if not self.visible then return false end
  return self.router:moved(id, x, y)
end

function TouchControls:pointer_released(id, x, y)
  if not self.visible then return false end
  return self.router:released(id)
end

function TouchControls:cancel_all()
  self.router:cancel_all()
  actions.set_move_source("stick", 0, 0)
end

-- Dessin -------------------------------------------------------------------

local function draw_icon(kind, x, y, r)
  local lg = love.graphics
  if kind == "interact" then
    lg.setLineWidth(math.max(2, r * 0.12))
    lg.circle("line", x, y, r * 0.45)
    lg.circle("fill", x, y, r * 0.12)
  elseif kind == "item_1" then -- sablier
    lg.polygon("fill", x - r * 0.4, y - r * 0.5, x + r * 0.4, y - r * 0.5, x, y)
    lg.polygon("fill", x - r * 0.4, y + r * 0.5, x + r * 0.4, y + r * 0.5, x, y)
  elseif kind == "item_2" then -- torche
    lg.rectangle("fill", x - r * 0.08, y - r * 0.1, r * 0.16, r * 0.6)
    lg.circle("fill", x, y - r * 0.25, r * 0.22)
  elseif kind == "item_3" then -- antidote (fiole)
    lg.rectangle("fill", x - r * 0.12, y - r * 0.55, r * 0.24, r * 0.25)
    lg.circle("fill", x, y + r * 0.1, r * 0.35)
  elseif kind == "pause" then
    lg.rectangle("fill", x - r * 0.35, y - r * 0.4, r * 0.25, r * 0.8)
    lg.rectangle("fill", x + r * 0.1, y - r * 0.4, r * 0.25, r * 0.8)
  end
end

local function draw_button(button, kind, alpha)
  local lg = love.graphics
  local x, y, r = button.x, button.y, button.radius
  if button.down then
    lg.setColor(0.95, 0.75, 0.30, 0.9 * alpha)
  else
    lg.setColor(0.10, 0.08, 0.06, 0.55 * alpha)
  end
  lg.circle("fill", x, y, r)
  lg.setLineWidth(2)
  lg.setColor(0.95, 0.80, 0.45, alpha)
  lg.circle("line", x, y, r)
  if button.down then
    lg.setColor(0.10, 0.08, 0.05, 1)
  else
    lg.setColor(1, 1, 1, alpha)
  end
  draw_icon(kind, x, y, r)
end

-- items (facultatif) : accessoires (src/game/items.lua) pour afficher les charges sur les boutons
function TouchControls:draw(items)
  if not self.visible then return end
  local lg = love.graphics
  local alpha = cfg.buttons.opacity
  lg.push("all")
  lg.origin()

  -- Déplacement : croix directionnelle rétro en plastique fumé (20/12/2026, image du développeur),
  -- translucide pour laisser voir le labyrinthe ; plus opaque sous le doigt, légèrement enfoncée vers
  -- la direction poussée, avec un reflet sur la flèche. Repli : cercle + manette.
  local s = self.stick
  local active = s.owner ~= nil
  local ox, oy = s:output()
  -- 20/12/2026 (plus tard) : à la place de la croix, une manette « patte de chat » qui suit le pouce
  -- sur un cercle de fond translucide (assets/gfx/stick_knob.png) ; la croix reste en repli
  local function load(name)
    local path = "assets/gfx/" .. name .. ".png"
    local img = love.filesystem.getInfo(path, "file") and love.graphics.newImage(path) or false
    if img then img:setFilter("linear", "linear") end
    return img
  end
  -- 20/12/2026 (encore plus tard) : manette en chrome bleuté, seule (plus de cercle de fond) ; la patte
  -- reste en repli
  if self.knob == nil then self.knob = load("stick_chrome") or load("stick_knob") end
  if self.dpad == nil then self.dpad = load("dpad") end
  if self.knob then
    local iw = self.knob:getWidth()
    local kr = s.radius * 0.55
    local sc = kr * 2 / iw
    lg.setColor(1, 1, 1, active and 0.92 or 0.6)
    -- la patte suit le doigt (la sortie est pleine dès qu'on bouge, 20/12/2026)
    local kx, ky = s.cx + ox * s.radius, s.cy + oy * s.radius
    if active and s.fx then
      local dx, dy = s.fx - s.cx, s.fy - s.cy
      local d = math.sqrt(dx * dx + dy * dy)
      if d > s.radius then dx, dy = dx / d * s.radius, dy / d * s.radius end
      kx, ky = s.cx + dx, s.cy + dy
    end
    lg.draw(self.knob, kx, ky, 0, sc, sc, iw / 2, iw / 2)
  elseif self.dpad then
    local iw = self.dpad:getWidth()
    local sc = s.radius * 2 / iw
    local tilt = s.radius * 0.05
    lg.setColor(1, 1, 1, active and 0.72 or 0.42)
    lg.draw(self.dpad, s.cx + ox * tilt, s.cy + oy * tilt, 0, sc, sc, iw / 2, iw / 2)
    if active and (ox ~= 0 or oy ~= 0) then
      local len = math.sqrt(ox * ox + oy * oy)
      lg.setColor(1, 0.92, 0.6, 0.30 * math.min(1, len))
      lg.circle("fill", s.cx + ox / len * s.radius * 0.62, s.cy + oy / len * s.radius * 0.62, s.radius * 0.2)
    end
  else
    lg.setColor(0.10, 0.08, 0.06, (active and 0.45 or 0.25) * alpha)
    lg.circle("fill", s.cx, s.cy, s.radius)
    lg.setLineWidth(2)
    lg.setColor(0.95, 0.80, 0.45, (active and 0.9 or 0.5) * alpha)
    lg.circle("line", s.cx, s.cy, s.radius)
    lg.setColor(0.95, 0.80, 0.45, (active and 1 or 0.6) * alpha)
    lg.circle("fill", s.cx + ox * s.radius, s.cy + oy * s.radius, s.radius * 0.42)
  end

  -- Bouton d'action : bouton fumé à empreinte de chat dorée (20/12/2026, image du développeur),
  -- translucide au repos, plein et un peu enfoncé sous le doigt. Repli : bouton vectoriel.
  if self.action_image == nil then
    local path = "assets/gfx/action_button.png"
    self.action_image = love.filesystem.getInfo(path, "file") and love.graphics.newImage(path) or false
    if self.action_image then self.action_image:setFilter("linear", "linear") end
  end
  local ib = self.interact
  if self.action_image then
    local iw = self.action_image:getWidth()
    local sc = ib.radius * 2 / iw * (ib.down and 0.93 or 1)
    lg.setColor(1, 1, 1, ib.down and 0.95 or 0.6)
    lg.draw(self.action_image, ib.x, ib.y, 0, sc, sc, iw / 2, iw / 2)
    if ib.down then -- reflet doré bref
      lg.setColor(1, 0.85, 0.35, 0.25)
      lg.circle("fill", ib.x, ib.y, ib.radius * 0.9)
    end
  else
    draw_button(ib, "interact", alpha)
  end
  local names = { item_1 = "hourglass", item_2 = "torch", item_3 = "antidote" }
  for _, b in ipairs(self.items) do
    local n = items and items.charges[names[b.action]]
    -- antidote : médaillon au flacon vert (20/12/2026, image du développeur), translucide au repos, plein
    -- sous le doigt, pâle sans charge
    if b.action == "item_3" and self.antidote_image == nil then
      local path = "assets/gfx/antidote_button.png"
      self.antidote_image = love.filesystem.getInfo(path, "file") and love.graphics.newImage(path) or false
      if self.antidote_image then self.antidote_image:setFilter("linear", "linear") end
    end
    if b.action == "item_3" and self.antidote_image then
      local img = self.antidote_image
      local iw = img:getWidth()
      local sc = b.radius * 2 / iw * (b.down and 0.93 or 1)
      lg.setColor(1, 1, 1, n == 0 and 0.28 or (b.down and 0.95 or 0.6))
      lg.draw(img, b.x, b.y, 0, sc, sc, iw / 2, iw / 2)
    else
      draw_button(b, b.action, (n == 0) and alpha * 0.45 or alpha)
    end
    if n then
      -- pastille du nombre de charges, en haut à droite du bouton
      local font = require("src.ui.text").get("normal") -- lisible sur téléphone (20/12/2026)
      lg.setFont(font)
      local label = tostring(n)
      local pr = math.max(font:getHeight() * 0.55, b.radius * 0.38)
      local px, py = b.x + b.radius * 0.72, b.y - b.radius * 0.72
      lg.setColor(0.10, 0.08, 0.06, 0.85)
      lg.circle("fill", px, py, pr)
      lg.setColor(0.95, 0.80, 0.45, 1)
      lg.circle("line", px, py, pr)
      lg.setColor(1, 1, 1, 1)
      lg.print(label, math.floor(px - font:getWidth(label) / 2), math.floor(py - font:getHeight() / 2))
    end
  end
  if self.pause_image == nil then
    local path = "assets/gfx/pause_button.png"
    self.pause_image = love.filesystem.getInfo(path, "file") and love.graphics.newImage(path) or false
    if self.pause_image then self.pause_image:setFilter("linear", "linear") end
  end
  local pb = self.pause
  if self.pause_image and pb.hw then
    local iw, ih = self.pause_image:getDimensions()
    local sc = pb.hw * 2 / iw * (pb.down and 0.93 or 1)
    lg.setColor(1, 1, 1, pb.down and 0.95 or 0.7)
    lg.draw(self.pause_image, pb.x, pb.y, 0, sc, sc, iw / 2, ih / 2)
  else
    draw_button(pb, "pause", alpha * 0.8)
  end
  lg.pop()
end

return TouchControls

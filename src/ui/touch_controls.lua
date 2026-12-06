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
  })
  self.interact = action_button("interact")
  self.items = options.items == false and {}
    or { action_button("item_1"), action_button("item_2"), action_button("item_3") }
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
  local dirs = { { -1, 0 }, { -0.7071, -0.7071 }, { 0, -1 } } -- gauche, diagonale, haut
  for i, button in ipairs(self.items) do
    button:set_layout(ix + dirs[i][1] * d, iy + dirs[i][2] * d, ra)
  end

  -- Pause : en haut à droite, sous l'overlay de débogage éventuel
  local rp = mm(b.pause_mm) / 2
  self.pause:set_layout(safe.x + safe.w - mm(b.margin_mm) - rp, safe.y + mm(b.margin_mm) + rp + mm(14), rp)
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

  -- Joystick : base + manette
  local s = self.stick
  local active = s.owner ~= nil
  lg.setColor(0.10, 0.08, 0.06, (active and 0.45 or 0.25) * alpha)
  lg.circle("fill", s.cx, s.cy, s.radius)
  lg.setLineWidth(2)
  lg.setColor(0.95, 0.80, 0.45, (active and 0.9 or 0.5) * alpha)
  lg.circle("line", s.cx, s.cy, s.radius)
  local ox, oy = s:output()
  local kx = s.cx + ox * s.radius
  local ky = s.cy + oy * s.radius
  lg.setColor(0.95, 0.80, 0.45, (active and 1 or 0.6) * alpha)
  lg.circle("fill", kx, ky, s.radius * 0.42)

  draw_button(self.interact, "interact", alpha)
  local names = { "hourglass", "torch", "antidote" }
  for i, b in ipairs(self.items) do
    local n = items and items.charges[names[i]]
    draw_button(b, "item_" .. i, (n == 0) and alpha * 0.45 or alpha)
    if n then
      -- pastille du nombre de charges, en haut à droite du bouton
      local font = lg.getFont()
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
  draw_button(self.pause, "pause", alpha * 0.8)
  lg.pop()
end

return TouchControls

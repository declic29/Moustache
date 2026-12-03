-- src/scenes/movement_test.lua — Terrain de test du déplacement (Mission 02).
-- Personnage placeholder, carte faite à la main, commandes tactiles et clavier, panneau de mesures.
local display = require("src.platform.display")
local clock = require("src.core.clock")
local scenes = require("src.core.scene_manager")
local log = require("src.core.log")
local actions = require("src.input.actions")
local keyboard = require("src.input.keyboard")
local GridMap = require("src.game.grid_map")
local Player = require("src.game.player")
local Camera = require("src.render.camera")
local TouchControls = require("src.ui.touch_controls")
local text = require("src.ui.text")

local MovementTest = {}
MovementTest.__index = MovementTest

local ACTION_NAMES = {
  interact = "Interaction",
  item_1 = "Sablier",
  item_2 = "Torche",
  item_3 = "Antidote",
}

local DIRECTION_VECTORS = {
  { 1, 0 }, { 0.7071, 0.7071 }, { 0, 1 }, { -0.7071, 0.7071 },
  { -1, 0 }, { -0.7071, -0.7071 }, { 0, -1 }, { 0.7071, -0.7071 },
}

function MovementTest:open_pause()
  local entries
  if self.on_exit then
    entries = { { label = self.exit_label or "Retour", on_press = function()
      scenes.pop() -- pause
      self.on_exit()
    end } }
  else
    entries = {
      { label = "Temples", on_press = function()
        scenes.switch(require("src.scenes.temple_viewer").new())
      end },
      { label = "Test appareil", on_press = function()
        scenes.switch(require("src.scenes.device_test").new())
      end },
    }
  end
  scenes.push(require("src.scenes.pause").new(entries))
end

-- options (facultatif) : temple (généré), on_exit (fonction), exit_label (texte)
function MovementTest.new(options)
  options = options or {}
  local self = setmetatable({}, MovementTest)
  self.pausable = true
  self.uses_multitouch = true -- le geste à 3 doigts du débogage est désactivé ici
  self.on_exit, self.exit_label = options.on_exit, options.exit_label
  if options.temple then
    self.map = GridMap.from_temple(options.temple, 16)
    self.temple = options.temple
  else
    self.map = GridMap.from_ascii(require("data.maps.test_playground"), 16)
  end
  local start = self.map:find_marker("P")
  local ts = self.map.tile_size
  self.player = Player.new(start.tx * ts + ts / 2, start.ty * ts + ts / 2)
  self.camera = Camera.new()
  self.controls = TouchControls.new()
  self.last_action = nil
  self.last_action_time = 0
  self.panel_text = ""
  self.panel_timer = 0
  actions.reset()
  return self
end

function MovementTest:display_changed()
  self.controls:layout()
end

function MovementTest:pause()
  self.controls:cancel_all()
  keyboard.reset()
  actions.reset()
end

function MovementTest:resume()
  actions.reset() -- un appui fait dans la pause ne doit pas agir au retour
end

-- Entrées : appelé par app.lua avant la simulation
function MovementTest:input_update(dt)
  self.controls:update(dt)
end

function MovementTest:fixed_update(step)
  self.player:update(step, actions.move_x(), actions.move_y(), self.map)

  for action, name in pairs(ACTION_NAMES) do -- chaque action est indépendante : ordre sans effet
    if actions.consume(action) then
      self.last_action = name
      self.last_action_time = clock.real_time
      log.info("Action : %s", name)
    end
  end
end

function MovementTest:update(dt)
  if actions.consume("pause") then
    self:open_pause()
  end
end

function MovementTest:keypressed(key)
  if key == "f4" then
    self.controls:set_visible(not self.controls.visible)
  end
end

function MovementTest:pointer_pressed(id, x, y) self.controls:pointer_pressed(id, x, y) end
function MovementTest:pointer_moved(id, x, y) self.controls:pointer_moved(id, x, y) end
function MovementTest:pointer_released(id, x, y) self.controls:pointer_released(id, x, y) end
function MovementTest:pointer_cancel_all()
  self.controls:cancel_all()
  keyboard.reset()
  actions.reset()
end

-- Dessin -------------------------------------------------------------------

local FLOOR_COLORS = {
  [GridMap.EXIT] = { 0.30, 0.55, 0.30 },
  [GridMap.ENTRANCE] = { 0.30, 0.40, 0.60 },
}

function MovementTest:draw_map(cam_x, cam_y, view_w, view_h)
  local map, ts = self.map, self.map.tile_size
  local lg = love.graphics
  local tx0 = math.max(0, math.floor(cam_x / ts))
  local ty0 = math.max(0, math.floor(cam_y / ts))
  local tx1 = math.min(map.w - 1, math.floor((cam_x + view_w) / ts))
  local ty1 = math.min(map.h - 1, math.floor((cam_y + view_h) / ts))
  for ty = ty0, ty1 do
    for tx = tx0, tx1 do
      local x, y = tx * ts - cam_x, ty * ts - cam_y
      local code = map:get(tx, ty)
      if code == GridMap.WALL or code == GridMap.SECRET then
        -- Mur vu de dessus : sommet clair, face avant sombre si le sol est en dessous
        lg.setColor(0.45, 0.40, 0.30, 1)
        lg.rectangle("fill", x, y, ts, ts)
        if not map:is_solid(tx, ty + 1) then
          lg.setColor(0.25, 0.21, 0.16, 1)
          lg.rectangle("fill", x, y + ts - 6, ts, 6)
          lg.setColor(0.18, 0.15, 0.11, 1)
          lg.rectangle("fill", x, y + ts - 1, ts, 1)
        end
        if code == GridMap.SECRET then
          -- indice discret : fissure (visible pour le test ; la révélation viendra en Mission 06)
          lg.setColor(0.20, 0.17, 0.12, 1)
          lg.rectangle("fill", x + 7, y + 3, 1, 5)
          lg.rectangle("fill", x + 8, y + 7, 1, 3)
        end
      elseif code == GridMap.DOOR then
        lg.setColor(0.35, 0.22, 0.12, 1)
        lg.rectangle("fill", x, y, ts, ts)
        lg.setColor(0.60, 0.45, 0.20, 1)
        lg.rectangle("fill", x + 2, y + 2, ts - 4, ts - 4)
        lg.setColor(0.25, 0.15, 0.08, 1)
        lg.rectangle("fill", x + 7, y + 2, 2, ts - 4)
      else
        local c = FLOOR_COLORS[code]
        if c then
          lg.setColor(c[1], c[2], c[3], 1)
        elseif (tx + ty) % 2 == 0 then
          lg.setColor(0.22, 0.24, 0.18, 1)
        else
          lg.setColor(0.24, 0.26, 0.20, 1)
        end
        lg.rectangle("fill", x, y, ts, ts)
      end
    end
  end
  if self.temple then
    self:draw_temple_markers(cam_x, cam_y, view_w, view_h)
  end
end

-- Éléments du temple (placeholders : leur comportement viendra en Missions 06 à 08)
function MovementTest:draw_temple_markers(cam_x, cam_y, view_w, view_h)
  local t, ts = self.temple, self.map.tile_size
  local lg = love.graphics
  local function visible(e)
    local x, y = e.tx * ts - cam_x, e.ty * ts - cam_y
    return x > -ts and y > -ts and x < view_w and y < view_h, x, y
  end
  for _, g in ipairs(t.gold) do
    local v, x, y = visible(g)
    if v then lg.setColor(0.95, 0.80, 0.20, 1); lg.rectangle("fill", x + 6, y + 6, 4, 4) end
  end
  for _, c in ipairs(t.chests) do
    local v, x, y = visible(c)
    if v then
      lg.setColor(0.50, 0.30, 0.12, 1); lg.rectangle("fill", x + 2, y + 4, 12, 9)
      lg.setColor(c.content == "relic" and 0.6 or 0.95, c.content == "relic" and 0.9 or 0.8, c.content == "relic" and 1 or 0.2, 1)
      lg.rectangle("fill", x + 7, y + 7, 2, 2)
    end
  end
  for _, l in ipairs(t.locks) do
    local v, x, y = visible(l)
    if v then
      lg.setColor(0.85, 0.75, 0.30, 1)
      if l.kind == "lever" then
        lg.rectangle("fill", x + 6, y + 2, 4, 10); lg.rectangle("fill", x + 4, y + 10, 8, 3)
      else
        lg.circle("line", x + 6, y + 6, 3); lg.rectangle("fill", x + 8, y + 6, 6, 2)
      end
    end
  end
  for _, e in ipairs(t.traps) do
    local v, x, y = visible(e)
    if v then
      lg.setColor(0.80, 0.30, 0.20, 1)
      lg.polygon("fill", x + 3, y + 13, x + 8, y + 3, x + 13, y + 13)
    end
  end
  for _, e in ipairs(t.creatures) do
    local v, x, y = visible(e)
    if v then
      lg.setColor(0.55, 0.25, 0.55, 1); lg.circle("fill", x + 8, y + 9, 5)
      lg.setColor(1, 1, 1, 1); lg.rectangle("fill", x + 6, y + 7, 1, 1); lg.rectangle("fill", x + 9, y + 7, 1, 1)
    end
  end
  local v, x, y = visible(t.treasure)
  if v then
    lg.setColor(0.35, 0.33, 0.30, 1); lg.rectangle("fill", x + 1, y + 6, 14, 9)
    lg.setColor(0.30, 0.95, 0.90, 1); lg.polygon("fill", x + 8, y, x + 13, y + 6, x + 8, y + 11, x + 3, y + 6)
  end
  for _, ev in ipairs(t.collapse_plan.events) do
    for _, tile in ipairs(ev.tiles) do
      local vv, cx, cy = visible({ tx = tile[1], ty = tile[2] })
      if vv then
        lg.setColor(0.9, 0.5, 0.1, 0.5)
        lg.rectangle("line", cx + 1.5, cy + 1.5, ts - 3, ts - 3)
      end
    end
  end
end

function MovementTest:draw_player(cam_x, cam_y)
  local lg = love.graphics
  local p = self.player
  local a = clock.alpha
  local px = p.prev_x + (p.x - p.prev_x) * a
  local py = p.prev_y + (p.y - p.prev_y) * a
  -- Pieds en (px, py + hh) ; sprite 16×24
  local fx = math.floor(px - cam_x + 0.5)
  local fy = math.floor(py + p.hh - cam_y + 0.5)
  local bob = 0
  if p:speed() > 5 then
    bob = math.floor(p.distance / 6) % 2
  end
  local sx, sy = fx - 8, fy - 24 - bob

  lg.setColor(0, 0, 0, 0.35)
  lg.ellipse("fill", fx, fy - 1, 6, 2)
  -- Indicateur de direction (8 directions)
  local d = DIRECTION_VECTORS[p.facing]
  lg.setColor(0.95, 0.80, 0.30, 1)
  lg.rectangle("fill", math.floor(fx + d[1] * 9 - 1 + 0.5), math.floor(fy - 2 + d[2] * 5 - 1 + 0.5), 2, 2)

  lg.setColor(0.35, 0.45, 0.30, 1)
  lg.rectangle("fill", sx + 4, sy + 12, 8, 10)
  lg.setColor(0.85, 0.20, 0.15, 1)
  lg.rectangle("fill", sx + 4, sy + 11, 8, 2)
  lg.setColor(0.90, 0.70, 0.55, 1)
  lg.rectangle("fill", sx + 5, sy + 5, 6, 6)
  lg.setColor(0.45, 0.30, 0.15, 1)
  lg.rectangle("fill", sx + 2, sy + 3, 12, 3)
  lg.rectangle("fill", sx + 5, sy, 6, 4)
  -- Jambes alternées pendant la marche
  lg.setColor(0.30, 0.25, 0.20, 1)
  if bob == 1 then
    lg.rectangle("fill", sx + 5, sy + 22, 2, 2)
  else
    lg.rectangle("fill", sx + 9, sy + 22, 2, 2)
  end
end

function MovementTest:draw_panel()
  local now = love.timer.getTime()
  if now >= self.panel_timer then
    self.panel_timer = now + 0.1
    local p = self.player
    local since = self.last_action and string.format("%s (il y a %.1f s)", self.last_action,
      clock.real_time - self.last_action_time) or "aucune"
    self.panel_text = string.format(
      "Entrée : x=%+.2f y=%+.2f |%.2f|\nVitesse : %.0f px/s  Direction : %s%s\nDernière action : %s\nDoigts captés : %d%s",
      actions.move_x(), actions.move_y(),
      math.sqrt(actions.move_x() ^ 2 + actions.move_y() ^ 2),
      p:speed(), p:direction_name(),
      (p.blocked_x or p.blocked_y) and "  [contre un mur]" or "",
      since, self.controls.router:capture_count(),
      self.controls.visible and "" or "\nF4 : afficher les commandes tactiles (souris)")
  end
  local lg = love.graphics
  local font = text.get("small")
  local safe = display.safe
  local pad = math.floor(display.mm(1.5))
  local w = math.floor(math.min(safe.w * 0.5, font:getWidth("Doigts captés : 0 F4 : afficher les commandes tactiles") + pad * 2))
  local _, lines = font:getWrap(self.panel_text, w - pad * 2)
  lg.push("all")
  lg.origin()
  lg.setFont(font)
  lg.setColor(0, 0, 0, 0.55)
  lg.rectangle("fill", math.floor(safe.x + pad), math.floor(safe.y + pad), w, #lines * font:getHeight() + pad * 2)
  lg.setColor(1, 1, 1, 1)
  lg.printf(self.panel_text, math.floor(safe.x + pad * 2), math.floor(safe.y + pad * 2), w - pad * 2)
  lg.pop()
end

function MovementTest:draw()
  local p = self.player
  local a = clock.alpha
  local px = p.prev_x + (p.x - p.prev_x) * a
  local py = p.prev_y + (p.y - p.prev_y) * a
  local world_w, world_h = self.map:pixel_size()
  self.camera:follow(px, py, display.logical_w, display.logical_h, world_w, world_h)

  display.begin_world()
  self:draw_map(self.camera.x, self.camera.y, display.logical_w, display.logical_h)
  self:draw_player(self.camera.x, self.camera.y)
  display.end_world()

  self:draw_panel()
  self.controls:draw()
end

return MovementTest

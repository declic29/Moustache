-- src/scenes/movement_test.lua — Scène d'exploration (Missions 02 à 05).
-- Sert au terrain de test, à l'exploration d'un temple du visualiseur (non sauvegardée) et à
-- l'exploration du temple de la partie (mode « monde » : cases explorées et position sauvegardées).
local display = require("src.platform.display")
local clock = require("src.core.clock")
local scenes = require("src.core.scene_manager")
local log = require("src.core.log")
local actions = require("src.input.actions")
local keyboard = require("src.input.keyboard")
local GridMap = require("src.game.grid_map")
local Player = require("src.game.player")
local Camera = require("src.render.camera")
local TempleRenderer = require("src.render.temple_renderer")
local TouchControls = require("src.ui.touch_controls")
local text = require("src.ui.text")
local session = require("src.progression.session")

local SAVE_INTERVAL = 30   -- s : sauvegarde périodique en mode monde (SAVE_SYSTEM.md §6)
local EXPLORE_RADIUS = 5   -- cases découvertes autour du joueur

local MovementTest = {}
MovementTest.__index = MovementTest

local ACTION_NAMES = {
  interact = "Interaction",
  item_1 = "Sablier",
  item_2 = "Torche",
  item_3 = "Antidote",
}

function MovementTest:open_pause()
  local entries
  if self.on_exit then
    entries = { { label = self.exit_label or "Retour", on_press = function()
      scenes.pop() -- pause
      self:persist_now()
      if self.entry then session.profile.store:backup() end -- copie de secours en quittant le temple
      self.on_exit()
    end } }
  else
    entries = {
      { label = "Titre", on_press = function()
        scenes.switch(require("src.scenes.title").new())
      end },
      { label = "Temples", on_press = function()
        scenes.switch(require("src.scenes.temple_viewer").new())
      end },
    }
  end
  local lighting = self.renderer.lighting
  table.insert(entries, 1, {
    label_fn = function() return lighting:preset_name() end,
    on_press = function()
      lighting:cycle_preset()
      session.settings:set("lighting_preset", lighting.preset)
    end,
  })
  self:persist_now() -- ouverture de la pause : moment sûr pour sauvegarder
  scenes.push(require("src.scenes.pause").new(entries))
end

-- options (facultatif) : temple (généré), entry (temple de la partie : active la sauvegarde),
-- resume (instantané de reprise), on_exit (fonction), exit_label (texte)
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
  self.renderer = TempleRenderer.new(self.map, self.temple, "jungle")
  self.renderer.lighting.preset = session.settings:get("lighting_preset") or 1

  -- Mode monde : temple de la partie, sauvegarde des cases explorées et de la position
  self.entry = options.entry
  if self.entry then
    self.explored = session.profile:explored_mask(self.entry, self.map.w)
    self.explored_count = 0
    for _ in pairs(self.explored) do self.explored_count = self.explored_count + 1 end
    self.save_timer = SAVE_INTERVAL
    self.last_save_time = nil
    if options.resume then
      local p = options.resume.player
      self.player.x, self.player.y, self.player.facing = p.x, p.y, p.facing
      self.player.prev_x, self.player.prev_y = p.x, p.y
      log.info("Reprise du temple en (%.0f, %.0f)", p.x, p.y)
    end
  end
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
      -- Les vraies actions arrivent en Missions 06 (interaction) et 07 (accessoires)
      self.last_action = name
      self.last_action_time = clock.real_time
    end
  end

  if self.entry then self:mark_explored() end
end

-- Cases découvertes autour du joueur (brouillard de la future mini-carte, persistant)
function MovementTest:mark_explored()
  local ts, w, h = self.map.tile_size, self.map.w, self.map.h
  local cx, cy = math.floor(self.player.x / ts), math.floor(self.player.y / ts)
  if cx == self.last_explored_x and cy == self.last_explored_y then return end
  self.last_explored_x, self.last_explored_y = cx, cy
  local r = EXPLORE_RADIUS
  for dy = -r, r do
    for dx = -r, r do
      local x, y = cx + dx, cy + dy
      if dx * dx + dy * dy <= r * r and x >= 0 and y >= 0 and x < w and y < h then
        local i = y * w + x + 1
        if not self.explored[i] then
          self.explored[i] = true
          self.explored_count = self.explored_count + 1
        end
      end
    end
  end
end

-- Sauvegarde : cases explorées + partie (A/B) + instantané de reprise. Sans effet hors mode monde.
function MovementTest:persist_now()
  if not self.entry then return end
  local profile = session.profile
  profile:store_explored(self.entry, self.explored, self.map.w)
  local ok, err = profile:save()
  local p = self.player
  profile:write_suspend({ temple_key = self.entry.key, phase = "exploration",
                          player = { x = p.x, y = p.y, facing = p.facing } })
  self.save_timer = SAVE_INTERVAL
  if ok then
    self.last_save_time = love.timer.getTime()
  else
    log.warn("Sauvegarde impossible : %s", tostring(err))
  end
end

function MovementTest:update(dt)
  self.renderer:update(dt)
  self.camera:update(dt)
  if self.entry then
    self.save_timer = self.save_timer - dt
    if self.save_timer <= 0 then self:persist_now() end
  end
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
    if self.entry then
      local ago = self.last_save_time and string.format("il y a %.0f s", now - self.last_save_time) or "pas encore"
      self.panel_text = self.panel_text .. string.format("\nExploré : %d cases — sauvegarde : %s",
        self.explored_count, ago)
    end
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

function MovementTest:exit()
  self.renderer:release()
end

function MovementTest:draw()
  local p = self.player
  local a = clock.alpha
  local px = p.prev_x + (p.x - p.prev_x) * a
  local py = p.prev_y + (p.y - p.prev_y) * a
  local world_w, world_h = self.map:pixel_size()
  self.camera:follow(px, py, display.logical_w, display.logical_h, world_w, world_h)

  display.begin_world()
  self.renderer:draw(px, py + p.hh, p, self.camera) -- position des pieds
  display.end_world()

  self:draw_panel()
  self.controls:draw()
end

return MovementTest

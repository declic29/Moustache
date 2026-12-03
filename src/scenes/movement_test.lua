-- src/scenes/movement_test.lua — Scène d'exploration (Missions 02 à 07).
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
local TempleState = require("src.game.temple_state")
local Minimap = require("src.ui.minimap")
local Hud = require("src.ui.hud")
local debug_overlay = require("src.ui.debug_overlay")
local icfg = require("data.interactions")
local dcfg = require("data.dangers")
local Health = require("src.game.health")
local Items = require("src.game.items")
local Dangers = require("src.game.dangers")

local WORLD = "jungle" -- monde courant (plusieurs mondes en Mission 09)

local ITEM_NAMES = { hourglass = "Sablier", torch = "Torche", antidote = "Antidote" }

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
  self.options = options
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

  -- Mode monde : temple de la partie, sauvegarde des cases explorées et de la position
  self.entry = options.entry
  if self.temple then
    -- État du temple (Mission 06). Hors mode monde : état local, non sauvegardé.
    local profile = self.entry and session.profile
    self.state = TempleState.new(self.temple, self.map, {
      progress = self.entry and self.entry.progress or {},
      visit = options.resume and options.resume.visit or nil,
      progression = profile and profile.data.progression or { gold_total = 0, relics = {} },
      temple_key = self.entry and self.entry.key or "visualiseur",
    })
    self.explored = self.entry and session.profile:explored_mask(self.entry, self.map.w) or {}
    self.explored_count = 0
    for _ in pairs(self.explored) do self.explored_count = self.explored_count + 1 end
    self.hud = Hud.new()
    -- Dangers, santé et accessoires (Mission 07). Reprise : cœurs, poison et charges conservés.
    local run = options.resume and options.resume.run
    self.health = Health.new(run and run.health)
    self.items = Items.new(run and run.items)
    self.dangers = Dangers.new(self.temple, self.map)
    self.local_lives = dcfg.health.lives_per_world -- hors mode monde (visualiseur)
  end
  if self.entry then
    self.save_timer = SAVE_INTERVAL
    self.last_save_time = nil
    if options.resume then
      local p = options.resume.player
      self.player.x, self.player.y, self.player.facing = p.x, p.y, p.facing
      self.player.prev_x, self.player.prev_y = p.x, p.y
      log.info("Reprise du temple en (%.0f, %.0f)", p.x, p.y)
    end
  end
  -- Le rendu est créé après l'état : portes ouvertes et murs révélés sont déjà sur la carte
  self.renderer = TempleRenderer.new(self.map, self.temple, "jungle")
  self.renderer.state = self.state
  self.renderer.dangers, self.renderer.health, self.renderer.items = self.dangers, self.health, self.items
  self.renderer.lighting.preset = session.settings:get("lighting_preset") or 1
  if self.state then
    self.minimap = Minimap.new(self.map, self.temple, self.state)
    self:mark_explored()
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

-- Vies restantes dans le monde courant
function MovementTest:lives()
  if self.entry then return session.profile:lives(WORLD, dcfg.health.lives_per_world) end
  return self.local_lives
end

-- Plus de cœurs : une vie perdue (D28), message, puis retour à l'entrée ou à la carte
function MovementTest:start_dying()
  local left
  if self.entry then
    left = session.profile:lose_life(WORLD, dcfg.health.lives_per_world)
    session.profile:store_explored(self.entry, self.explored, self.map.w) -- la carte reste acquise
    session.profile:save()
    session.profile:invalidate_suspend() -- la visite recommence : l'instantané ne vaut plus
  else
    self.local_lives = self.local_lives - 1
    left = self.local_lives
    if left <= 0 then self.local_lives = dcfg.health.lives_per_world end
  end
  self.dying = { timer = dcfg.death.duration, lives_left = left }
  actions.reset()
end

function MovementTest:finish_dying()
  local d = self.dying
  if d.lives_left <= 0 and self.on_exit then
    self.on_exit() -- retour sur la carte (pour l'instant le titre) : le temple est à refaire
    return
  end
  -- Nouvelle visite depuis l'entrée : cases explorées et secrets conservés, dangers remis à zéro
  local o = self.options
  scenes.switch(MovementTest.new({ temple = o.temple, entry = o.entry, on_exit = o.on_exit,
                                   exit_label = o.exit_label }))
end

function MovementTest:fixed_update(step)
  local p = self.player
  if self.dying then
    self.dying.timer = self.dying.timer - step
    if self.dying.timer <= 0 then self:finish_dying() end
    return
  end
  p:update(step, actions.move_x(), actions.move_y(), self.map)

  local st = self.state
  if st then
    st:update(p.x, p.y, p.hw, p.hh, p.facing)
    -- Pas d'interaction pendant le saut de joie (le joueur garde la main juste après)
    if actions.consume("interact") and p:jump_progress() == 0 then
      st:interact(p.x, p.y, p.facing)
      self.last_action, self.last_action_time = "Interaction", clock.real_time
    end
    self:handle_events(st:take_events())

    -- Accessoires
    for i = 1, 3 do
      if actions.consume("item_" .. i) then self:use_item(i) end
    end
    -- Dangers : temps du temple ralenti par le sablier ; le chat et son poison ne le sont pas
    self.dangers:update(step * self.items:time_scale(), p, self.health)
    self.health:update(step)
    self.items:update(step)
    self:handle_danger_events(self.dangers:take_events())
    self:handle_danger_events(self.health:take_events())
    if self.health:dead() then self:start_dying() end
  end

  for action, name in pairs(ACTION_NAMES) do -- chaque action est indépendante : ordre sans effet
    if actions.consume(action) then
      -- Les accessoires arrivent en Mission 07
      self.last_action = name
      self.last_action_time = clock.real_time
    end
  end

  if self.explored then self:mark_explored() end
end

function MovementTest:use_item(i)
  local result, name = self.items:use(i, self.health)
  local label = ITEM_NAMES[name] or "?"
  local hud = self.hud
  if result == "used" then
    if name == "hourglass" then hud:message("Le temps ralentit…")
    elseif name == "torch" then hud:message("La torche s'allume")
    else hud:message("Poison soigné !") end
    self.save_soon = true
  elseif result == "empty" then hud:message("Plus de " .. label:lower())
  elseif result == "useless" then hud:message("Tu n'es pas empoisonné")
  elseif result == "active" then hud:message(label .. " déjà en cours") end
  self.last_action, self.last_action_time = label, clock.real_time
end

-- Brève expression du portrait (touché, content), puis retour à la tête liée aux vies
function MovementTest:react(name)
  if dcfg.portraits.reactions and name then
    self.reaction = { name = name, timer = dcfg.portraits.reaction_time }
  end
end

function MovementTest:handle_danger_events(events)
  for _, e in ipairs(events) do
    local t = e.type
    if t == "hurt" or t == "poison_tick" then
      self.camera:shake(2, 0.2)
      self.hurt_flash = 0.25
      self:react(dcfg.portraits.hurt)
    elseif t == "poisoned" then
      self.hud:message("Empoisonné ! Antidote : bouton 3")
    elseif t == "cured" then
      -- message déjà donné par l'accessoire
    elseif t == "fell" then
      if e.x then
        self.player.x, self.player.y = e.x, e.y
        self.player.prev_x, self.player.prev_y = e.x, e.y
        self.player.vx, self.player.vy = 0, 0
      end
      self.hud:message("Le sol s'effondre !")
    elseif t == "tile_changed" then
      self.renderer:tile_changed(e.tx, e.ty)
      if self.minimap then self.minimap:mark_dirty() end
    end
  end
end

-- Événements de l'état du temple → messages, saut de joie, secousse, sauvegarde
function MovementTest:handle_events(events)
  local hud, cam = self.hud, self.camera
  for _, e in ipairs(events) do
    local t = e.type
    if t == "tile_changed" then
      self.renderer:tile_changed(e.tx, e.ty)
      self.minimap:mark_dirty()
    elseif t == "gold" then
      self.gold_dirty = true
    elseif t == "key" then
      self.player:celebrate()
      self:react(dcfg.portraits.joy)
      hud:message("Clé ancienne !")
      self.save_soon = true
    elseif t == "door_unlocked" then
      hud:message("La clé ancienne ouvre la porte")
      cam:shake(icfg.lever_shake[1], icfg.lever_shake[2])
      self.save_soon = true
    elseif t == "lever" then
      cam:shake(icfg.lever_shake[1], icfg.lever_shake[2])
      hud:message(e.opened > 0 and "Un mécanisme s'ouvre au loin…" or "Clac !")
      self.save_soon = true
    elseif t == "plate" then
      cam:shake(icfg.lever_shake[1], icfg.lever_shake[2])
      hud:message(e.opened > 0 and "Clic ! Des pics se baissent…" or "Clic !")
      self.save_soon = true
    elseif t == "trap_closed" then
      cam:shake(icfg.lever_shake[1] + 1, icfg.lever_shake[2])
      hud:message("Clac ! Des pics surgissent derrière toi !")
      self.save_soon = true
    elseif t == "plate_click" then
      hud:message("Clic !")
      self.save_soon = true
    elseif t == "chest" then
      self.renderer:chest_opened(e.chest)
      hud:message(string.format("Coffre : %d pièces d'or", e.value))
      self.save_soon = true
    elseif t == "relic" then
      self.renderer:chest_opened(e.chest)
      self.player:celebrate()
      self:react(dcfg.portraits.joy)
      hud:message("Une relique !")
      self.save_soon = true
    elseif t == "secret" then
      cam:shake(icfg.secret_shake[1], icfg.secret_shake[2])
      hud:message(string.format("Passage secret ! (%d/%d)", e.found, e.total))
      self.save_soon = true
    elseif t == "exit" then
      hud:message(string.format("Sortie découverte ! (%d/%d)", e.found, e.total))
      self.minimap:mark_dirty()
      self.save_soon = true
    elseif t == "door_locked" then
      local hints = { lever = "Un levier l'ouvre quelque part", plate = "Une dalle baisse ces pics quelque part" }
      hud:message(hints[e.kind] or "Il faut la clé ancienne")
    elseif t == "nothing" then
      hud:message("Rien de caché ici")
    end
  end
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
          if self.minimap then self.minimap:mark_dirty() end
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
                          player = { x = p.x, y = p.y, facing = p.facing },
                          visit = self.state and self.state:visit_snapshot() or nil,
                          run = self.health and { health = self.health:snapshot(), items = self.items:snapshot() } or nil })
  self.save_soon, self.gold_dirty = false, false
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
  if self.hud then self.hud:update(dt) end
  if self.hurt_flash then self.hurt_flash = math.max(0, self.hurt_flash - dt) end
  if self.reaction then
    self.reaction.timer = self.reaction.timer - dt
    if self.reaction.timer <= 0 then self.reaction = nil end
  end
  if self.minimap then self.minimap:update(dt, self.explored) end
  if self.entry then
    self.save_timer = self.save_timer - dt
    -- Événement important (clé, coffre, secret, sortie…) : sauvegarde immédiate
    if self.save_timer <= 0 or self.save_soon then self:persist_now() end
  end
  if actions.consume("pause") and not self.dying then
    self:open_pause()
  end
end

function MovementTest:keypressed(key)
  if key == "f4" then
    self.controls:set_visible(not self.controls.visible)
  elseif (key == "m" or key == "tab") and self.minimap then
    self.minimap:toggle()
  end
end

function MovementTest:pointer_pressed(id, x, y)
  -- Appui sur la mini-carte : agrandir / réduire (le doigt n'est pas transmis aux commandes)
  if self.minimap and self.minimap:contains(x, y) then
    self.minimap:toggle()
    return
  end
  self.controls:pointer_pressed(id, x, y)
end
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
  local top = (self.hud and self.hud.portrait_bottom > 0) and self.hud.portrait_bottom or safe.y
  local w = math.floor(math.min(safe.w * 0.5, font:getWidth("Doigts captés : 0 F4 : afficher les commandes tactiles") + pad * 2))
  local _, lines = font:getWrap(self.panel_text, w - pad * 2)
  lg.push("all")
  lg.origin()
  lg.setFont(font)
  lg.setColor(0, 0, 0, 0.55)
  lg.rectangle("fill", math.floor(safe.x + pad), math.floor(top + pad), w, #lines * font:getHeight() + pad * 2)
  lg.setColor(1, 1, 1, 1)
  lg.printf(self.panel_text, math.floor(safe.x + pad * 2), math.floor(top + pad * 2), w - pad * 2)
  lg.pop()
end

function MovementTest:exit()
  self.renderer:release()
  if self.minimap then self.minimap:release() end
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

  if debug_overlay.visible or not self.hud then self:draw_panel() end
  self.controls:draw(self.items)
  if self.hud then
    local lg = love.graphics
    -- Sablier : léger voile bleu ; coup reçu : bref voile rouge
    if self.items:time_scale() < 1 or (self.hurt_flash or 0) > 0 then
      lg.push("all")
      lg.origin()
      if self.items:time_scale() < 1 then lg.setColor(0.35, 0.5, 1.0, 0.13) else lg.setColor(1, 0.1, 0.05, self.hurt_flash) end
      lg.rectangle("fill", 0, 0, lg.getDimensions())
      lg.pop()
    end
    local st = self.state
    local target = st.target
    self.hud:draw({
      gold = st.progression.gold_total,
      keys = st:key_count(),
      hearts = self.health.hearts, max_hearts = self.health.max, poisoned = self.health:poisoned(),
      lives = self:lives(),
      portrait = self.reaction and self.reaction.name or nil,
      items = self.items,
      prompt = (not self.dying and target) and target.label or nil,
      controls = self.controls,
    })
    self.minimap:draw(self.controls, px, py)
    if self.dying then self.hud:draw_death(self.dying, dcfg.death.duration) end
  end
end

return MovementTest

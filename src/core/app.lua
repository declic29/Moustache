-- src/core/app.lua — Application : installe les callbacks LÖVE, boucle à pas fixe,
-- routage des entrées vers la pile de scènes, cycle de vie.
local gamepad = require("src.input.gamepad")
local menu_nav = require("src.ui.menu_nav")
local music = require("src.audio.music")
local game_cfg = require("data.game")
local log = require("src.core.log")
local events = require("src.core.events")
local clock = require("src.core.clock")
local scenes = require("src.core.scene_manager")
local display = require("src.platform.display")
local lifecycle = require("src.platform.lifecycle")
local text = require("src.ui.text")
local overlay = require("src.ui.debug_overlay")
local actions = require("src.input.actions")
local keyboard = require("src.input.keyboard")
local session = require("src.progression.session")

local app = {}

local STEP = 1 / game_cfg.simulation_hz
local MAX_STEPS = game_cfg.max_steps_per_frame
local MAX_DT = game_cfg.max_frame_dt
local INTERRUPTION_GAP = game_cfg.interruption_gap
local frames_since_start = 0

local accumulator = 0
local timing = { update_ms = 0, draw_ms = 0, steps = 0, drawcalls = 0, texture_mb = 0,
                 max_raw_dt = 0, frames = 0 }
local graphics_stats = {} -- table réutilisée par love.graphics.getStats

-- Vérification périodique de la zone sûre (elle peut changer sans redimensionnement).
local SAFE_AREA_CHECK_INTERVAL = 0.5
local safe_area_timer = 0

-- Nombre de doigts posés (pour le geste à 3 doigts du débogage).
local active_touch_count = 0

local function open_pause_if_needed()
  local top = scenes.top()
  if top and top.pausable then
    scenes.push(require("src.scenes.pause").new())
  end
end

function app.load()
  love.graphics.setDefaultFilter("nearest", "nearest")
  love.keyboard.setKeyRepeat(false)

  local major, minor, revision, codename = love.getVersion()
  log.info("Démarrage du jeu (horloge LÖVE : %.1f s)", love.timer.getTime())
  log.info("Moustache et la patte du destin %s — LÖVE %d.%d.%d (%s) — %s",
    game_cfg.version, major, minor, revision, codename, love.system.getOS())

  if major ~= 11 or minor ~= 5 then
    log.warn("Version de LÖVE %d.%d différente de la cible 11.5 (CLAUDE.md §1)", major, minor)
  end

  display.init()
  text.refresh()
  lifecycle.init()
  session.init(game_cfg.version)
  local overlay_setting = session.settings:get("debug_overlay")
  -- sans outils de développement, les infos de débogage ne s'affichent jamais d'office (20/12/2026 :
  -- même si un ancien réglage les avait mémorisées)
  if overlay_setting == nil or not game_cfg.dev_tools then overlay_setting = game_cfg.debug_overlay end
  overlay.init(timing, overlay_setting)
  love.audio.setVolume(session.settings:get("muted") and 0 or 1) -- sons coupés depuis le menu pause
  gamepad.load() -- boutons de la manette (Options manette, 16/12/2026)
  gamepad.on_trigger = function(name) app.gamepadpressed(nil, name) end

  events.subscribe("app_suspend", function()
    active_touch_count = 0
    keyboard.reset()
    gamepad.reset()
    actions.reset()
    scenes.broadcast("persist_now") -- le système peut fermer l'application sans prévenir
    scenes.call("pointer_cancel_all")
    open_pause_if_needed()
  end)
  events.subscribe("app_resume", function()
    accumulator = 0 -- aucune avance de simulation pendant l'absence
  end)
  events.subscribe("app_quit", function()
    scenes.broadcast("persist_now")
  end)
  events.subscribe("app_interrupted", function()
    accumulator = 0
    active_touch_count = 0
    scenes.call("pointer_cancel_all")
    open_pause_if_needed()
  end)

  scenes.switch(require("src.scenes.splash").new()) -- logo « Oxy Game », puis l'écran titre (24/12/2026)
end

function app.update(dt)
  local started = love.timer.getTime()
  music.update(math.min(dt, 0.25)) -- fondus des musiques (15/12/2026)
  music.update_ambience(math.min(dt, 0.25)) -- ambiance de l'éboulement (19/12/2026)
  frames_since_start = frames_since_start + 1
  timing.frames = frames_since_start
  if frames_since_start > 10 and dt > timing.max_raw_dt then
    timing.max_raw_dt = dt -- diagnostic : plus long intervalle entre deux images
  end
  -- Les premières images peuvent être longues (chargement) : pas de détection au démarrage.
  if dt > INTERRUPTION_GAP and frames_since_start > 10 then
    lifecycle.frame_gap(dt)
  end
  if dt > MAX_DT then
    dt = MAX_DT
  end

  -- Entrées avant la simulation : clavier, commandes tactiles de la scène, puis combinaison
  keyboard.update()
  gamepad.update()
  local top_scene = scenes.top()
  if top_scene and top_scene.pad_menu then menu_nav.update(top_scene, dt) end
  scenes.call("input_update", dt)
  actions.update()

  accumulator = accumulator + dt
  local steps = 0
  while accumulator >= STEP and steps < MAX_STEPS do
    clock.advance(STEP)
    scenes.call("fixed_update", STEP)
    accumulator = accumulator - STEP
    steps = steps + 1
  end
  if accumulator >= STEP then
    accumulator = 0 -- retard abandonné plutôt que rattrapé
  end
  clock.alpha = accumulator / STEP

  safe_area_timer = safe_area_timer - dt
  if safe_area_timer <= 0 then
    safe_area_timer = SAFE_AREA_CHECK_INTERVAL
    if display.safe_area_changed() then
      app.resize()
    end
  end

  scenes.call("update", dt)
  overlay.update(dt)

  timing.steps = steps
  timing.update_ms = (love.timer.getTime() - started) * 1000
end

function app.draw()
  local started = love.timer.getTime()
  scenes.draw()
  love.graphics.getStats(graphics_stats) -- mesuré avant l'overlay, qui ne doit pas se compter
  timing.drawcalls = graphics_stats.drawcalls
  timing.texture_mb = graphics_stats.texturememory / 1048576
  overlay.draw()
  timing.draw_ms = (love.timer.getTime() - started) * 1000 -- temps CPU de soumission
end

function app.resize()
  display.refresh()
  text.refresh()
  scenes.broadcast("display_changed")
end

-- Rotation de l'écran (ex. paysage ↔ paysage inversé) : la zone sûre se déplace.
function app.displayrotated(index, orientation)
  display.rotation_count = display.rotation_count + 1
  log.info("Rotation de l'écran : %s", tostring(orientation))
  app.resize()
  safe_area_timer = 0.1 -- revérifie peu après : le système peut mettre à jour la zone sûre en différé
end

function app.keypressed(key, scancode, isrepeat)
  if key == "f3" then
    overlay.toggle()
    session.settings:set("debug_overlay", overlay.visible)
    return
  end
  local top = scenes.top()
  if top and top.uses_multitouch then
    keyboard.keypressed(key, scancode, isrepeat) -- actions de gameplay (dont Échap → pause)
  end
  if top and top.pad_menu and not isrepeat and menu_nav.key(top, key) then return end -- menus au clavier
  scenes.call("keypressed", key, scancode, isrepeat)
end

function app.keyreleased(key, scancode)
  keyboard.keyreleased(key, scancode)
end

-- Manette (16/12/2026) : capture pour l'écran d'options, sinon menus (pad_menu), sinon actions de jeu
function app.gamepadpressed(joystick, button)
  local top = scenes.top()
  if gamepad.capturing() then gamepad.pressed(button) return end
  if top and top.pad_menu then
    menu_nav.pad(top, button)
    return
  end
  gamepad.pressed(button)
end

function app.gamepadreleased(joystick, button)
  gamepad.released(button)
end

-- Souris : ignorée si elle est émulée à partir du tactile (MOBILE_CONTROLS.md §4.3).
function app.mousepressed(x, y, button, istouch)
  if istouch or button ~= 1 then return end
  scenes.call("pointer_pressed", "mouse", x, y)
end

function app.mousemoved(x, y, dx, dy, istouch)
  if istouch then return end
  scenes.call("pointer_moved", "mouse", x, y)
end

function app.mousereleased(x, y, button, istouch)
  if istouch or button ~= 1 then return end
  scenes.call("pointer_released", "mouse", x, y)
end

function app.touchpressed(id, x, y)
  active_touch_count = active_touch_count + 1
  local top = scenes.top()
  -- Geste à 3 doigts réservé aux écrans sans commandes de jeu (joystick + 2 boutons = 3 doigts)
  if game_cfg.dev_tools and active_touch_count == 3 and not (top and top.uses_multitouch) then
    overlay.toggle()
  end
  scenes.call("pointer_pressed", id, x, y)
end

function app.touchmoved(id, x, y)
  scenes.call("pointer_moved", id, x, y)
end

function app.touchreleased(id, x, y)
  active_touch_count = math.max(0, active_touch_count - 1)
  scenes.call("pointer_released", id, x, y)
end

-- Installe les callbacks LÖVE.
function app.get_timing()
  return timing
end

function app.install()
  love.load = app.load
  love.update = app.update
  love.draw = app.draw
  love.resize = app.resize
  love.displayrotated = app.displayrotated
  love.keypressed = app.keypressed
  love.keyreleased = app.keyreleased
  love.mousepressed = app.mousepressed
  love.mousemoved = app.mousemoved
  love.mousereleased = app.mousereleased
  love.touchpressed = app.touchpressed
  love.touchmoved = app.touchmoved
  love.touchreleased = app.touchreleased
  love.gamepadpressed = app.gamepadpressed
  love.gamepadreleased = app.gamepadreleased
  love.focus = lifecycle.focus
  love.visible = lifecycle.visible
  love.lowmemory = lifecycle.low_memory
  love.quit = lifecycle.quit
end

return app

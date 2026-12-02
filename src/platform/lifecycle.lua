-- src/platform/lifecycle.lua — Cycle de vie de l'application (MOBILE_CONTROLS.md §8).
-- Combine focus et visibilité en un seul état « suspendu » et publie :
--   "app_suspend", "app_resume", "app_low_memory", "app_quit"
-- Le jeu ne doit jamais compter sur love.quit sur mobile.
local events = require("src.core.events")
local log = require("src.core.log")

local lifecycle = {
  has_focus = true,
  is_visible = true,
  suspended = false,
  suspend_count = 0,
  last_suspend_duration = 0,
  low_memory_count = 0,
  -- Diagnostic (test T05) : nombre brut d'événements reçus du système
  focus_lost = 0, focus_gained = 0,
  hidden = 0, shown = 0,
  -- Repli : interruption déduite d'un saut de temps entre deux images (boucle bloquée en arrière-plan)
  gap_count = 0,
  last_gap = 0,
}

local suspend_started_at = nil
local resumed_at = -math.huge -- heure de la dernière reprise signalée par focus/visible
local paused_sources = nil

local function update_state()
  local should_suspend = not (lifecycle.has_focus and lifecycle.is_visible)
  if should_suspend == lifecycle.suspended then
    return
  end
  lifecycle.suspended = should_suspend

  if should_suspend then
    lifecycle.suspend_count = lifecycle.suspend_count + 1
    suspend_started_at = love.timer.getTime()
    -- Pause audio explicite (correctif LÖVE 11.5 : Android ne coupait pas toujours le son).
    paused_sources = love.audio.pause()
    log.info("Suspension n°%d", lifecycle.suspend_count)
    events.publish("app_suspend")
  else
    if suspend_started_at then
      lifecycle.last_suspend_duration = love.timer.getTime() - suspend_started_at
      suspend_started_at = nil
    end
    if paused_sources then
      love.audio.play(paused_sources)
      paused_sources = nil
    end
    resumed_at = love.timer.getTime()
    log.info("Reprise après %.1f s", lifecycle.last_suspend_duration)
    events.publish("app_resume")
  end
end

function lifecycle.init()
  lifecycle.has_focus = love.window.hasFocus()
  lifecycle.is_visible = love.window.isVisible()
end

function lifecycle.focus(focused)
  if focused then
    lifecycle.focus_gained = lifecycle.focus_gained + 1
  else
    lifecycle.focus_lost = lifecycle.focus_lost + 1
  end
  log.info("love.focus(%s)", tostring(focused))
  lifecycle.has_focus = focused
  update_state()
end

function lifecycle.visible(visible)
  if visible then
    lifecycle.shown = lifecycle.shown + 1
  else
    lifecycle.hidden = lifecycle.hidden + 1
  end
  log.info("love.visible(%s)", tostring(visible))
  lifecycle.is_visible = visible
  update_state()
end

-- Appelé par app.update quand l'écart entre deux images dépasse le seuil.
-- Sur Android, la boucle est bloquée en arrière-plan : au retour, le premier dt est très grand.
-- Repli de sécurité au cas où focus/visible ne seraient pas reçus : en temps normal
-- (vérifié sur Android le 02/12/2026), la reprise vient d'être signalée et on ignore l'écart.
function lifecycle.frame_gap(seconds)
  if lifecycle.suspended or love.timer.getTime() - resumed_at < 1.0 then
    return -- déjà traité par focus/visible
  end
  lifecycle.gap_count = lifecycle.gap_count + 1
  lifecycle.last_gap = seconds
  log.info("Interruption déduite d'un saut de temps de %.1f s (n°%d)", seconds, lifecycle.gap_count)
  events.publish("app_interrupted", seconds)
end

function lifecycle.low_memory()
  lifecycle.low_memory_count = lifecycle.low_memory_count + 1
  log.warn("Mémoire faible signalée par le système (n°%d)", lifecycle.low_memory_count)
  events.publish("app_low_memory")
  collectgarbage("collect")
end

function lifecycle.quit()
  log.info("Fermeture demandée")
  events.publish("app_quit")
  return false -- false : la fermeture est autorisée
end

return lifecycle

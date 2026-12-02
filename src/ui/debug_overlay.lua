-- src/ui/debug_overlay.lua — Affichage de débogage : FPS, temps CPU, mémoire, appels de dessin.
-- Bascule : F3 au clavier, appui simultané à 3 doigts sur mobile.
local display = require("src.platform.display")
local text = require("src.ui.text")

local overlay = {
  visible = true,
}

local timing = nil       -- table partagée avec app.lua (update_ms, draw_ms, steps)
local refresh_timer = 0
local lines = {}

function overlay.init(shared_timing, visible)
  timing = shared_timing
  overlay.visible = visible
end

function overlay.toggle()
  overlay.visible = not overlay.visible
end

function overlay.update(dt)
  if not overlay.visible then
    return
  end
  refresh_timer = refresh_timer - dt
  if refresh_timer > 0 then
    return
  end
  refresh_timer = 0.25 -- rafraîchissement 4 fois par seconde : lisible et peu coûteux

  lines[1] = string.format("FPS %d", love.timer.getFPS())
  lines[2] = string.format("update %.2f ms  draw %.2f ms", timing.update_ms, timing.draw_ms)
  lines[3] = string.format("Lua %.0f Ko", collectgarbage("count"))
  lines[4] = string.format("draws %d  tex %.1f Mo", timing.drawcalls, timing.texture_mb)
end

function overlay.draw()
  if not overlay.visible or #lines == 0 then
    return
  end
  local font = text.get("small")
  local safe = display.safe
  local pad = math.floor(display.mm(1.5))
  local width = 0
  for i = 1, #lines do
    width = math.max(width, font:getWidth(lines[i]))
  end
  local height = #lines * font:getHeight()
  local x = math.floor(safe.x + safe.w - width - pad * 3)
  local y = math.floor(safe.y + pad)

  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.setColor(0, 0, 0, 0.65)
  love.graphics.rectangle("fill", x - pad, y - pad, width + pad * 2, height + pad * 2)
  love.graphics.setFont(font)
  love.graphics.setColor(0.6, 1, 0.6, 1)
  for i = 1, #lines do
    love.graphics.print(lines[i], x, y + (i - 1) * font:getHeight())
  end
  love.graphics.pop()
end

return overlay

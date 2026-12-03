-- src/scenes/device_test.lua — Écran de test de l'appareil (Mission 01, tests T01, T02, T05).
-- Affiche : damier de tuiles 16×16, motif de pixels, zone sûre, personnage placeholder
-- en mouvement, marqueurs tactiles, mesures de l'écran. Le rapport peut être copié.
-- Cette scène est un outil de mise au point : elle sera retirée du parcours normal plus tard.
local game_cfg = require("data.game")
local display_cfg = require("data.display")
local clock = require("src.core.clock")
local scenes = require("src.core.scene_manager")
local display = require("src.platform.display")
local lifecycle = require("src.platform.lifecycle")
local text = require("src.ui.text")
local widgets = require("src.ui.widgets")
local log = require("src.core.log")
local timing = require("src.core.app").get_timing()

local DeviceTest = {}
DeviceTest.__index = DeviceTest

local TILE = display_cfg.tile_size
local HERO_W, HERO_H = 16, 24

function DeviceTest.new()
  local self = setmetatable({}, DeviceTest)
  self.pausable = true
  self.time = 0
  self.hero_x, self.hero_y = 0, 0
  self.prev_x, self.prev_y = 0, 0
  self.pointers = {}          -- id → { x, y, number }
  self.pointer_count = 0
  self.max_pointers = 0
  self.next_number = 1
  self.toast = nil
  self.toast_time = 0
  self.report_text = ""
  self.started_at = love.timer.getTime()
  self.report_timer = 0

  self.buttons = {
    widgets.button({ label = "Copier le rapport", on_press = function() self:copy_report() end }),
    widgets.button({ label = "Pause", on_press = function()
      scenes.push(require("src.scenes.pause").new({
      { label = "Déplacement", on_press = function()
        scenes.switch(require("src.scenes.movement_test").new())
      end },
    }))
    end }),
  }
  self:layout()
  self:update_hero()
  self.prev_x, self.prev_y = self.hero_x, self.hero_y
  return self
end

function DeviceTest:layout()
  local safe = display.safe
  local margin = math.floor(display.mm(4))
  local h = math.floor(display.mm(11))
  local gap = math.floor(display.mm(3))
  local font = text.get("normal")
  local y = math.floor(safe.y + safe.h - margin - h)
  local right = math.floor(safe.x + safe.w - margin)
  for i = #self.buttons, 1, -1 do
    local button = self.buttons[i]
    local w = math.max(math.floor(display.mm(26)), font:getWidth(button.label) + math.floor(display.mm(8)))
    button:set_rect(right - w, y, w, h)
    right = right - w - gap
  end
end

function DeviceTest:display_changed()
  self:layout()
end

function DeviceTest:pause()
  self:pointer_cancel_all()
end

-- Trajectoire circulaire : révèle les saccades et le scintillement des sous-pixels.
function DeviceTest:update_hero()
  local cx, cy = display.logical_w / 2, display.logical_h / 2
  local radius = math.min(display.logical_w, display.logical_h) * 0.3
  local angle = self.time * 0.8
  self.hero_x = cx + math.cos(angle) * radius - HERO_W / 2
  self.hero_y = cy + math.sin(angle) * radius - HERO_H / 2
end

function DeviceTest:fixed_update(step)
  self.prev_x, self.prev_y = self.hero_x, self.hero_y
  self.time = self.time + clock.game_dt(step)
  self:update_hero()
end

function DeviceTest:update(dt)
  if self.toast then
    self.toast_time = self.toast_time - dt
    if self.toast_time <= 0 then
      self.toast = nil
    end
  end
end

function DeviceTest:keypressed(key)
  if key == "escape" then
    scenes.push(require("src.scenes.pause").new({
      { label = "Terrain de déplacement", on_press = function()
        scenes.switch(require("src.scenes.movement_test").new())
      end },
    }))
  elseif key == "c" then
    self:copy_report()
  end
end

-- Pointeurs ---------------------------------------------------------------

function DeviceTest:pointer_pressed(id, x, y)
  if widgets.dispatch(self.buttons, "pointer_pressed", id, x, y) then
    return
  end
  if not self.pointers[id] then
    self.pointer_count = self.pointer_count + 1
    self.max_pointers = math.max(self.max_pointers, self.pointer_count)
    self.pointers[id] = { x = x, y = y, number = self.next_number }
    self.next_number = self.next_number + 1
  end
end

function DeviceTest:pointer_moved(id, x, y)
  if widgets.dispatch(self.buttons, "pointer_moved", id, x, y) then
    return
  end
  local p = self.pointers[id]
  if p then
    p.x, p.y = x, y
  end
end

function DeviceTest:pointer_released(id, x, y)
  if widgets.dispatch(self.buttons, "pointer_released", id, x, y) then
    return
  end
  if self.pointers[id] then
    self.pointers[id] = nil
    self.pointer_count = self.pointer_count - 1
  end
end

function DeviceTest:pointer_cancel_all()
  widgets.cancel_all(self.buttons)
  for id in pairs(self.pointers) do
    self.pointers[id] = nil
  end
  self.pointer_count = 0
end

-- Rapport -----------------------------------------------------------------

function DeviceTest:build_report()
  local lines = {}
  local function add(fmt, ...)
    lines[#lines + 1] = string.format(fmt, ...)
  end
  local major, minor, revision, codename = love.getVersion()
  local r_name, r_version, r_vendor, r_device = love.graphics.getRendererInfo()
  local desktop_w, desktop_h = love.window.getDesktopDimensions()
  local s = display.safe
  local sl = display.safe_logical

  add("L'Aventurier %s - rapport appareil", game_cfg.version)
  add("OS : %s | LOVE %d.%d.%d (%s)", love.system.getOS(), major, minor, revision, codename)
  if major ~= 11 or minor ~= 5 then
    add("ATTENTION : version de LOVE differente de la cible 11.5")
  end
  add("Rendu : %s %s | %s | %s", r_name, r_version, r_vendor, r_device)
  add("Pixels : %dx%d | Unites : %dx%d | pixels/unite : %.3f",
    display.pixel_w, display.pixel_h, display.units_w, display.units_h, display.pixels_per_unit)
  add("window.getDPIScale : %.3f | Bureau : %dx%d | Orientation : %s | Rotations : %d",
    display.window_dpi_scale, desktop_w, desktop_h, tostring(love.window.getDisplayOrientation()),
    display.rotation_count)
  add("Zone sure (unites) : x=%d y=%d w=%d h=%d", s.x, s.y, s.w, s.h)
  add("Zone sure (logique) : x=%d y=%d w=%d h=%d", sl.x, sl.y, sl.w, sl.h)
  add("Monde : x%d | vue logique %dx%d (%.1f x %.1f tuiles) | decalage %d,%d px",
    display.scale, display.logical_w, display.logical_h,
    display.logical_w / TILE, display.logical_h / TILE, display.offset_x_px, display.offset_y_px)
  add("Estimation provisoire : %.2f unites/mm (~%.0f dpi)", display.units_per_mm, display.estimated_dpi)
  add("FPS : %d | Doigts max : %d | Suspensions : %d (derniere %.1f s) | Memoire faible : %d",
    love.timer.getFPS(), self.max_pointers, lifecycle.suspend_count,
    lifecycle.last_suspend_duration, lifecycle.low_memory_count)
  add("Evenements systeme : focus -%d/+%d | visible -%d/+%d | lance depuis %.0f s",
    lifecycle.focus_lost, lifecycle.focus_gained, lifecycle.hidden, lifecycle.shown, love.timer.getTime())
  add("Interruptions par saut de temps : %d (derniere %.1f s) | intervalle max : %.2f s | images : %d | jeu lance depuis %.0f s",
    lifecycle.gap_count, lifecycle.last_gap, timing.max_raw_dt, timing.frames, love.timer.getTime() - self.started_at)
  return table.concat(lines, "\n")
end

function DeviceTest:copy_report()
  local report = self:build_report()
  love.system.setClipboardText(report)
  local ok = love.filesystem.write("device_report.txt", report)
  log.info("Rapport copié dans le presse-papiers%s", ok and " et écrit dans device_report.txt" or "")
  self.toast = "Rapport copié dans le presse-papiers"
  self.toast_time = 2.5
end

-- Dessin ------------------------------------------------------------------

function DeviceTest:draw_world()
  local lw, lh = display.logical_w, display.logical_h

  -- Damier de tuiles 16×16
  for ty = 0, math.ceil(lh / TILE) - 1 do
    for tx = 0, math.ceil(lw / TILE) - 1 do
      if (tx + ty) % 2 == 0 then
        love.graphics.setColor(0.30, 0.26, 0.20, 1)
      else
        love.graphics.setColor(0.36, 0.31, 0.24, 1)
      end
      love.graphics.rectangle("fill", tx * TILE, ty * TILE, TILE, TILE)
    end
  end

  -- Motif de pixels alternés : doit rester parfaitement uniforme (aucun moiré)
  local zone = display.safe_logical
  -- placé en bas à gauche de la zone sûre (le haut est occupé par le panneau de mesures)
  local px0, py0 = zone.x + 4, zone.y + zone.h - 20
  love.graphics.setColor(0.10, 0.08, 0.06, 1)
  love.graphics.rectangle("fill", px0, py0, 16, 16)
  love.graphics.setColor(1, 1, 1, 1)
  for y = 0, 15 do
    for x = 0, 15 do
      if (x + y) % 2 == 0 then
        love.graphics.rectangle("fill", px0 + x, py0 + y, 1, 1)
      end
    end
  end

  -- Bord de la vue logique (rouge) et zone sûre (vert)
  love.graphics.setLineWidth(1)
  love.graphics.setColor(0.9, 0.2, 0.2, 1)
  love.graphics.rectangle("line", 0.5, 0.5, lw - 1, lh - 1)
  love.graphics.setColor(0.3, 0.9, 0.4, 1)
  love.graphics.rectangle("line", zone.x + 0.5, zone.y + 0.5, zone.w - 1, zone.h - 1)

  -- Personnage placeholder 16×24, position arrondie au pixel logique
  local a = clock.alpha
  local hx = math.floor(self.prev_x + (self.hero_x - self.prev_x) * a + 0.5)
  local hy = math.floor(self.prev_y + (self.hero_y - self.prev_y) * a + 0.5)
  love.graphics.setColor(0, 0, 0, 0.35)
  love.graphics.ellipse("fill", hx + 8, hy + 23, 6, 2)          -- ombre
  love.graphics.setColor(0.35, 0.45, 0.30, 1)
  love.graphics.rectangle("fill", hx + 4, hy + 12, 8, 10)       -- corps
  love.graphics.setColor(0.85, 0.20, 0.15, 1)
  love.graphics.rectangle("fill", hx + 4, hy + 11, 8, 2)        -- foulard (couleur signature)
  love.graphics.setColor(0.90, 0.70, 0.55, 1)
  love.graphics.rectangle("fill", hx + 5, hy + 5, 6, 6)         -- visage
  love.graphics.setColor(0.45, 0.30, 0.15, 1)
  love.graphics.rectangle("fill", hx + 2, hy + 3, 12, 3)        -- bord du chapeau
  love.graphics.rectangle("fill", hx + 5, hy, 6, 4)             -- calotte
end

function DeviceTest:draw_ui()
  love.graphics.push("all")
  love.graphics.origin()

  local safe = display.safe
  local pad = math.floor(display.mm(2))

  -- Mesures
  local font = text.get("small")
  love.graphics.setFont(font)
  -- Rapport recalculé 4 fois par seconde, y compris pendant la pause
  -- (la scène n'est alors plus mise à jour, mais elle est toujours dessinée).
  local now = love.timer.getTime()
  if now >= self.report_timer then
    self.report_timer = now + 0.25
    self.report_text = self:build_report()
  end
  local report = self.report_text
  local _, wrapped = font:getWrap(report, safe.w * 0.62)
  local panel_w = math.floor(safe.w * 0.62) + pad * 2
  local panel_h = #wrapped * font:getHeight() + pad * 2
  local x, y = math.floor(safe.x + pad), math.floor(safe.y + pad)
  love.graphics.setColor(0, 0, 0, 0.6)
  love.graphics.rectangle("fill", x, y, panel_w, panel_h)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.printf(report, x + pad, y + pad, math.floor(safe.w * 0.62))

  -- Journal : derniers événements (diagnostic du cycle de vie), colonne de droite
  local jx = x + panel_w + pad
  local jw = math.floor(safe.x + safe.w - pad - jx)
  local jtop = math.floor(safe.y + display.mm(16))   -- sous l'overlay de débogage
  local jbottom = math.floor(safe.y + safe.h - display.mm(19)) -- au-dessus des boutons
  if jw > display.mm(20) and jbottom > jtop then
    local lines = log.lines
    local text_w = jw - pad * 2
    local entries, used = {}, 0
    for i = #lines, math.max(1, #lines - 7), -1 do
      local _, wrapped_lines = font:getWrap(lines[i], text_w)
      local h = #wrapped_lines * font:getHeight()
      if used + h > jbottom - jtop - pad * 2 then break end
      table.insert(entries, 1, lines[i])
      used = used + h
    end
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", jx, jtop, jw, used + pad * 2)
    love.graphics.setColor(0.7, 0.9, 1, 1)
    local cy = jtop + pad
    for _, line in ipairs(entries) do
      local _, wrapped_lines = font:getWrap(line, text_w)
      love.graphics.printf(line, jx + pad, cy, text_w)
      cy = cy + #wrapped_lines * font:getHeight()
    end
  end

  -- Marqueurs tactiles : chaque cercle doit rester sous le doigt correspondant
  local radius = display.mm(7)
  local label_font = text.get("normal")
  love.graphics.setFont(label_font)
  love.graphics.setLineWidth(3)
  for _, p in pairs(self.pointers) do -- ordre sans importance pour l'affichage
    love.graphics.setColor(1, 0.85, 0.2, 0.35)
    love.graphics.circle("fill", p.x, p.y, radius)
    love.graphics.setColor(1, 0.85, 0.2, 1)
    love.graphics.circle("line", p.x, p.y, radius)
    love.graphics.line(p.x - radius * 1.4, p.y, p.x + radius * 1.4, p.y)
    love.graphics.line(p.x, p.y - radius * 1.4, p.x, p.y + radius * 1.4)
    love.graphics.print("#" .. p.number, math.floor(p.x + radius), math.floor(p.y - radius - label_font:getHeight()))
  end

  -- Boutons
  local button_font = text.get("normal")
  for _, button in ipairs(self.buttons) do
    button:draw(button_font)
  end

  -- Message temporaire
  if self.toast then
    local tf = text.get("normal")
    love.graphics.setFont(tf)
    local tw = tf:getWidth(self.toast) + pad * 4
    local tx = math.floor(safe.x + (safe.w - tw) / 2)
    local ty = math.floor(safe.y + safe.h / 2)
    love.graphics.setColor(0, 0, 0, 0.8)
    love.graphics.rectangle("fill", tx, ty, tw, tf:getHeight() + pad * 2)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.print(self.toast, tx + pad * 2, ty + pad)
  end

  love.graphics.pop()
end

function DeviceTest:draw()
  display.begin_world()
  self:draw_world()
  display.end_world()
  self:draw_ui()
end

return DeviceTest

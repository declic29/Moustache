-- src/platform/display.lua — Mise à l'échelle pixel art, vue logique, zone sûre, densité.
--
-- Trois systèmes de coordonnées :
--   pixels  : pixels physiques de l'écran (getPixelDimensions)
--   unités  : unités LÖVE adaptées au DPI (getDimensions, souris, safe area, interface)
--   logique : pixels du monde pixel art, avant agrandissement entier (canvas du monde)
--
-- Méthode « échelle entière, vue variable » (ART_DIRECTION.md §4.1) :
--   échelle = max(1, floor(hauteur_px / target_logical_height))
--   vue logique = taille en pixels / échelle (largeur bornée par max_logical_width)
local cfg = require("data.display")
local log = require("src.core.log")

local display = {
  pixel_w = 0, pixel_h = 0,       -- pixels physiques
  units_w = 0, units_h = 0,       -- unités LÖVE
  pixels_per_unit = 1,            -- love.graphics.getDPIScale()
  window_dpi_scale = 1,           -- love.window.getDPIScale() (densité de l'écran)
  scale = 1,                      -- facteur entier monde → pixels
  logical_w = 0, logical_h = 0,   -- taille du canvas du monde
  offset_x_px = 0, offset_y_px = 0,
  safe = { x = 0, y = 0, w = 0, h = 0 },          -- zone sûre en unités
  safe_logical = { x = 0, y = 0, w = 0, h = 0 },  -- zone sûre en pixels logiques
  rotation_count = 0,             -- rotations signalées (love.displayrotated)
  units_per_mm = 1,               -- estimation provisoire (à calibrer, test T02)
  estimated_dpi = 96,
  canvas = nil,
}

local function compute_units_per_mm(ppu, window_dpi_scale)
  local os_name = love.system.getOS()
  local baseline = cfg.baseline_dpi[os_name] or cfg.default_baseline_dpi
  -- Pixels physiques par pouce (estimation), puis conversion en unités.
  local pixels_per_inch = baseline * window_dpi_scale
  return pixels_per_inch / 25.4 / ppu, pixels_per_inch
end

function display.refresh()
  local pw, ph = love.graphics.getPixelDimensions()
  local uw, uh = love.graphics.getDimensions()
  local ppu = love.graphics.getDPIScale()

  display.pixel_w, display.pixel_h = pw, ph
  display.units_w, display.units_h = uw, uh
  display.pixels_per_unit = ppu
  display.window_dpi_scale = love.window.getDPIScale()

  local scale = math.max(1, math.floor(ph / cfg.target_logical_height))
  local lw = math.ceil(pw / scale)
  local lh = math.ceil(ph / scale)
  if lw > cfg.max_logical_width then
    lw = cfg.max_logical_width
  end
  display.scale = scale
  -- Centrage : bandes latérales si la largeur est bornée ; sinon, rognage < 1 pixel logique.
  display.offset_x_px = math.floor((pw - lw * scale) / 2)
  display.offset_y_px = math.floor((ph - lh * scale) / 2)

  if not display.canvas or display.logical_w ~= lw or display.logical_h ~= lh then
    if display.canvas then
      display.canvas:release()
    end
    display.canvas = love.graphics.newCanvas(lw, lh, { dpiscale = 1 })
    display.canvas:setFilter("nearest", "nearest")
  end
  display.logical_w, display.logical_h = lw, lh

  -- Zone sûre (unités LÖVE, adaptées au DPI d'après la documentation de getSafeArea).
  local sx, sy, sw, sh = love.window.getSafeArea()
  local safe = display.safe
  safe.x, safe.y, safe.w, safe.h = sx, sy, sw, sh

  local lx1, ly1 = display.units_to_logical(sx, sy)
  local lx2, ly2 = display.units_to_logical(sx + sw, sy + sh)
  local sl = display.safe_logical
  sl.x = math.max(0, math.ceil(lx1))
  sl.y = math.max(0, math.ceil(ly1))
  sl.w = math.min(lw, math.floor(lx2)) - sl.x
  sl.h = math.min(lh, math.floor(ly2)) - sl.y

  display.units_per_mm, display.estimated_dpi = compute_units_per_mm(ppu, display.window_dpi_scale)

  log.info("Affichage : %dx%d px, %dx%d unités, ppu=%.3f, échelle x%d, vue logique %dx%d",
    pw, ph, uw, uh, ppu, scale, lw, lh)
end

function display.init()
  display.refresh()
end

-- Vrai si la zone sûre signalée par le système a changé depuis le dernier refresh.
-- Une rotation de 180° (paysage ↔ paysage inversé) ne change pas la taille de la fenêtre
-- mais déplace l'encoche : il faut donc relire la zone sûre (MOBILE_CONTROLS.md §6).
function display.safe_area_changed()
  local sx, sy, sw, sh = love.window.getSafeArea()
  local safe = display.safe
  return sx ~= safe.x or sy ~= safe.y or sw ~= safe.w or sh ~= safe.h
end

-- Échelle de l'affichage tête haute (20/12/2026) : les tailles en mm donnent un bandeau énorme sur
-- un téléphone en paysage (~60 mm de haut) ; on le réduit d'après la hauteur physique de la zone
-- sûre. 1 sur ordinateur et tablette. Les commandes tactiles gardent leur taille (doigt).
function display.ui_scale()
  local h_mm = display.safe.h / math.max(1e-6, display.units_per_mm)
  return math.max(0.55, math.min(1, h_mm / 115))
end

-- Conversion unités LÖVE (souris, toucher, interface) → pixels logiques du monde.
function display.units_to_logical(x, y)
  local px = x * display.pixels_per_unit
  local py = y * display.pixels_per_unit
  return (px - display.offset_x_px) / display.scale, (py - display.offset_y_px) / display.scale
end

-- Conversion pixels logiques → unités LÖVE.
function display.logical_to_units(x, y)
  local px = x * display.scale + display.offset_x_px
  local py = y * display.scale + display.offset_y_px
  return px / display.pixels_per_unit, py / display.pixels_per_unit
end

function display.mm(mm)
  return mm * display.units_per_mm
end

-- Début du dessin du monde : tout ce qui suit est en pixels logiques.
function display.begin_world()
  love.graphics.push("all")
  love.graphics.setCanvas(display.canvas)
  love.graphics.origin()
  love.graphics.clear(0, 0, 0, 1)
end

-- Fin du dessin du monde : le canvas est agrandi d'un facteur entier à l'écran.
-- zoom (facultatif, 20/12/2026) : { z = facteur, cx, cy = point du canvas suivi, center = 0..1 : ce point
-- glisse de sa place vers le centre de l'écran }
function display.end_world(zoom)
  love.graphics.setCanvas()
  love.graphics.pop()

  love.graphics.push("all")
  love.graphics.origin()
  love.graphics.clear(0, 0, 0, 1)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.setBlendMode("alpha", "premultiplied")
  local ppu = display.pixels_per_unit
  local s = display.scale / ppu
  local ox, oy = display.offset_x_px / ppu, display.offset_y_px / ppu
  if zoom and zoom.z and zoom.z ~= 1 then
    -- le point (cx, cy) du canvas garde sa place à l'écran ; tout grossit autour (gros pixels)
    local px, py = ox + zoom.cx * s, oy + zoom.cy * s
    local c = zoom.center or 0
    local uw, uh = love.graphics.getDimensions()
    px, py = px + (uw / 2 - px) * c, py + (uh / 2 - py) * c
    love.graphics.draw(display.canvas, px - zoom.cx * s * zoom.z, py - zoom.cy * s * zoom.z, 0, s * zoom.z, s * zoom.z)
  else
    love.graphics.draw(display.canvas, ox, oy, 0, s, s)
  end
  love.graphics.pop()
end

return display

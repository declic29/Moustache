-- src/scenes/temple_viewer.lua — Visualiseur de temples (Mission 03, outil de mise au point).
-- Affiche le plan d'un temple généré, ses statistiques et son empreinte ; permet de changer de seed
-- et de difficulté, puis d'explorer le temple avec le personnage.
-- Clavier : ←/→ seed, ↑/↓ difficulté, R seed aléatoire, Entrée explorer, Échap pause.
local display = require("src.platform.display")
local scenes = require("src.core.scene_manager")
local log = require("src.core.log")
local text = require("src.ui.text")
local widgets = require("src.ui.widgets")
local generator = require("src.gen.generator")
local grid = require("src.gen.grid")

local TempleViewer = {}
TempleViewer.__index = TempleViewer

local TILE_COLORS = {
  [grid.FLOOR] = { 0.30, 0.32, 0.25 },
  [grid.WALL] = { 0.10, 0.09, 0.08 },
  [grid.DOOR] = { 0.75, 0.50, 0.20 },
  [grid.SECRET] = { 0.55, 0.20, 0.55 },
  [grid.EXIT] = { 0.30, 0.90, 0.35 },
  [grid.ENTRANCE] = { 0.35, 0.60, 1.00 },
  [grid.CHASM] = { 0.02, 0.02, 0.03 },
  [grid.BRIDGE] = { 0.60, 0.40, 0.20 },
  [grid.WATER] = { 0.15, 0.55, 0.85 },
}

-- Dernier temple affiché : conservé pour revenir au même endroit après l'exploration
local last_seed, last_difficulty = 12345, 3

function TempleViewer.new()
  local self = setmetatable({}, TempleViewer)
  self.pausable = true
  self.seed, self.difficulty = last_seed, last_difficulty
  self.buttons = {
    widgets.button({ label = "Seed −", on_press = function() self:set(self.seed - 1, self.difficulty) end }),
    widgets.button({ label = "Seed +", on_press = function() self:set(self.seed + 1, self.difficulty) end }),
    widgets.button({ label = "Aléatoire", on_press = function() self:random() end }),
    widgets.button({ label = "Difficulté −", on_press = function() self:set(self.seed, self.difficulty - 1) end }),
    widgets.button({ label = "Difficulté +", on_press = function() self:set(self.seed, self.difficulty + 1) end }),
    widgets.button({ label = "Explorer", on_press = function() self:explore() end }),
  }
  self:generate()
  self:layout()
  return self
end

function TempleViewer:set(seed, difficulty)
  self.seed = math.max(0, seed)
  self.difficulty = math.max(1, math.min(5, difficulty))
  self:generate()
end

function TempleViewer:random()
  self:set(love.math.random(0, 2147483646), self.difficulty) -- le choix de la seed peut être aléatoire
end

function TempleViewer:generate()
  last_seed, last_difficulty = self.seed, self.difficulty
  local t0 = love.timer.getTime()
  local t, reasons = generator.generate(self.seed, self.difficulty)
  self.gen_ms = (love.timer.getTime() - t0) * 1000
  self.temple, self.reasons = t, reasons
  if t then
    self.fingerprint = generator.fingerprint(t)
    log.info("Temple seed %d diff %d : %.1f ms, essai %d, empreinte %d",
      self.seed, self.difficulty, self.gen_ms, t.attempt + 1, self.fingerprint)
  else
    log.warn("Temple seed %d diff %d : échec (%s)", self.seed, self.difficulty, reasons[#reasons] or "?")
  end
  self:build_canvas()
end

-- Plan du temple : 1 pixel par case, agrandi au dessin (aucun coût par image)
function TempleViewer:build_canvas()
  if self.canvas then self.canvas:release(); self.canvas = nil end
  local t = self.temple
  if not t then return end
  local data = love.image.newImageData(t.size, t.size)
  for y = 0, t.size - 1 do
    for x = 0, t.size - 1 do
      local c = TILE_COLORS[t.tiles[y * t.size + x + 1]]
      data:setPixel(x, y, c[1], c[2], c[3], 1)
    end
  end
  self.canvas = love.graphics.newImage(data)
  self.canvas:setFilter("nearest", "nearest")
  data:release()
end

function TempleViewer:explore()
  if not self.temple then return end
  scenes.push(require("src.scenes.movement_test").new({
    temple = self.temple,
    exit_label = "Retour aux temples",
    on_exit = function() scenes.pop() end,
  }))
end

function TempleViewer:layout()
  local safe = display.safe
  local pad = math.floor(display.mm(3))
  local h = math.floor(display.mm(10))
  local gap = math.floor(display.mm(2))
  -- Plan carré à gauche, panneau et boutons à droite
  self.map_size = math.floor(math.min(safe.h - pad * 2, safe.w * 0.55))
  self.map_x = math.floor(safe.x + pad)
  self.map_y = math.floor(safe.y + (safe.h - self.map_size) / 2)
  local px = self.map_x + self.map_size + pad
  local pw = math.floor(safe.x + safe.w - pad - px)
  self.panel_x, self.panel_w = px, pw
  local bw = math.floor((pw - gap) / 2)
  local rows = math.ceil(#self.buttons / 2)
  local by = math.floor(safe.y + safe.h - pad - rows * h - (rows - 1) * gap)
  for i, b in ipairs(self.buttons) do
    local col = (i - 1) % 2
    local row = math.floor((i - 1) / 2)
    b:set_rect(px + col * (bw + gap), by + row * (h + gap), bw, h)
  end
  self.panel_bottom = by - gap
end

function TempleViewer:display_changed() self:layout() end

function TempleViewer:keypressed(key)
  if key == "left" then self:set(self.seed - 1, self.difficulty)
  elseif key == "right" then self:set(self.seed + 1, self.difficulty)
  elseif key == "up" then self:set(self.seed, self.difficulty + 1)
  elseif key == "down" then self:set(self.seed, self.difficulty - 1)
  elseif key == "r" then self:random()
  elseif key == "return" or key == "kpenter" then self:explore()
  elseif key == "escape" then
    scenes.push(require("src.scenes.pause").new({
      { label = "Titre", on_press = function()
        scenes.switch(require("src.scenes.title").new())
      end },
      { label = "Test appareil", on_press = function()
        scenes.switch(require("src.scenes.device_test").new())
      end },
    }))
  end
end

function TempleViewer:pointer_pressed(id, x, y) widgets.dispatch(self.buttons, "pointer_pressed", id, x, y) end
function TempleViewer:pointer_moved(id, x, y) widgets.dispatch(self.buttons, "pointer_moved", id, x, y) end
function TempleViewer:pointer_released(id, x, y) widgets.dispatch(self.buttons, "pointer_released", id, x, y) end
function TempleViewer:pointer_cancel_all() widgets.cancel_all(self.buttons) end

function TempleViewer:info_text()
  local t = self.temple
  if not t then
    return string.format("Seed %d — difficulté %d\nÉCHEC de la génération\n%s",
      self.seed, self.difficulty, self.reasons[#self.reasons] or "")
  end
  local plan = t.collapse_plan
  local entrance_blocked = false
  for _, ev in ipairs(plan.events) do
    if ev.kind == "entrance" then entrance_blocked = true end
  end
  return string.format(
    "Seed %d — difficulté %d\nTaille %d×%d — %d salles\nSorties %d — verrous %d — secrets %d\n" ..
    "Pièces %d — coffres %d — reliques %d\nPièges %d — créatures %d\n" ..
    "Évasion : %d s (trajet min %.0f s)\nÉboulements %d%s\nGénéré en %.1f ms (essai %d)\nEmpreinte %d",
    self.seed, self.difficulty, t.size, t.size, #t.rooms,
    #t.exits, #t.locks, #t.secrets,
    #t.gold, #t.chests, #t.relics, #t.traps, #t.creatures,
    plan.countdown, plan.min_escape_time, #plan.events, entrance_blocked and " (entrée bouchée)" or "",
    self.gen_ms, t.attempt + 1, self.fingerprint)
end

function TempleViewer:draw()
  local lg = love.graphics
  lg.push("all")
  lg.origin()
  lg.clear(0.05, 0.05, 0.05, 1)

  local t = self.temple
  if t and self.canvas then
    local scale = self.map_size / t.size
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.canvas, self.map_x, self.map_y, 0, scale, scale)
    -- Marqueurs principaux
    local function dot(tx, ty, r, g, b, size)
      lg.setColor(r, g, b, 1)
      local s = math.max(2, scale * (size or 1))
      lg.rectangle("fill", self.map_x + (tx + 0.5) * scale - s / 2, self.map_y + (ty + 0.5) * scale - s / 2, s, s)
    end
    for _, g in ipairs(t.gold) do dot(g.tx, g.ty, 0.95, 0.80, 0.20, 0.5) end
    for _, e in ipairs(t.traps) do dot(e.tx, e.ty, 0.95, 0.25, 0.20, 0.8) end
    for _, e in ipairs(t.creatures) do dot(e.tx, e.ty, 0.85, 0.40, 0.95, 0.8) end
    for _, c in ipairs(t.chests) do dot(c.tx, c.ty, c.content == "relic" and 0.4 or 0.7, 0.9, 1.0, 1) end
    for _, l in ipairs(t.locks) do dot(l.tx, l.ty, 1, 1, 1, 1) end
    for _, ev in ipairs(t.collapse_plan.events) do
      for _, tile in ipairs(ev.tiles) do dot(tile[1], tile[2], 1, 0.55, 0.1, 1) end
    end
    dot(t.treasure.tx, t.treasure.ty, 0.2, 1, 0.9, 2)
  end

  -- Panneau d'informations
  local font = text.get("small")
  lg.setFont(font)
  lg.setColor(1, 1, 1, 1)
  local safe = display.safe
  lg.printf(self:info_text(), self.panel_x, math.floor(safe.y + display.mm(3)), self.panel_w)
  local legend = "Légende : vert sortie, bleu entrée, orange porte, violet mur secret, blanc levier/clé, " ..
    "cyan trésor, rouge piège, mauve créature, orange vif éboulement"
  local _, lines = font:getWrap(legend, self.panel_w)
  lg.setColor(0.7, 0.7, 0.7, 1)
  lg.printf(legend, self.panel_x, self.panel_bottom - #lines * font:getHeight(), self.panel_w)

  local bf = text.get("normal")
  for _, b in ipairs(self.buttons) do b:draw(bf) end
  lg.pop()
end

return TempleViewer

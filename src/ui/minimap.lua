-- src/ui/minimap.lua — Mini-carte avec brouillard (Mission 06).
-- Seules les cases explorées sont dessinées. Une image d'un pixel par case est reconstruite quand
-- l'exploration ou la carte change (au plus 5 fois par seconde), puis agrandie sans lissage.
-- Petite en haut à droite ; agrandie au centre par un appui dessus ou la touche M.
local display = require("src.platform.display")
local GridMap = require("src.game.grid_map")
local cfg = require("data.interactions").minimap
local pcfg = require("data.dangers").portraits

local Minimap = {}
Minimap.__index = Minimap

local COLORS = {
  floor = { 0.78, 0.72, 0.52 },
  wall = { 0.22, 0.30, 0.16 },
  door = { 0.85, 0.45, 0.15 },
  door_open = { 0.62, 0.48, 0.30 },
  exit = { 0.35, 0.95, 0.45 },
  entrance = { 0.45, 0.70, 1.0 },
  chasm = { 0.05, 0.05, 0.06 },
  bridge = { 0.66, 0.44, 0.22 },
  water = { 0.25, 0.62, 0.90 },
}

function Minimap.new(map, temple, state)
  local self = setmetatable({}, Minimap)
  self.map, self.temple, self.state = map, temple, state
  self.data = love.image.newImageData(map.w, map.h)
  self.image = love.graphics.newImage(self.data)
  self.image:setFilter("nearest", "nearest")
  self.dirty = true
  self.cooldown = 0
  self.large = false
  self.rect = { x = 0, y = 0, w = 0, h = 0 }
  return self
end

function Minimap:mark_dirty() self.dirty = true end
function Minimap:toggle() self.large = not self.large end

function Minimap:update(dt, explored)
  self.cooldown = self.cooldown - dt
  if self.dirty and self.cooldown <= 0 then
    self:rebuild(explored)
    self.dirty, self.cooldown = false, 0.2
  end
end

function Minimap:rebuild(explored)
  local map, data = self.map, self.data
  local w = map.w
  local exit_known = {}
  if self.state then
    for i, ex in ipairs(self.temple.exits) do
      if self.state.exits_discovered[i] then exit_known[ex.ty * w + ex.tx + 1] = true end
    end
  end
  for ty = 0, map.h - 1 do
    for tx = 0, w - 1 do
      local i = ty * w + tx + 1
      if explored[i] then
        local code = map:get(tx, ty)
        local c
        if code == GridMap.WALL or code == GridMap.SECRET or code == GridMap.RUBBLE then c = COLORS.wall
        elseif code == GridMap.DOOR or code == GridMap.SPIKES then c = COLORS.door
        elseif code == GridMap.DOOR_OPEN or code == GridMap.SPIKES_DOWN then c = COLORS.door_open
        elseif code == GridMap.ENTRANCE then c = COLORS.entrance
        elseif code == GridMap.CHASM then c = COLORS.chasm
        elseif code == GridMap.BRIDGE then c = COLORS.bridge
        elseif code == GridMap.WATER then c = COLORS.water
        elseif code == GridMap.EXIT then c = exit_known[i] and COLORS.exit or COLORS.floor
        else c = COLORS.floor end
        data:setPixel(tx, ty, c[1], c[2], c[3], 1)
      else
        data:setPixel(tx, ty, 0, 0, 0, 0)
      end
    end
  end
  self.image:replacePixels(data)
end

-- Rectangle à l'écran (unités d'affichage) selon le mode
function Minimap:layout(controls)
  local safe, mm, map = display.safe, display.mm, self.map
  local k
  if self.large then
    k = math.max(1, math.floor(math.min(safe.h * cfg.large_fraction, safe.w * 0.7) / map.h))
  else
    local v = mm(cfg.size_mm) * display.ui_scale() / map.w -- réduite sur téléphone (échelle libre)
    k = display.ui_scale() < 1 and math.max(1, v) or math.max(2, math.floor(v))
  end
  local w, h = k * map.w, k * map.h
  local x, y
  if self.large then
    x, y = math.floor(safe.x + (safe.w - w) / 2), math.floor(safe.y + (safe.h - h) / 2)
  elseif controls and controls.visible and controls.pause and controls.pause.radius > 0 then
    -- écran tactile (20/12/2026) : sous le bouton pause, contre le bord droit, loin des boutons du bas
    local p = controls.pause
    x, y = math.floor(p.x + (p.hw or p.radius) - w), math.floor(p.y + (p.hh or p.radius) + mm(2))
  else
    -- à gauche du bouton pause, sous l'overlay de débogage
    local p = controls and controls.pause
    -- (même place qu'avant le bouton pause en gélule du 21/12/2026 : bord droit du bouton − 2 rayons)
    local right = p and p.radius > 0 and (p.x + (p.hw or p.radius) - 2 * p.radius - mm(3)) or (safe.x + safe.w - mm(5))
    x, y = math.floor(right - w), math.floor(safe.y + mm(19))
  end
  self.rect.x, self.rect.y, self.rect.w, self.rect.h, self.k = x, y, w, h, k
  return self.rect
end

function Minimap:contains(px, py)
  local r = self.rect
  return px >= r.x and py >= r.y and px < r.x + r.w and py < r.y + r.h
end

-- Tête du chat (planche des portraits, data/dangers.lua) : chargée une fois
function Minimap:head()
  if self.head_image == nil then
    self.head_image = false
    if love.filesystem.getInfo(pcfg.image, "file") then
      self.head_image = love.graphics.newImage(pcfg.image)
      self.head_image:setFilter("nearest", "nearest")
      local idx = 1
      for i, name in ipairs(pcfg.order) do if name == "neutral" then idx = i end end
      self.head_quad = love.graphics.newQuad((idx - 1) * pcfg.size, 0, pcfg.size, pcfg.size, self.head_image:getDimensions())
    end
  end
  return self.head_image or nil, self.head_quad
end

-- player_x, player_y : position du joueur en pixels du monde
function Minimap:draw(controls, player_x, player_y)
  local r = self:layout(controls)
  local k, ts = self.k, self.map.tile_size
  local lg = love.graphics
  lg.push("all")
  lg.origin()
  local pad = math.max(2, math.floor(k / 2))
  lg.setColor(0.05, 0.04, 0.03, self.large and 0.85 or 0.6)
  lg.rectangle("fill", r.x - pad, r.y - pad, r.w + pad * 2, r.h + pad * 2)
  lg.setColor(0.95, 0.80, 0.45, 0.8)
  lg.setLineWidth(1)
  lg.rectangle("line", r.x - pad + 0.5, r.y - pad + 0.5, r.w + pad * 2 - 1, r.h + pad * 2 - 1)
  lg.setColor(1, 1, 1, 1)
  lg.draw(self.image, r.x, r.y, 0, k, k)
  -- Joueur : la tête du chat (06/12/2026), qui suit sa position en temps réel ; point rouge si la
  -- planche des portraits manque
  local px, py = r.x + player_x / ts * k, r.y + player_y / ts * k
  local head, quad = self:head()
  if head then
    local size = math.max(10, math.floor(display.mm(self.large and 7 or 5) * (self.large and 1 or display.ui_scale())))
    local s = size / pcfg.size
    lg.setColor(0, 0, 0, 0.5)
    lg.circle("fill", math.floor(px), math.floor(py + size * 0.08), size * 0.42)
    lg.setColor(1, 1, 1, 1)
    lg.draw(head, quad, math.floor(px - size / 2), math.floor(py - size / 2), 0, s, s)
  elseif math.floor(love.timer.getTime() * 3) % 3 ~= 0 then
    lg.setColor(1, 0.25, 0.2, 1)
    local dot = math.max(2, k * 1.2)
    lg.rectangle("fill", math.floor(px - dot / 2), math.floor(py - dot / 2), dot, dot)
  end
  lg.pop()
end

function Minimap:release()
  self.image:release()
  self.data:release()
end

return Minimap

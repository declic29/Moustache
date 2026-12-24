-- src/game/player.lua — Joueur : déplacement libre, accélération progressive, collisions, 8 directions.
-- Lua pur : aucune dépendance à love.* (CLAUDE.md §4).
local cfg = require("data.player")
local collision = require("src.game.collision")

local Player = {}
Player.__index = Player

-- Directions (y vers le bas) : 1=E 2=SE 3=S 4=SO 5=O 6=NO 7=N 8=NE
Player.DIRECTION_NAMES = { "E", "SE", "S", "SO", "O", "NO", "N", "NE" }

local SECTOR = math.pi / 4

function Player.new(x, y)
  local self = setmetatable({}, Player)
  self.x, self.y = x, y            -- centre de la boîte de collision (pieds), px logiques
  self.prev_x, self.prev_y = x, y  -- position au pas précédent (interpolation du rendu)
  self.vx, self.vy = 0, 0
  self.hw, self.hh = cfg.hitbox_w / 2, cfg.hitbox_h / 2
  self.facing = 3                  -- vers le bas
  self.distance = 0                -- distance parcourue (animation de marche)
  self.blocked_x, self.blocked_y = false, false
  self.jump_time = 0               -- temps restant du saut de joie (s)
  return self
end

-- Saut de joie (clé ancienne, artefact). Sans effet si un saut est déjà en cours.
function Player:celebrate()
  if self.jump_time <= 0 then
    self.jump_time = cfg.celebrate_duration
  end
end

-- Avancement du saut entre 0 et 1 (0 si aucun saut)
function Player:jump_progress()
  if self.jump_time <= 0 then return 0 end
  return 1 - self.jump_time / cfg.celebrate_duration
end

local function approach(vx, vy, tx, ty, max_delta)
  local dx, dy = tx - vx, ty - vy
  local len = math.sqrt(dx * dx + dy * dy)
  if len <= max_delta or len == 0 then
    return tx, ty
  end
  return vx + dx / len * max_delta, vy + dy / len * max_delta
end

function Player:update_facing(ix, iy)
  local amount = math.sqrt(ix * ix + iy * iy)
  if amount < cfg.facing_threshold then
    return
  end
  local angle = math.atan2(iy, ix) -- 0 = Est, positif vers le bas
  -- Hystérésis : on garde la direction courante tant que l'angle reste proche de son secteur
  local current = (self.facing - 1) * SECTOR
  local diff = math.abs((angle - current + math.pi) % (2 * math.pi) - math.pi)
  if diff <= SECTOR / 2 + math.rad(cfg.facing_hysteresis_deg) then
    return
  end
  local sector = math.floor(angle / SECTOR + 0.5) % 8
  self.facing = sector + 1
end

-- ix, iy : entrée (norme ≤ 1) ; step : durée du pas (s) ; map : GridMap
function Player:update(step, ix, iy, map)
  self.prev_x, self.prev_y = self.x, self.y

  if self.jump_time > 0 then
    self.jump_time = math.max(0, self.jump_time - step)
    if cfg.celebrate_locks_movement then ix, iy = 0, 0 end
  end

  -- Vitesse cible et accélération
  -- speed_mult : vêtements lourds (casque d'armure, 18/12/2026), 1 par défaut
  local speed = cfg.max_speed * (self.speed_mult or 1)
  if map.tile_size and map.get and map:get(math.floor(self.x / map.tile_size), math.floor(self.y / map.tile_size)) == 13 then
    speed = speed * (cfg.water_speed or 1) -- dans l'eau d'une rivière (GridMap.WATER)
  end
  local tx, ty = ix * speed, iy * speed
  local rate
  if ix == 0 and iy == 0 then
    rate = cfg.deceleration
  elseif self.vx * tx + self.vy * ty < 0 then
    rate = cfg.turn_acceleration -- la cible s'oppose au mouvement actuel
  else
    rate = cfg.acceleration
  end
  self.vx, self.vy = approach(self.vx, self.vy, tx, ty, rate * step)

  -- Déplacement avec collisions
  local dx, dy = self.vx * step, self.vy * step
  local nx, ny, bx, by = collision.move(map, self.x, self.y, self.hw, self.hh, dx, dy)

  -- Glissement d'angle : bloqué sur un axe alors que l'entrée vise surtout cet axe
  local nudge = cfg.corner_nudge_speed * step
  if bx and math.abs(ix) > 0.5 and math.abs(iy) < 0.5 then
    local o = collision.corner_offset(map, nx, ny, self.hw, self.hh, "x", ix > 0 and 1 or -1, cfg.corner_tolerance)
    if o ~= 0 then
      local move = math.max(-nudge, math.min(nudge, o))
      nx, ny = collision.move(map, nx, ny, self.hw, self.hh, 0, move)
      bx = false
    end
  elseif by and math.abs(iy) > 0.5 and math.abs(ix) < 0.5 then
    local o = collision.corner_offset(map, nx, ny, self.hw, self.hh, "y", iy > 0 and 1 or -1, cfg.corner_tolerance)
    if o ~= 0 then
      local move = math.max(-nudge, math.min(nudge, o))
      nx, ny = collision.move(map, nx, ny, self.hw, self.hh, move, 0)
      by = false
    end
  end

  -- Un mur annule la vitesse sur l'axe bloqué (pas d'accumulation contre le mur)
  if bx then self.vx = 0 end
  if by then self.vy = 0 end
  self.blocked_x, self.blocked_y = bx, by

  local mdx, mdy = nx - self.x, ny - self.y
  self.distance = self.distance + math.sqrt(mdx * mdx + mdy * mdy)
  self.x, self.y = nx, ny

  self:update_facing(ix, iy)
end

function Player:speed()
  return math.sqrt(self.vx * self.vx + self.vy * self.vy)
end

function Player:direction_name()
  return Player.DIRECTION_NAMES[self.facing]
end

return Player

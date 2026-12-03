-- src/game/dangers.lua — Pièges et créatures d'un temple (Mission 07). Lua pur, déterministe.
-- Le temps des dangers est le temps du temple (ralenti par le sablier) ; le chat n'est pas ralenti.
-- Règle du cahier des charges : tout piège est annoncé (état « warn ») avant de pouvoir blesser.
-- Les dangers reprennent leur état initial à chaque visite et à chaque reprise (GAME_RULES §6.3).
local rng = require("src.core.rng")
local collision = require("src.game.collision")
local GridMap = require("src.game.grid_map")
local default_cfg = require("data.dangers")

local Dangers = {}
Dangers.__index = Dangers

local PIT = GridMap.PIT -- sol fragile effondré : infranchissable pendant quelques secondes

local DIRS = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }

local function room_at(temple, tx, ty)
  for _, r in ipairs(temple.rooms) do
    if r.role ~= "secret" and tx >= r.x and ty >= r.y and tx < r.x + r.w and ty < r.y + r.h then return r end
  end
  for _, r in ipairs(temple.rooms) do
    if tx >= r.x and ty >= r.y and tx < r.x + r.w and ty < r.y + r.h then return r end
  end
  return nil
end

local function overlap(ax, ay, ahw, ahh, bx, by, bhw, bhh)
  return math.abs(ax - bx) < ahw + bhw and math.abs(ay - by) < ahh + bhh
end

function Dangers.new(temple, map, options)
  options = options or {}
  local self = setmetatable({}, Dangers)
  self.temple, self.map = temple, map
  self.cfg = options.cfg or default_cfg
  self.time = 0
  self.events = {}
  local ts = map.tile_size
  local seed = temple.seed or 0

  self.traps = {}
  for i, t in ipairs(temple.traps or {}) do
    local spec = self.cfg.traps[t.kind]
    if spec then
      self.traps[#self.traps + 1] = {
        kind = t.kind, tx = t.tx, ty = t.ty, index = i,
        -- décalage du cycle : les pièges d'une salle ne sont pas synchronisés
        offset = (rng.hash32(seed, i, 77) % 1000) / 1000 * (spec.period or 1),
        dir = DIRS[rng.hash32(seed, i, 78) % 4 + 1],
        state = "idle", timer = 0, fired_cycle = -1,
      }
    end
  end

  self.creatures = {}
  local h = self.cfg.creatures.hitbox
  for i, c in ipairs(temple.creatures or {}) do
    local spec = self.cfg.creatures[c.kind]
    local room = room_at(temple, c.tx, c.ty)
    if spec and room then
      local cr = {
        kind = c.kind, index = i, x = c.tx * ts + ts / 2, y = c.ty * ts + ts / 2,
        hw = h, hh = h, facing = 1, state = "move", timer = 0,
        bounds = { x0 = room.x * ts + h, y0 = room.y * ts + h,
                   x1 = (room.x + room.w) * ts - h, y1 = (room.y + room.h) * ts - h },
        rng = rng.new(rng.hash32(seed, i, 91)),
        vx = 0, vy = 0,
      }
      cr.prev_x, cr.prev_y = cr.x, cr.y
      if c.kind == "spider" then
        cr.vx = (i % 2 == 0) and spec.speed or -spec.speed
      elseif c.kind == "snake" then
        cr.state = "sleep"
      elseif c.kind == "scorpion" then
        self:scorpion_turn(cr, spec)
      end
      self.creatures[#self.creatures + 1] = cr
    end
  end

  self.projectiles = {}
  self.last_safe_x, self.last_safe_y = nil, nil
  return self
end

function Dangers:emit(kind, data)
  data = data or {}
  data.type = kind
  self.events[#self.events + 1] = data
end

function Dangers:take_events()
  local e = self.events
  self.events = {}
  return e
end

-- Ligne de vue entre deux cases
function Dangers:sight(x0, y0, x1, y1)
  local map = self.map
  local dx, dy = math.abs(x1 - x0), -math.abs(y1 - y0)
  local sx, sy = x0 < x1 and 1 or -1, y0 < y1 and 1 or -1
  local err, x, y = dx + dy, x0, y0
  while not (x == x1 and y == y1) do
    if not (x == x0 and y == y0) and map:is_solid(x, y) then return false end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; x = x + sx end
    if e2 <= dx then err = err + dx; y = y + sy end
  end
  return true
end

-- Pièges ---------------------------------------------------------------------

-- État d'un piège cyclique : "off", "warn" (annonce) ou "on" (dangereux)
local function cycle_state(time, offset, spec)
  local t = (time + offset) % spec.period
  local on_start = spec.period - spec.active
  if t >= on_start then return "on" end
  if t >= on_start - spec.warn then return "warn" end
  return "off"
end

function Dangers:update_traps(dt, p, health)
  local ts, map = self.map.tile_size, self.map
  for _, t in ipairs(self.traps) do
    local spec = self.cfg.traps[t.kind]
    local cx, cy = t.tx * ts + ts / 2, t.ty * ts + ts / 2
    if t.kind == "spikes" or t.kind == "flames" then
      t.state = cycle_state(self.time, t.offset, spec)
      -- dangereux seulement si les pieds du chat touchent la case (marge de 3 px)
      if t.state == "on" and overlap(p.x, p.y, p.hw, p.hh, cx, cy, ts / 2 - 3, ts / 2 - 3) then
        if health:hit(1) then self:emit("trap_hit", { kind = t.kind }) end
      end
    elseif t.kind == "darts" then
      local phase = (self.time + t.offset) % spec.period
      local cycle = math.floor((self.time + t.offset) / spec.period)
      t.state = phase >= spec.period - spec.warn and "warn" or "off"
      if phase < spec.period - spec.warn and t.fired_cycle ~= cycle and cycle > 0 then
        -- début d'un nouveau cycle : tir (l'annonce a eu lieu à la fin du cycle précédent)
        t.fired_cycle = cycle
        self.projectiles[#self.projectiles + 1] = {
          x = cx + t.dir[1] * 6, y = cy + t.dir[2] * 6, vx = t.dir[1] * spec.speed, vy = t.dir[2] * spec.speed,
          travelled = 0, range = spec.range * ts,
        }
        self:emit("dart_fired")
      end
    elseif t.kind == "fragile_floor" then
      if t.state == "idle" then
        if math.floor(p.x / ts) == t.tx and math.floor(p.y / ts) == t.ty then
          t.state, t.timer = "crack", spec.crack
          self:emit("floor_crack", { tx = t.tx, ty = t.ty })
        end
      elseif t.state == "crack" then
        t.timer = t.timer - dt
        if t.timer <= 0 then
          t.state, t.timer = "open", spec.open
          map:set(t.tx, t.ty, PIT)
          self:emit("tile_changed", { tx = t.tx, ty = t.ty })
          if overlap(p.x, p.y, 1, 1, cx, cy, ts / 2, ts / 2) then
            -- le chat tombe : un cœur perdu, et il remonte sur la dernière case sûre
            health.invulnerable = 0
            health:hit(1)
            self:emit("fell", { x = self.last_safe_x, y = self.last_safe_y })
          end
        end
      elseif t.state == "open" then
        t.timer = t.timer - dt
        if t.timer <= 0 and not overlap(p.x, p.y, p.hw, p.hh, cx, cy, ts / 2, ts / 2) then
          t.state = "idle"
          map:set(t.tx, t.ty, GridMap.FLOOR)
          self:emit("tile_changed", { tx = t.tx, ty = t.ty })
        end
      end
    end
  end

  -- Fléchettes
  for i = #self.projectiles, 1, -1 do
    local d = self.projectiles[i]
    d.x, d.y = d.x + d.vx * dt, d.y + d.vy * dt
    d.travelled = d.travelled + math.abs(d.vx * dt) + math.abs(d.vy * dt)
    local gone = d.travelled > d.range or map:is_solid(math.floor(d.x / ts), math.floor(d.y / ts))
    if not gone and overlap(p.x, p.y - 4, p.hw, p.hh + 4, d.x, d.y, 2, 2) then
      if health:hit(1) then self:emit("trap_hit", { kind = "darts" }) end
      gone = true
    end
    if gone then table.remove(self.projectiles, i) end
  end
end

-- Créatures -------------------------------------------------------------------

function Dangers:scorpion_turn(cr, spec)
  local angle = cr.rng:int(0, 359) * math.pi / 180
  cr.vx, cr.vy = math.cos(angle) * spec.speed, math.sin(angle) * spec.speed
  cr.timer = spec.turn_min + cr.rng:int(0, 1000) / 1000 * (spec.turn_max - spec.turn_min)
end

-- Déplacement contraint aux murs et à la salle d'origine ; retourne vrai si bloqué
function Dangers:move_creature(cr, dx, dy)
  local nx, ny, bx, by = collision.move(self.map, cr.x, cr.y, cr.hw, cr.hh, dx, dy)
  local b = cr.bounds
  if nx < b.x0 then nx, bx = b.x0, true elseif nx > b.x1 then nx, bx = b.x1, true end
  if ny < b.y0 then ny, by = b.y0, true elseif ny > b.y1 then ny, by = b.y1, true end
  cr.x, cr.y = nx, ny
  if dx > 0 then cr.facing = 1 elseif dx < 0 then cr.facing = -1 end
  return bx, by
end

function Dangers:update_creatures(dt, p, health)
  local ts = self.map.tile_size
  local cfgc = self.cfg.creatures
  for _, cr in ipairs(self.creatures) do
    cr.prev_x, cr.prev_y = cr.x, cr.y
    local spec = cfgc[cr.kind]
    if cr.kind == "spider" then
      local bx = self:move_creature(cr, cr.vx * dt, 0)
      if bx then cr.vx = -cr.vx end
    elseif cr.kind == "scorpion" then
      cr.timer = cr.timer - dt
      local bx, by = self:move_creature(cr, cr.vx * dt, cr.vy * dt)
      if bx then cr.vx = -cr.vx end
      if by then cr.vy = -cr.vy end
      if cr.timer <= 0 then self:scorpion_turn(cr, spec) end
    elseif cr.kind == "snake" then
      if cr.state == "sleep" then
        local dx, dy = p.x - cr.x, p.y - cr.y
        local r = spec.wake_tiles * ts
        if dx * dx + dy * dy <= r * r and
           self:sight(math.floor(cr.x / ts), math.floor(cr.y / ts), math.floor(p.x / ts), math.floor(p.y / ts)) then
          cr.state, cr.timer = "alert", spec.alert
          if dx ~= 0 then cr.facing = dx > 0 and 1 or -1 end
          self:emit("snake_alert")
        end
      elseif cr.state == "alert" then
        cr.timer = cr.timer - dt
        if cr.timer <= 0 then
          local dx, dy = p.x - cr.x, p.y - cr.y
          local len = math.max(1, math.sqrt(dx * dx + dy * dy))
          cr.vx, cr.vy = dx / len * spec.charge_speed, dy / len * spec.charge_speed
          cr.state, cr.timer = "charge", spec.charge_time
        end
      elseif cr.state == "charge" then
        cr.timer = cr.timer - dt
        local bx, by = self:move_creature(cr, cr.vx * dt, cr.vy * dt)
        if bx or by or cr.timer <= 0 then cr.state, cr.timer = "rest", spec.rest end
      elseif cr.state == "rest" then
        cr.timer = cr.timer - dt
        if cr.timer <= 0 then cr.state = "sleep" end
      end
    end
    -- Contact : le serpent ne mord que réveillé
    if not (cr.kind == "snake" and (cr.state == "sleep" or cr.state == "rest")) and
       overlap(p.x, p.y, p.hw, p.hh, cr.x, cr.y, cr.hw, cr.hh) then
      if health:hit(spec.damage or 0, spec.poison) then self:emit("creature_hit", { kind = cr.kind }) end
    end
  end
end

-- dt : temps du temple (déjà multiplié par le facteur du sablier) ; p : joueur ; health : Health
function Dangers:update(dt, p, health)
  self.time = self.time + dt
  -- Dernière position sûre (pour remonter après une chute) : hors des cases de sol fragile
  local ts = self.map.tile_size
  local ptx, pty = math.floor(p.x / ts), math.floor(p.y / ts)
  local on_fragile = false
  for _, t in ipairs(self.traps) do
    if t.kind == "fragile_floor" and t.tx == ptx and t.ty == pty then on_fragile = true end
  end
  if not on_fragile then self.last_safe_x, self.last_safe_y = p.x, p.y end

  self:update_traps(dt, p, health)
  self:update_creatures(dt, p, health)
end

return Dangers

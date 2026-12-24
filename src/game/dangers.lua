-- src/game/dangers.lua — Pièges et créatures d'un temple (Mission 07). Lua pur, déterministe.
-- Le temps des dangers est le temps du temple (ralenti par le sablier) ; le chat n'est pas ralenti.
-- Règle du cahier des charges : tout piège est annoncé (état « warn ») avant de pouvoir blesser.
-- Les dangers reprennent leur état initial à chaque visite et à chaque reprise (GAME_RULES §6.3).
-- Pièges à fléchettes retirés (03/12/2026) : ceux des temples déjà sauvegardés sont ignorés.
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
      if c.kind == "snake" then
        cr.state = "sleep"
      elseif c.kind == "scorpion" or c.kind == "skeleton" or c.kind == "spider" or c.kind == "mummy" then
        self:scorpion_turn(cr, spec)
      end
      self.creatures[#self.creatures + 1] = cr
    end
  end

  -- Piranhas des rivières (06/12/2026) : créés à partir des rivières du temple
  self.piranhas = {}
  local pspec = self.cfg.creatures.piranha
  for ri, rv in ipairs(temple.rivers or {}) do
    if pspec then
      local n = rv.h >= pspec.tall_room and 2 or 1
      for k = 1, n do
        local pr = {
          river = rv, index = ri, state = "lurk", timer = 0,
          x = (rv.x + rv.w / 2) * ts + (k == 1 and -5 or 5),
          y = (rv.y + (k - 0.5) * rv.h / n) * ts,
          vy = (k % 2 == 1) and pspec.swim_speed or -pspec.swim_speed,
          rng = rng.new(rng.hash32(seed, ri, k, 93)),
          facing = 1,
        }
        -- premier saut d'ambiance décalé ; deux piranhas ne mordent pas en même temps (k)
        pr.cooldown = pspec.ambient_every[1] + k * 1.3
        self.piranhas[#self.piranhas + 1] = pr
      end
    end
  end

  self.last_safe_x, self.last_safe_y = nil, nil
  return self
end

local function in_river(rv, x, y, ts)
  return x >= rv.x * ts and x < (rv.x + rv.w) * ts and y >= rv.y * ts and y < (rv.y + rv.h) * ts
end

-- Piranhas : nagent sous l'eau (ombre), annoncent leur bond par des remous, jaillissent, retombent.
function Dangers:update_piranhas(dt, p, health)
  local spec = self.cfg.creatures.piranha
  local ts = self.map.tile_size
  local in_water = {}
  for _, pr in ipairs(self.piranhas) do
    local rv = pr.river
    if in_water[rv] == nil then in_water[rv] = in_river(rv, p.x, p.y, ts) end
    -- le chat vient d'entrer dans l'eau : les piranhas réagissent presque tout de suite
    -- (et jamais plus que la pause normale tant qu'il y reste, même après un saut d'ambiance)
    if in_water[rv] and pr.state == "lurk" then
      pr.cooldown = math.min(pr.cooldown, pr.saw_cat and spec.cooldown or (spec.enter_delay or 0.2))
    end
    pr.saw_cat = in_water[rv]
  end
  for _, pr in ipairs(self.piranhas) do
    local rv = pr.river
    if pr.state ~= pr.anim_state then pr.anim_state, pr.state_t = pr.state, 0 end
    pr.state_t = (pr.state_t or 0) + dt
    if pr.state == "lurk" then
      pr.y = pr.y + pr.vy * dt
      local y0, y1 = rv.y * ts + 6, (rv.y + rv.h) * ts - 6
      if pr.y < y0 then pr.y, pr.vy = y0, math.abs(pr.vy) elseif pr.y > y1 then pr.y, pr.vy = y1, -math.abs(pr.vy) end
      pr.cooldown = pr.cooldown - dt
      if pr.cooldown <= 0 then
        local busy = false -- un seul piranha attaque à la fois dans une rivière
        for _, o in ipairs(self.piranhas) do
          if o ~= pr and o.river == rv and (o.state == "warn" or o.state == "jump") then busy = true end
        end
        if not busy then
          if in_river(rv, p.x, p.y, ts) then
            -- vise là où le chat sera à la fin de l'annonce (en restant dans l'eau)
            local lx = p.x + (p.vx or 0) * spec.warn * (spec.lead or 0)
            local ly = p.y + (p.vy or 0) * spec.warn * (spec.lead or 0)
            lx = math.max(rv.x * ts + 4, math.min((rv.x + rv.w) * ts - 4, lx))
            ly = math.max(rv.y * ts + 4, math.min((rv.y + rv.h) * ts - 4, ly))
            pr.tx, pr.ty, pr.harmless = lx, ly, false
            pr.state, pr.timer = "warn", spec.warn
            self:emit("piranha_warn")
          else
            local cx = (rv.x + rv.w / 2) * ts
            local near = math.abs(p.x - cx) <= spec.ambient_tiles * ts
              and p.y >= (rv.y - 2) * ts and p.y <= (rv.y + rv.h + 2) * ts
            if near then -- saut d'ambiance : là où nage le piranha
              pr.tx, pr.ty, pr.harmless = pr.x, pr.y, true
              pr.state, pr.timer = "warn", spec.warn * 0.6
            else
              pr.cooldown = 0.5
            end
          end
        end
      end
    elseif pr.state == "warn" then
      pr.timer = pr.timer - dt
      if pr.timer <= 0 then
        pr.state, pr.timer, pr.bitten = "jump", spec.jump, false
        pr.facing = (p.x < pr.tx) and -1 or 1
        self:emit("piranha_jump")
      end
    elseif pr.state == "jump" then
      pr.timer = pr.timer - dt
      -- mord si le chat est touché à n'importe quel moment du bond (une seule morsure par bond)
      if not pr.bitten and not pr.harmless and spec.jump - pr.timer >= spec.bite_at then
        local dx, dy = p.x - pr.tx, p.y - pr.ty
        if dx * dx + dy * dy <= spec.bite_radius * spec.bite_radius then
          pr.bitten = true
          if self.piranha_proof then
            self:emit("piranha_blocked") -- bottes de randonnée : la morsure ne passe pas (07/12/2026)
          elseif health:hit(spec.damage) then
            self:emit("creature_hit", { kind = "piranha" })
          end
        end
      end
      if pr.timer <= 0 then pr.state, pr.timer = "splash", spec.splash end
    elseif pr.state == "splash" then
      pr.timer = pr.timer - dt
      if pr.timer <= 0 then
        pr.state = "lurk"
        pr.x = math.max(rv.x * ts + 6, math.min((rv.x + rv.w) * ts - 6, pr.tx))
        pr.y = pr.ty
        local a, b = spec.ambient_every[1], spec.ambient_every[2]
        pr.cooldown = pr.harmless and (a + (b - a) * pr.rng:int(0, 100) / 100) or spec.cooldown
      end
    end
    if pr.state ~= pr.anim_state then pr.anim_state, pr.state_t = pr.state, 0 end
  end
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
    if not (x == x0 and y == y0) and map:blocks_sight(x, y) then return false end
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
    if t.kind == "flames" and not self.flames_enabled then
      -- bouches à flammes éteintes avant le 3e labyrinthe (16/12/2026) : ni dessin, ni danger
      t.off, t.state = true, "off"
    elseif t.kind == "spikes" or t.kind == "flames" then
      t.off = nil
      local before = t.state
      t.state = cycle_state(self.time, t.offset, spec)
      -- les pics sortent du sol (son, 06/12/2026) : seulement près du chat, pour ne pas entendre
      -- tous les pièges du temple
      -- (flammes : même principe, « fwoosh » quand elles jaillissent, 20/12/2026)
      if t.state == "on" and before ~= nil and before ~= "on" then
        local dx, dy = (cx - p.x) / ts, (cy - p.y) / ts
        local r = self.cfg.sound_tiles or 6
        if dx * dx + dy * dy <= r * r then
          self:emit(t.kind == "spikes" and "spikes_up" or "flames_up", { tx = t.tx, ty = t.ty })
        end
      end
      -- dangereux seulement si les pieds du chat touchent la case (marge de 3 px)
      if t.state == "on" and overlap(p.x, p.y, p.hw, p.hh, cx, cy, ts / 2 - 3, ts / 2 - 3) then
        if t.kind == "spikes" and self.spike_proof then
          -- jambières d'armure (Souterrain, 17/12/2026) : les pics ne blessent plus le chat
          if (t.blocked_until or 0) <= self.time then
            t.blocked_until = self.time + 1.5
            self:emit("spikes_blocked")
          end
        elseif t.kind == "flames" and self.flame_proof then
          -- veste d'aventurier : les flammes ne brûlent plus le chat (16/12/2026)
          if (t.blocked_until or 0) <= self.time then
            t.blocked_until = self.time + 1.5
            self:emit("flame_blocked")
          end
        elseif health:hit(1) then
          self:emit("trap_hit", { kind = t.kind })
        end
      end
    elseif t.kind == "bear_trap" then
      if t.state == "idle" or t.state == "open" then
        t.state = "open"
        if overlap(p.x, p.y, p.hw, p.hh, cx, cy, ts / 2 - spec.margin, ts / 2 - spec.margin) then
          t.state, t.timer = "snap", spec.snap
          -- jambières d'armure (17/12/2026) : le piège se referme sur l'acier, sans blesser ni retenir
          local hurt = not self.spike_proof and health:hit(1)
          self:emit("bear_snap", { tx = t.tx, ty = t.ty })
          if self.spike_proof then self:emit("spikes_blocked") end
          if hurt then
            self:emit("trap_hit", { kind = "bear_trap" })
            self:emit("caught", { x = cx, y = cy, duration = spec.hold })
          end
        end
      else
        t.timer = t.timer - dt
        if t.timer <= 0 then
          if t.state == "snap" then t.state, t.timer = "closed", spec.closed
          elseif t.state == "closed" then t.state, t.timer = "reopen", spec.reopen
          else t.state = "open" end
        end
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
    -- temps passé dans l'état courant (animations) : remis à zéro à chaque changement d'état
    if cr.state ~= cr.anim_state then cr.anim_state, cr.state_t = cr.state, 0 end
    cr.state_t = (cr.state_t or 0) + dt
    local spec = cfgc[cr.kind]
    -- (ancienne araignée qui patrouillait d'un mur à l'autre, retirée le 06/12/2026 : remplacée par
    -- l'araignée bondissante du Souterrain le 18/12/2026, plus bas)
    if cr.kind == "scorpion" then
      cr.timer = cr.timer - dt
      local bx, by = self:move_creature(cr, cr.vx * dt, cr.vy * dt)
      if bx then cr.vx = -cr.vx end
      if by then cr.vy = -cr.vy end
      if cr.timer <= 0 then self:scorpion_turn(cr, spec) end
    elseif cr.kind == "spider" then
      -- 18/12/2026 : erre ; voit le chat → se ramasse, bondit vers lui, puis souffle
      if cr.state == "crouch" then
        cr.timer = cr.timer - dt
        if cr.timer <= 0 then
          local dx, dy = cr.tx_target - cr.x, cr.ty_target - cr.y
          local d = math.max(1, math.sqrt(dx * dx + dy * dy))
          cr.state, cr.timer = "leap", spec.leap_time
          cr.vx, cr.vy = dx / d * spec.leap_speed, dy / d * spec.leap_speed
          self:emit("spider_leap")
        end
      elseif cr.state == "leap" then
        cr.timer = cr.timer - dt
        local bx, by = self:move_creature(cr, cr.vx * dt, cr.vy * dt)
        if cr.timer <= 0 or bx or by then cr.state, cr.timer, cr.vx, cr.vy = "rest", spec.rest, 0, 0 end
      elseif cr.state == "rest" then
        cr.timer = cr.timer - dt
        if cr.timer <= 0 then cr.state = "move"; self:scorpion_turn(cr, spec) end
      else
        local dx, dy = p.x - cr.x, p.y - cr.y
        local r = spec.sight_tiles * ts
        if dx * dx + dy * dy <= r * r and
          self:sight(math.floor(cr.x / ts), math.floor(cr.y / ts), math.floor(p.x / ts), math.floor(p.y / ts)) then
          cr.state, cr.timer, cr.vx, cr.vy = "crouch", spec.crouch, 0, 0
          cr.tx_target, cr.ty_target = p.x, p.y   -- elle vise où était le chat
          cr.look = dx >= 0 and 1 or -1
        else
          cr.timer = cr.timer - dt
          local bx, by = self:move_creature(cr, cr.vx * dt, cr.vy * dt)
          if bx then cr.vx = -cr.vx end
          if by then cr.vy = -cr.vy end
          if cr.timer <= 0 then self:scorpion_turn(cr, spec) end
        end
      end
    elseif cr.kind == "skeleton" or cr.kind == "mummy" then
      -- 17/12/2026 : erre, poursuit le chat qu'il voit, étourdi après son coup (la momie d'Égypte aussi,
      -- 21/12/2026)
      if cr.state == "dizzy" then
        cr.timer = cr.timer - dt
        if cr.timer <= 0 then cr.state = "move"; self:scorpion_turn(cr, spec) end
      else
        local dx, dy = p.x - cr.x, p.y - cr.y
        local r = spec.sight_tiles * ts
        local sees = dx * dx + dy * dy <= r * r and
          self:sight(math.floor(cr.x / ts), math.floor(cr.y / ts), math.floor(p.x / ts), math.floor(p.y / ts))
        if sees then
          if cr.state ~= "chase" then
            cr.state = "chase"
            self:emit(cr.kind .. "_chase")
          end
          local d = math.sqrt(dx * dx + dy * dy)
          if d > 1 then cr.vx, cr.vy = dx / d * spec.chase_speed, dy / d * spec.chase_speed end
          self:move_creature(cr, cr.vx * dt, cr.vy * dt)
        else
          if cr.state == "chase" then cr.state = "move"; self:scorpion_turn(cr, spec) end
          cr.timer = cr.timer - dt
          local bx, by = self:move_creature(cr, cr.vx * dt, cr.vy * dt)
          if bx then cr.vx = -cr.vx end
          if by then cr.vy = -cr.vy end
          if cr.timer <= 0 then self:scorpion_turn(cr, spec) end
        end
      end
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
          self:emit("snake_charge") -- le serpent se met en mouvement (son, 06/12/2026)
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
    if not (cr.kind == "snake" and (cr.state == "sleep" or cr.state == "rest")) and cr.state ~= "dizzy" and
       overlap(p.x, p.y, p.hw, p.hh, cr.x, cr.y, cr.hw, cr.hh) then
      local venom = spec.poison
      local hat = cr.kind == "scorpion" and venom and self.scorpion_poison_proof
      if hat then venom = false end -- chapeau (17/12/2026) : la piqûre blesse, mais n'empoisonne plus
      if cr.kind == "snake" and self.snake_proof then
        -- short d'aventurier (bottes jusqu'au 17/12/2026) : la morsure ne traverse pas (ni dégât ni poison)
        if (cr.blocked_until or 0) <= self.time then
          cr.blocked_until = self.time + 1.5
          self:emit("snake_blocked")
        end
      elseif cr.kind == "skeleton" and self.skeleton_proof then
        -- bras d'armure (Souterrain, 17/12/2026) : le coup de poing rebondit sur l'acier, sans dégât ;
        -- le squelette reste étourdi quand même
        cr.attack_at = self.time
        cr.state, cr.timer, cr.vx, cr.vy = "dizzy", spec.dizzy + 0.5, 0, 0
        self:emit("skeleton_blocked")
      elseif health:hit(spec.damage or 0, venom) then
        cr.attack_at = self.time -- animation d'attaque (scorpion, 16/12/2026)
        self:emit("creature_hit", { kind = cr.kind })
        if hat then self:emit("scorpion_venom_blocked") end
        if cr.kind == "skeleton" or cr.kind == "mummy" then -- après son coup de poing, il reste étourdi
          cr.state, cr.timer, cr.vx, cr.vy = "dizzy", spec.dizzy + 0.5, 0, 0
        elseif cr.kind == "spider" then -- après sa morsure, elle reprend son souffle
          cr.state, cr.timer, cr.vx, cr.vy = "rest", spec.rest, 0, 0
        end
      end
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
  self:update_piranhas(dt, p, health)
end

return Dangers

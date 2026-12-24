-- src/game/escape.lua — Évasion : compte à rebours et éboulements planifiés (Mission 08). Lua pur.
-- Le plan (instants et cases) est fixé à la génération (src/gen/collapse_plan.lua) et sauvegardé avec
-- le temple. Chaque éboulement est annoncé warn_time secondes avant (GAME_RULES §8.3).
-- Reprise après interruption : on repart du temps écoulé ; les éboulements passés sont réappliqués.
local GridMap = require("src.game.grid_map")
local default_cfg = require("data.escape")

local Escape = {}
Escape.__index = Escape


function Escape.new(temple, map, options)
  options = options or {}
  local self = setmetatable({}, Escape)
  self.temple, self.map = temple, map
  self.cfg = options.cfg or default_cfg
  local plan = temple.collapse_plan or { countdown = 60, events = {} }
  -- options.bonus : secondes en plus (némès de pharaon, 21/12/2026) ; les éboulements gardent leurs
  -- instants, seul l'effondrement final recule
  self.countdown = plan.countdown + (options.bonus or 0)
  self.elapsed = 0
  self.events = {}
  for i, ev in ipairs(plan.events) do
    self.events[i] = { tiles = ev.tiles, time = (ev.time_ds or 0) / 10, kind = ev.kind,
                       warned = false, done = false }
  end
  self.out = {}
  self.timed_out = false
  if options.elapsed and options.elapsed > 0 then self:fast_forward(options.elapsed) end
  return self
end

function Escape:emit(kind, data)
  data = data or {}
  data.type = kind
  self.out[#self.out + 1] = data
end

function Escape:take_events()
  local e = self.out
  self.out = {}
  return e
end

function Escape:time_left()
  return math.max(0, self.countdown - self.elapsed)
end

local function collapse(self, ev)
  ev.warned, ev.done = true, true
  for _, t in ipairs(ev.tiles) do self.map:set(t[1], t[2], GridMap.RUBBLE) end
end

-- Reprise : applique d'un coup ce qui s'est déjà passé (sans événements)
function Escape:fast_forward(elapsed)
  self.elapsed = elapsed
  for _, ev in ipairs(self.events) do
    if ev.time <= elapsed then collapse(self, ev) end
  end
end

-- dt : temps du compte à rebours (ralenti par le sablier si D03) ; p : joueur (x, y, hw, hh)
function Escape:update(dt, p)
  self.elapsed = self.elapsed + dt
  local ts = self.map.tile_size
  for _, ev in ipairs(self.events) do
    if not ev.warned and self.elapsed >= ev.time - self.cfg.warn_time then
      ev.warned = true
      self:emit("collapse_warn", { tiles = ev.tiles, kind = ev.kind })
    end
    if not ev.done and self.elapsed >= ev.time then
      collapse(self, ev)
      local crushed = false
      for _, t in ipairs(ev.tiles) do
        if p.x + p.hw > t[1] * ts and p.x - p.hw < (t[1] + 1) * ts and
           p.y + p.hh > t[2] * ts and p.y - p.hh < (t[2] + 1) * ts then crushed = true end
        self:emit("tile_changed", { tx = t[1], ty = t[2], rubble = true })
      end
      self:emit("collapse", { tiles = ev.tiles, kind = ev.kind, crushed = crushed })
    end
  end
  if not self.timed_out and self.elapsed >= self.countdown then
    self.timed_out = true
    self:emit("timeout")
  end
end

-- Éboulements à venir dans moins de warn_time (pour la poussière à l'écran)
function Escape:warnings()
  local list = {}
  for _, ev in ipairs(self.events) do
    if ev.warned and not ev.done then list[#list + 1] = ev end
  end
  return list
end

return Escape

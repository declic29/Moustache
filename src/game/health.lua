-- src/game/health.lua — Cœurs, invulnérabilité après un coup, poison (Mission 07). Lua pur.
local default_cfg = require("data.dangers")

local Health = {}
Health.__index = Health

-- saved (facultatif) : { hearts, poison } repris d'un instantané
function Health.new(saved, cfg)
  local self = setmetatable({}, Health)
  self.cfg = cfg or default_cfg
  self.max = self.cfg.health.hearts
  self.hearts = saved and saved.hearts or self.max
  self.invulnerable = 0
  self.poison = saved and saved.poison or 0     -- temps de poison restant
  self.poison_tick = self.cfg.poison.tick       -- temps avant la prochaine perte de cœur
  self.events = {}
  return self
end

function Health:dead() return self.hearts <= 0 end
function Health:poisoned() return self.poison > 0 end

-- Un coup : retourne vrai si des dégâts ont été pris (rien pendant l'invulnérabilité)
function Health:hit(amount, poison)
  if self:dead() or self.invulnerable > 0 then return false end
  if amount and amount > 0 then
    self.hearts = math.max(0, self.hearts - amount)
    self.events[#self.events + 1] = { type = "hurt" }
  end
  if poison then
    if self.poison <= 0 then self.poison_tick = self.cfg.poison.tick end
    self.poison = self.cfg.poison.duration
    self.events[#self.events + 1] = { type = "poisoned" }
  end
  self.invulnerable = self.cfg.health.invulnerable
  return true
end

function Health:cure()
  if self.poison <= 0 then return false end
  self.poison = 0
  self.events[#self.events + 1] = { type = "cured" }
  return true
end

-- dt : temps réel du joueur (le sablier ne ralentit pas le poison du chat)
function Health:update(dt)
  if self.invulnerable > 0 then self.invulnerable = math.max(0, self.invulnerable - dt) end
  if self.poison > 0 and not self:dead() then
    self.poison = math.max(0, self.poison - dt)
    self.poison_tick = self.poison_tick - dt
    if self.poison_tick <= 0 then
      self.poison_tick = self.poison_tick + self.cfg.poison.tick
      self.hearts = math.max(0, self.hearts - 1)
      self.events[#self.events + 1] = { type = "poison_tick" }
    end
  end
end

function Health:take_events()
  local e = self.events
  self.events = {}
  return e
end

function Health:snapshot()
  return { hearts = self.hearts, poison = self.poison }
end

return Health

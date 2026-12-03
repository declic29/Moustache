-- src/game/items.lua — Accessoires : sablier, torche, antidote (Mission 07, D02). Lua pur.
-- Charges rechargées à chaque visite ; sauvegardées dans l'instantané de reprise.
local default_cfg = require("data.dangers")

local Items = {}
Items.__index = Items

Items.ORDER = { "hourglass", "torch", "antidote" } -- bouton 1, 2, 3

-- saved (facultatif) : { charges = {…}, hourglass = temps restant, torch = temps restant }
function Items.new(saved, cfg)
  local self = setmetatable({}, Items)
  self.cfg = (cfg or default_cfg).items
  self.charges = {}
  for _, name in ipairs(Items.ORDER) do
    local c = saved and saved.charges and saved.charges[name]
    self.charges[name] = c or self.cfg[name].charges
  end
  self.hourglass = saved and saved.hourglass or 0
  self.torch = saved and saved.torch or 0
  return self
end

-- Facteur de temps du temple (créatures, pièges, projectiles) ; le chat n'est pas ralenti
function Items:time_scale()
  return self.hourglass > 0 and self.cfg.hourglass.time_scale or 1
end

function Items:torch_active() return self.torch > 0 end

-- Utilise l'accessoire n° index (1..3). health : pour l'antidote.
-- Retourne un résultat : "used", "empty", "useless" (antidote sans poison), "active" (déjà en cours)
function Items:use(index, health)
  local name = Items.ORDER[index]
  if not name then return nil end
  if self.charges[name] <= 0 then return "empty", name end
  if name == "hourglass" then
    if self.hourglass > 0 then return "active", name end
    self.hourglass = self.cfg.hourglass.duration
  elseif name == "torch" then
    if self.torch > 0 then return "active", name end
    self.torch = self.cfg.torch.duration
  elseif name == "antidote" then
    if not (health and health:cure()) then return "useless", name end
  end
  self.charges[name] = self.charges[name] - 1
  return "used", name
end

function Items:update(dt)
  if self.hourglass > 0 then self.hourglass = math.max(0, self.hourglass - dt) end
  if self.torch > 0 then self.torch = math.max(0, self.torch - dt) end
end

function Items:snapshot()
  return { charges = { hourglass = self.charges.hourglass, torch = self.charges.torch,
                       antidote = self.charges.antidote },
           hourglass = self.hourglass, torch = self.torch }
end

return Items

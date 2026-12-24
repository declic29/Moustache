-- src/game/sarcophagus.lua — La momie rigolote qui sort de son sarcophage (23/12/2026, demande du
-- développeur). Lua pur.
-- Seulement dans le 3e labyrinthe visité de l'Égypte (même rang de visite que la musique et l'artefact :
-- world_rank = 2). Le sarcophage doré se tient contre le mur du haut de la plus grande salle ordinaire.
-- Quand le chat arrive à moins de 3 cases, il s'ouvre, la momie sort et fait le V de la victoire, en
-- boucle. Simple décor animé : il ne bloque pas le passage et ne fait aucun mal. Il se referme à chaque
-- visite.
local Sarcophagus = {}
Sarcophagus.__index = Sarcophagus

Sarcophagus.WAKE_TILES = 3
Sarcophagus.OPEN_FPS = 8      -- images 2 à 12 (sortie)
Sarcophagus.VICTORY_FPS = 5   -- images 13 à 16 (V de la victoire), en boucle

local SKIP = { entrance = true, treasure = true, vault = true, secret = true, exit = true }

function Sarcophagus.new(temple, map, world_id, world_rank)
  if world_id ~= "egypte" or world_rank ~= 2 or temple.bonus then return nil end
  -- la plus grande salle ordinaire (ni entrée, ni salle de l'idole, ni salle cachée, ni sortie)
  local room, area
  for id, r in ipairs(temple.rooms or {}) do
    if not SKIP[r.role] and id ~= temple.treasure_room and id ~= (temple.entrance and temple.entrance.room)
        and r.w >= 3 and r.h >= 3 and (not area or r.w * r.h > area) then
      room, area = r, r.w * r.h
    end
  end
  if not room then return nil end
  local taken = {}
  for _, list in ipairs({ temple.gold, temple.chests, temple.plates, temple.traps, temple.relics, temple.creatures }) do
    for _, o in ipairs(list or {}) do
      if o.tx and o.ty then taken[o.ty * 100000 + o.tx] = true end
    end
  end
  -- contre le mur du haut, au plus près du milieu
  local cx = room.x + (room.w - 1) / 2
  local best, best_d
  for y = room.y, math.min(room.y + 1, room.y + room.h - 1) do
    for x = room.x, room.x + room.w - 1 do
      if not taken[y * 100000 + x] and not map:is_solid(x, y) then
        local d = math.abs(x - cx) + (y - room.y) * 10
        if not best_d or d < best_d - 1e-9 then best, best_d = { x, y }, d end
      end
    end
  end
  if not best then return nil end
  return setmetatable({ tx = best[1], ty = best[2], state = "closed", t = 0, ts = map.tile_size }, Sarcophagus)
end

-- Retourne "wake" quand la momie se réveille (pour la réplique du chat)
function Sarcophagus:update(dt, px, py)
  self.t = self.t + dt
  if self.state == "closed" then
    local dx, dy = (self.tx + 0.5) * self.ts - px, (self.ty + 0.5) * self.ts - py
    if dx * dx + dy * dy <= (Sarcophagus.WAKE_TILES * self.ts) ^ 2 then
      self.state, self.t = "opening", 0
      return "wake"
    end
  elseif self.state == "opening" and self.t >= 11 / Sarcophagus.OPEN_FPS then
    self.state, self.t = "victory", 0
  end
  return nil
end

-- Image à montrer (1 à 16, data/creatures/mummy_sarcophagus_layout.lua)
function Sarcophagus:frame()
  if self.state == "closed" then return 1 end
  if self.state == "opening" then return 2 + math.min(10, math.floor(self.t * Sarcophagus.OPEN_FPS)) end
  return 13 + math.floor(self.t * Sarcophagus.VICTORY_FPS) % 4
end

return Sarcophagus

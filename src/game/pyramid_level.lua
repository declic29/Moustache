-- src/game/pyramid_level.lua — L'énigme de la pyramide (23/12/2026, demande du développeur). Lua pur.
-- Plan : src/gen/pyramid.lua. Déroulé :
--   1. 4 leviers dans la grande salle : il faut les baisser dans un ordre secret, par essais et erreurs.
--      Un bon levier reste baissé ; un mauvais levier les fait tous remonter (on recommence).
--   2. Les 4 leviers baissés dans l'ordre : ils brillent, le coffre félin en haut de l'escalier se
--      déverrouille.
--   3. Le chat ouvre le coffre : le sceptre patte de chat en sort, tourne, et vient dans sa main (il le
--      garde ensuite partout, progression.scepter). Fanfare.
--   4. Le mur du haut de la plateforme s'écroule : derrière, un couloir et la grande porte à patte de
--      chat, qui ne s'ouvre qu'avec le sceptre. Derrière la porte : la sortie (fin de l'Égypte).
-- Ce qui est fait reste fait (progress.pyramid, gardé dans la partie), sauf la position des leviers
-- avant la solution (ils remontent à chaque visite).
-- Les éléments ne bloquent pas le passage. Événements (take_events) : lever_down, lever_wrong,
-- lever_reset, solved, chest_locked, chest_open, scepter_out, scepter_taken, wall_break { tiles },
-- door_locked, door_open.
local GridMap = require("src.game.grid_map")

local P = {}
P.__index = P

P.REACH = 22              -- px : distance pour agir sur un levier, le coffre ou la porte
P.LEVER_DOWN_TIME = 0.55  -- s : le levier s'abaisse (images 1 à 14)
P.LEVER_UP_TIME = 0.45    -- s : il remonte (images 17 à 24)
P.CHEST_OPEN_TIME = 1.1   -- s : le coffre s'ouvre (images 2 à 12)
P.SCEPTER_RISE = 1.3      -- s : le sceptre sort du coffre et tourne
P.SCEPTER_FLY = 0.55      -- s : il vole jusqu'à la main du chat
P.WALL_DELAY = 1.4        -- s : après la fanfare, le mur s'écroule

function P.new(temple, map, progress, progression)
  local d = temple.pyramid
  if not d then return nil end
  local self = setmetatable({ temple = temple, d = d, map = map, ts = map.tile_size }, P)
  progress.pyramid = progress.pyramid or {}
  self.saved = progress.pyramid
  self.progression = progression
  self.events = {}
  self.levers = {}
  for i, l in ipairs(d.levers) do
    self.levers[i] = { tx = l.tx, ty = l.ty, down = self.saved.solved == true, anim = nil, t = 0 }
  end
  self.next = 1
  self.solved = self.saved.solved == true
  self.chest = self.saved.chest_open and "open" or "closed"
  self.chest_t = 0
  -- sceptre : déjà dans la main si pris (ici ou à une visite précédente)
  self.scepter = (self.saved.scepter or progression.scepter) and "held" or "none"
  self.scepter_t = 0
  if self.chest == "open" and self.scepter == "none" then self.scepter = "rising" end -- jeu quitté pendant la sortie
  if self.saved.wall_broken then self:open_wall(true) end
  if self.saved.door_open then self:open_door(true) end
  return self
end

function P:emit(t, data)
  data = data or {}
  data.type = t
  self.events[#self.events + 1] = data
end

function P:take_events()
  local e = self.events
  self.events = {}
  return e
end

local function near(self, tx, ty, x, y, extra)
  local cx, cy = (tx + 0.5) * self.ts, (ty + 0.5) * self.ts
  local r = P.REACH + (extra or 0)
  return (cx - x) ^ 2 + (cy - y) ^ 2 <= r * r
end

function P:busy_levers()
  for _, l in ipairs(self.levers) do if l.anim then return true end end
  return false
end

-- Élément le plus proche sur lequel agir : { tx, ty, label, actionable, use = function }
function P:target(x, y)
  if not self.solved and not self:busy_levers() then
    for i, l in ipairs(self.levers) do
      if not l.down and near(self, l.tx, l.ty, x, y) then
        return { kind = "pyramid", tx = l.tx, ty = l.ty, label = "Tirer", actionable = true,
                 use = function() self:pull(i) end }
      end
    end
  end
  local c = self.d.chest
  if self.chest == "closed" and near(self, c.tx, c.ty, x, y, 6) then
    return { kind = "pyramid", tx = c.tx, ty = c.ty, label = "Ouvrir", actionable = true,
             use = function() self:open_chest() end }
  end
  if self.saved.wall_broken and not self.saved.door_open then
    local dr = self.d.door[2]
    if near(self, dr[1], dr[2], x, y, 12) then
      return { kind = "pyramid", tx = dr[1], ty = dr[2] - 2, label = "Ouvrir", actionable = true,
               use = function() self:try_door() end }
    end
  end
  return nil
end

function P:pull(i)
  local l = self.levers[i]
  if l.down or l.anim or self.solved then return end
  l.anim, l.t = "down", 0
  l.down = true
  if self.d.order[self.next] == i then
    self.next = self.next + 1
    l.good = true
  else
    l.good = false -- mauvais levier : une fois baissé, tout remonte
  end
  self:emit("lever_down", { lever = i })
end

function P:open_chest()
  if self.chest ~= "closed" then return end
  if not self.solved then
    self:emit("chest_locked")
    return
  end
  self.chest, self.chest_t = "opening", 0
  self.saved.chest_open = true
  self:emit("chest_open")
end

function P:try_door()
  if self.saved.door_open then return end
  if self.scepter ~= "held" then
    self:emit("door_locked")
    return
  end
  self:open_door(false)
end

function P:open_wall(silent)
  local tiles = {}
  for _, w in ipairs(self.d.wall) do
    self.map:set(w[1], w[2], GridMap.FLOOR)
    tiles[#tiles + 1] = { w[1], w[2] }
  end
  self.saved.wall_broken = true
  if not silent then self:emit("wall_break", { tiles = tiles }) end
end

function P:open_door(silent)
  for _, dr in ipairs(self.d.door) do self.map:set(dr[1], dr[2], GridMap.DOOR_OPEN) end
  self.saved.door_open = true
  if not silent then
    local tiles = {}
    for _, dr in ipairs(self.d.door) do tiles[#tiles + 1] = { dr[1], dr[2] } end
    self:emit("door_open", { tiles = tiles })
  end
end

-- Position du sceptre quand il sort du coffre puis vole vers le chat (px, coin haut-gauche ignoré)
function P:scepter_pos(px, py)
  local c = self.d.chest
  local cx, cy = (c.tx + 0.5) * self.ts, (c.ty + 0.5) * self.ts
  if self.scepter == "rising" then
    local e = math.min(1, self.scepter_t / P.SCEPTER_RISE)
    return cx, cy - 6 - 22 * (1 - (1 - e) ^ 2)
  elseif self.scepter == "flying" then
    local e = math.min(1, self.scepter_t / P.SCEPTER_FLY)
    local sx, sy = cx, cy - 28
    local hop = math.sin(e * math.pi) * 14
    return sx + (px - sx) * e, sy + (py - 14 - sy) * e - hop
  end
  return nil
end

function P:update(dt, px, py)
  -- leviers
  for i, l in ipairs(self.levers) do
    if l.anim then
      l.t = l.t + dt
      if l.anim == "down" and l.t >= P.LEVER_DOWN_TIME then
        l.anim = nil
        if not l.good then
          self:emit("lever_wrong", { lever = i })
          for _, o in ipairs(self.levers) do
            if o.down then o.anim, o.t, o.down = "up", 0, false end
          end
          self.next = 1
        elseif self.next > #self.d.order then
          self.solved = true
          self.saved.solved = true
          self:emit("solved")
        end
      elseif l.anim == "up" and l.t >= P.LEVER_UP_TIME then
        l.anim = nil
        if i == #self.levers then self:emit("lever_reset") end
      end
    end
  end
  -- coffre puis sceptre
  if self.chest == "opening" then
    self.chest_t = self.chest_t + dt
    if self.chest_t >= P.CHEST_OPEN_TIME then
      self.chest = "open"
      if self.scepter == "none" then
        self.scepter, self.scepter_t = "rising", 0
        self:emit("scepter_out")
      end
    end
  end
  if self.scepter == "rising" or self.scepter == "flying" or self.scepter == "landed" then
    self.scepter_t = self.scepter_t + dt
    if self.scepter == "rising" and self.scepter_t >= P.SCEPTER_RISE then
      self.scepter, self.scepter_t = "flying", 0
    elseif self.scepter == "flying" and self.scepter_t >= P.SCEPTER_FLY then
      self.scepter, self.scepter_t = "landed", 0
      self.saved.scepter = true
      self.progression.scepter = true
      self:emit("scepter_taken")
    elseif self.scepter == "landed" and self.scepter_t >= P.WALL_DELAY then
      self.scepter = "held"
      if not self.saved.wall_broken then self:open_wall(false) end
    end
  end
  -- sceptre déjà en main à l'arrivée (visite précédente) mais mur encore debout : il tombe
  if self.scepter == "held" and not self.saved.wall_broken and self.saved.scepter then self:open_wall(false) end
end

-- Le chat tient-il le sceptre (pour le dessin) ?
function P:holding()
  return self.scepter == "landed" or self.scepter == "held"
end

return P

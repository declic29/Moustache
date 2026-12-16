-- src/gen/flames.lua — Bouches à flammes (16/12/2026) : placées après les autres éléments, au cœur des
-- salles ordinaires (jamais dans un couloir ni sur l'anneau qui borde la salle), jamais sur ni à côté
-- d'un piège, d'une créature, d'une pièce, d'un coffre, d'une dalle, d'une clé ou d'une porte.
-- Elles ne s'allument qu'à partir du 3e labyrinthe visité (src/game/dangers.lua, flames_enabled).
-- Lua pur : aucun appel à love.*.
local flames = {}

function flames.place(r, L, count)
  if count <= 0 then return end
  local busy = {}
  local function mark(x, y) busy[y * 10000 + x] = true end
  for _, list in ipairs({ L.gold, L.chests, L.relics, L.traps, L.creatures, L.plates or {}, L.locks, L.doors,
                          L.exits }) do
    for _, o in ipairs(list) do if o.tx then mark(o.tx, o.ty) end end
  end
  -- gouffres, ponts (et leurs bouts), rivières et berges : réservés
  for _, t in ipairs(require("src.gen.chasms").tiles(L)) do mark(t[1], t[2]) end
  for _, t in ipairs(require("src.gen.rivers").tiles(L)) do mark(t[1], t[2]) end
  mark(L.entrance.tx, L.entrance.ty)
  mark(L.treasure.tx, L.treasure.ty)
  local function near(x, y)
    for dy = -1, 1 do for dx = -1, 1 do
      if busy[(y + dy) * 10000 + x + dx] then return true end
    end end
    return false
  end
  local spots = {}
  for _, room in ipairs(L.rooms) do
    if (room.role == "normal" or room.role == "exit") and room.w >= 5 and room.h >= 5 then
      for y = room.y + 1, room.y + room.h - 2 do
        for x = room.x + 1, room.x + room.w - 2 do
          if L.tiles[y * L.size + x + 1] == 0 and not near(x, y) then spots[#spots + 1] = { x, y } end
        end
      end
    end
  end
  for _ = 1, count do
    if #spots == 0 then return end
    local i = r:int(1, #spots)
    local s = table.remove(spots, i)
    L.traps[#L.traps + 1] = { tx = s[1], ty = s[2], kind = "flames" }
    mark(s[1], s[2])
    -- plus de place collée à cette bouche
    for j = #spots, 1, -1 do
      if math.abs(spots[j][1] - s[1]) <= 1 and math.abs(spots[j][2] - s[2]) <= 1 then table.remove(spots, j) end
    end
  end
end

return flames

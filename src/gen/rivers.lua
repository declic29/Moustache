-- src/gen/rivers.lua — Rivières de la jungle (06/12/2026, planche du développeur avec piranhas).
-- Une rivière coule du mur du haut au mur du bas d'une salle : 2 cases d'eau entre deux berges
-- (une case de chaque côté, couvertes de rochers et de feuillages, sur lesquelles rien n'est posé).
-- L'eau se traverse à gué, plus lentement ; les piranhas qui y vivent sont créés au chargement
-- (src/game/dangers.lua) à partir de la rivière : rien d'autre n'est stocké.
-- La rivière ne coupe aucun passage (l'eau est franchissable) : l'accessibilité ne change pas.
-- Lua pur, appelé après les gouffres et avant les dalles et le peuplement.
local grid = require("src.gen.grid")

local rivers = {}

local WATER_W = 2
local MIN_W, MIN_H = 6, 4   -- sol + berge + 2 cases d'eau + berge + sol ; au moins 4 cases de haut
local MAX_H = 11            -- hauteur de l'image de la rivière (176 px)

function rivers.place(r, L, count)
  L.rivers = {}
  if not count or count <= 0 then return true end
  local size, tiles = L.size, L.tiles
  local reserved = {}
  local function key(x, y) return y * size + x + 1 end
  reserved[key(L.treasure.tx, L.treasure.ty)] = true
  for _, lk in ipairs(L.locks) do reserved[key(lk.tx, lk.ty)] = true end
  local chasm_room = {}
  for _, c in ipairs(L.chasms or {}) do chasm_room[c.room] = true end

  -- Colonnes possibles (berge gauche) : berges et eau sur du sol libre, du haut en bas de la salle
  local function columns(room)
    local list = {}
    for a = room.x + 1, room.x + room.w - 3 - WATER_W do
      local ok = true
      for y = room.y, room.y + room.h - 1 do
        for x = a, a + WATER_W + 1 do
          if tiles[key(x, y)] ~= grid.FLOOR or reserved[key(x, y)] then ok = false end
        end
      end
      if ok then list[#list + 1] = a end
    end
    return list
  end

  local hosts = {}
  for i, room in ipairs(L.rooms) do
    if (room.role == "normal" or room.role == "exit") and not chasm_room[i]
       and room.w >= MIN_W and room.h >= MIN_H and room.h <= MAX_H and #columns(room) > 0 then
      hosts[#hosts + 1] = i
    end
  end

  for _ = 1, count do
    if #hosts == 0 then break end
    local id = table.remove(hosts, r:int(1, #hosts))
    local room = L.rooms[id]
    local a = r:pick(columns(room))
    for y = room.y, room.y + room.h - 1 do
      for x = a + 1, a + WATER_W do tiles[key(x, y)] = grid.WATER end
    end
    L.rivers[#L.rivers + 1] = { room = id, x = a + 1, y = room.y, w = WATER_W, h = room.h }
  end
  return true
end

-- Cases à laisser libres : l'eau et les deux berges
function rivers.tiles(L)
  local list = {}
  for _, rv in ipairs(L.rivers or {}) do
    for y = rv.y, rv.y + rv.h - 1 do
      for x = rv.x - 1, rv.x + rv.w do list[#list + 1] = { x, y } end
    end
  end
  return list
end

return rivers

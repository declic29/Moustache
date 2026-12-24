-- src/save/temple_codec.lua — Conversion temple généré ↔ données sauvegardables (SAVE_SYSTEM.md §4.3).
-- La STRUCTURE est stockée (tuiles compressées + entités) : un temple découvert n'est jamais
-- régénéré, même si le générateur change (GAME_RULES.md §3.3). Lua pur (compression via le backend).
local temple_codec = {}

-- Champs d'entités conservés (les couloirs du squelette ne servent qu'à la génération)
local ENTITY_FIELDS = { "exits", "doors", "locks", "secrets", "gold", "chests", "relics", "traps", "creatures",
                        "plates", "vaults", "chasms", "rivers" }

local function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do out[k] = copy(x) end -- copie profonde : l'ordre est sans effet
  return out
end

local function pack_tiles(tiles)
  local parts = {}
  for i = 1, #tiles, 4096 do
    local chunk = {}
    for k = i, math.min(i + 4095, #tiles) do chunk[#chunk + 1] = string.char(tiles[k]) end
    parts[#parts + 1] = table.concat(chunk)
  end
  return table.concat(parts)
end

local function unpack_tiles(raw)
  local tiles = {}
  for i = 1, #raw do tiles[i] = raw:byte(i) end
  return tiles
end

function temple_codec.encode(t, backend)
  local rooms = {}
  for i, r in ipairs(t.rooms) do
    rooms[i] = { id = r.id, x = r.x, y = r.y, w = r.w, h = r.h, role = r.role }
  end
  local exits = {}
  for i, e in ipairs(t.exits) do
    exits[i] = { id = e.id, room = e.room, side = e.side, tx = e.tx, ty = e.ty }
  end
  local data = {
    seed = t.seed, generator_version = t.generator_version, difficulty = t.difficulty,
    attempt = t.attempt, size = t.size,
    tiles = backend.compress(pack_tiles(t.tiles)),
    rooms = rooms,
    entrance = copy(t.entrance),
    treasure = copy(t.treasure), treasure_room = t.treasure_room,
    collapse_plan = copy(t.collapse_plan),
    bonus = t.bonus,               -- labyrinthe bonus (16/12/2026)
    pyramid = copy(t.pyramid),     -- intérieur de la pyramide (23/12/2026)
    world = t.world,
  }
  for _, f in ipairs(ENTITY_FIELDS) do
    if f ~= "exits" then data[f] = copy(t[f]) end
  end
  data.exits = exits
  return data
end

function temple_codec.decode(data, backend)
  local raw = backend.decompress(data.tiles)
  if not raw or #raw ~= data.size * data.size then
    return nil, "tuiles illisibles ou de taille incorrecte"
  end
  local t = copy(data)
  t.tiles = unpack_tiles(raw)
  t.w, t.h = data.size, data.size
  return t
end

-- Masque des cases explorées : chaîne d'octets 0/1 compressée
function temple_codec.encode_mask(mask, size, backend)
  local bytes = {}
  for i = 1, size * size do bytes[i] = mask[i] and "\1" or "\0" end
  return backend.compress(table.concat(bytes))
end

function temple_codec.decode_mask(text, size, backend)
  local mask = {}
  local raw = text and backend.decompress(text)
  if raw and #raw == size * size then
    for i = 1, #raw do if raw:byte(i) == 1 then mask[i] = true end end
  end
  return mask
end

return temple_codec

-- src/render/assets.lua — Chargement des planches graphiques d'un biome.
-- Si un PNG est absent, la planche provisoire est dessinée par le code (placeholder_art.lua) :
-- le jeu fonctionne toujours, et un graphiste peut remplacer les PNG un par un.
local art = require("src.render.placeholder_art")
local log = require("src.core.log")

local assets = {}

local cache = {}

local GENERATORS = { tiles = art.tiles, objects = art.objects, hero = art.hero }

local function load_image(path, kind)
  local image
  if love.filesystem.getInfo(path, "file") then
    image = love.graphics.newImage(path)
  else
    log.warn("Graphisme absent (%s) : planche provisoire générée", path)
    image = love.graphics.newImage(GENERATORS[kind]())
  end
  image:setFilter("nearest", "nearest")
  return image
end

-- Retourne { def, tiles, objects, hero, quad(sheet, col, row, w, h) }
function assets.biome(name)
  if cache[name] then return cache[name] end
  local def = require("data.tilesets." .. name)
  local set = { def = def, quads = {} }
  for kind, path in pairs(def.images) do -- chargement : ordre sans effet
    set[kind] = load_image(path, kind)
  end
  local ts = def.tile_size
  function set.quad(sheet, col, row, w, h)
    local key = sheet .. ":" .. col .. ":" .. row .. ":" .. (w or ts) .. ":" .. (h or ts)
    local q = set.quads[key]
    if not q then
      local img = set[sheet]
      local qw, qh = w or ts, h or ts
      q = love.graphics.newQuad(col * qw, row * qh, qw, qh, img:getDimensions())
      set.quads[key] = q
    end
    return q
  end
  -- Quad défini en pixels (éléments plus grands qu'une case : arbres)
  function set.quad_px(sheet, x, y, w, h)
    local key = sheet .. "@" .. x .. ":" .. y .. ":" .. w .. ":" .. h
    local q = set.quads[key]
    if not q then
      q = love.graphics.newQuad(x, y, w, h, set[sheet]:getDimensions())
      set.quads[key] = q
    end
    return q
  end
  set.light = love.graphics.newImage(art.light(64))
  set.light:setFilter("nearest", "nearest")
  cache[name] = set
  return set
end

return assets

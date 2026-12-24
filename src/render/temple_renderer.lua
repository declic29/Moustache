-- src/render/temple_renderer.lua — Rendu complet d'une carte (temple généré ou carte de test) :
-- tuiles, torches, éléments du temple, héros, tri en profondeur, éclairage.
-- Ne modifie jamais l'état du jeu (CLAUDE.md §4).
local display = require("src.platform.display")
local assets = require("src.render.assets")
local Tilemap = require("src.render.tilemap")
local Lighting = require("src.render.lighting")
local CharacterSprite = require("src.render.character_sprite")
local game_cfg = require("data.game")
local dcfg = require("data.dangers")
local bit = require("bit")

local TempleRenderer = {}
TempleRenderer.__index = TempleRenderer

-- Direction du joueur (1=E … 8=NE) → rangée de la planche du héros et miroir
local HERO_DIR = {
  { "E", false }, { "SE", false }, { "S", false }, { "SE", true },
  { "E", true }, { "NE", true }, { "N", false }, { "NE", false },
}

function TempleRenderer.new(map, temple, biome)
  local self = setmetatable({}, TempleRenderer)
  self.set = assets.biome(biome or "jungle")
  self.character = CharacterSprite.load(game_cfg.player_character or "hero")
  self.map, self.temple = map, temple
  self.tilemap = Tilemap.new(map, self.set)
  self.lighting = Lighting.new(self.set.light)
  self.time = 0
  self:place_bones()
  self:place_waterfall()
  self:place_props()
  self:place_grass()
  self:place_branches()
  self:load_bridges()
  self:load_rivers()
  self:load_collapse()
  -- Coffre animé
  self.chest_opened_at = {}
  self.key_chest_opened_at = {}
  -- Piège à loup animé (planche du développeur) : 12 images de 21×16 en une rangée
  if love.filesystem.getInfo("assets/gfx/bear_trap.png", "file") then
    self.bear_image = love.graphics.newImage("assets/gfx/bear_trap.png")
    self.bear_image:setFilter("nearest", "nearest")
    local iw, ih = self.bear_image:getDimensions()
    self.bear_w, self.bear_h = iw / 12, ih
    self.bear_quads = {}
    for i = 1, 12 do self.bear_quads[i] = love.graphics.newQuad((i - 1) * self.bear_w, 0, self.bear_w, ih, iw, ih) end
  end
  -- Serpent animé (planche du développeur)
  local ok_snake, snake = pcall(require, "data.creatures.snake")
  if ok_snake and love.filesystem.getInfo(snake.image, "file") then
    self.snake_def = snake
    self.snake_image = love.graphics.newImage(snake.image)
    self.snake_image:setFilter("nearest", "nearest")
    self.snake_quads = {}
    local L = snake.layout
    local iw, ih = self.snake_image:getDimensions()
    for name, row in pairs(L.rows) do
      self.snake_quads[name] = {}
      for f = 1, row.frames do
        self.snake_quads[name][f] = love.graphics.newQuad((f - 1) * L.cell_w, row.row * L.cell_h, L.cell_w, L.cell_h, iw, ih)
      end
    end
  end
  -- Scorpion animé (planche du développeur, 16/12/2026)
  local ok_sc, sc = pcall(require, "data.creatures.scorpion")
  if ok_sc and love.filesystem.getInfo(sc.image, "file") then
    self.scorpion_def = sc
    self.scorpion_image = love.graphics.newImage(sc.image)
    self.scorpion_image:setFilter("nearest", "nearest")
    self.scorpion_quads = {}
    local L = sc.layout
    local iw, ih = self.scorpion_image:getDimensions()
    for name, row in pairs(L.rows) do
      self.scorpion_quads[name] = {}
      for f = 1, row.frames do
        self.scorpion_quads[name][f] = love.graphics.newQuad((f - 1) * L.cell_w, row.row * L.cell_h, L.cell_w, L.cell_h, iw, ih)
      end
    end
  end
  -- Squelette animé, monstre des donjons (planche du développeur, 17/12/2026)
  local ok_sk, sk = pcall(require, "data.creatures.skeleton")
  if ok_sk and love.filesystem.getInfo(sk.image, "file") then
    self.skeleton_def = sk
    self.skeleton_image = love.graphics.newImage(sk.image)
    self.skeleton_image:setFilter("nearest", "nearest")
    self.skeleton_quads = {}
    local L = sk.layout
    local iw, ih = self.skeleton_image:getDimensions()
    for name, row in pairs(L.rows) do
      self.skeleton_quads[name] = {}
      for f = 1, row.frames do
        self.skeleton_quads[name][f] = love.graphics.newQuad((f - 1) * L.cell_w, row.row * L.cell_h, L.cell_w, L.cell_h, iw, ih)
      end
    end
  end
  -- Momie animée, monstre des temples d'Égypte (planche du développeur, 21/12/2026) : dessinée comme le
  -- squelette (draw_skeleton)
  local ok_mu, mu = pcall(require, "data.creatures.mummy")
  if ok_mu and love.filesystem.getInfo(mu.image, "file") then
    self.mummy_def = mu
    self.mummy_image = love.graphics.newImage(mu.image)
    self.mummy_image:setFilter("nearest", "nearest")
    self.mummy_quads = {}
    local L = mu.layout
    local iw, ih = self.mummy_image:getDimensions()
    for name, row in pairs(L.rows) do
      self.mummy_quads[name] = {}
      for f = 1, row.frames do
        self.mummy_quads[name][f] = love.graphics.newQuad((f - 1) * L.cell_w, row.row * L.cell_h, L.cell_w, L.cell_h, iw, ih)
      end
    end
  end
  -- Araignée animée, 2e monstre des donjons (planche du développeur, 18/12/2026)
  local ok_sp, sp = pcall(require, "data.creatures.spider")
  if ok_sp and love.filesystem.getInfo(sp.image, "file") then
    self.spider_def = sp
    self.spider_image = love.graphics.newImage(sp.image)
    self.spider_image:setFilter("nearest", "nearest")
    self.spider_quads = {}
    local L = sp.layout
    local iw, ih = self.spider_image:getDimensions()
    for name, row in pairs(L.rows) do
      self.spider_quads[name] = {}
      for f = 1, row.frames do
        self.spider_quads[name][f] = love.graphics.newQuad((f - 1) * L.cell_w, row.row * L.cell_h, L.cell_w, L.cell_h, iw, ih)
      end
    end
  end
  local ca = self.set.def.chest_anim
  if ca and love.filesystem.getInfo(ca.image, "file") then
    self.chest_image = love.graphics.newImage(ca.image)
    self.chest_image:setFilter("nearest", "nearest")
    self.chest_quads = {}
    local iw, ih = self.chest_image:getDimensions()
    local cw, chh = ca.cell_w or ca.cell, ca.cell_h or ca.cell
    for i = 1, math.floor(iw / cw) * math.floor(ih / chh) do
      local col, row = (i - 1) % ca.columns, math.floor((i - 1) / ca.columns)
      self.chest_quads[i] = love.graphics.newQuad(col * cw, row * chh, cw, chh, iw, ih)
    end
  end
  if love.filesystem.getInfo("assets/gfx/map_fragment.png", "file") then
    self.fragment_image = love.graphics.newImage("assets/gfx/map_fragment.png")
    self.fragment_image:setFilter("nearest", "nearest")
  end
  self.garment_images = {}
  for _, g in ipairs(require("data.garments")) do
    if love.filesystem.getInfo(g.icon, "file") then
      self.garment_images[g.id] = love.graphics.newImage(g.icon)
      self.garment_images[g.id]:setFilter("nearest", "nearest")
    end
  end
  -- Jet de flammes (16/12/2026, _sources/traps/make_flames.py) : 6 cases de 16 × 32
  if love.filesystem.getInfo("assets/gfx/flame_jet.png", "file") then
    self.flame_image = love.graphics.newImage("assets/gfx/flame_jet.png")
    self.flame_image:setFilter("nearest", "nearest")
    self.flame_quads = {}
    for i = 0, 5 do self.flame_quads[i + 1] = love.graphics.newQuad(i * 16, 0, 16, 32, 96, 32) end
  end
  local art = self.set.def.artifact
  if art and love.filesystem.getInfo(art.image, "file") then
    self.artifact_image = love.graphics.newImage(art.image)
    self.artifact_image:setFilter("nearest", "nearest")
  end
  self.artifact_float = art and art.float
  if love.filesystem.getInfo("assets/gfx/key_ancient_small.png", "file") then
    self.key_image = love.graphics.newImage("assets/gfx/key_ancient_small.png")
    self.key_image:setFilter("nearest", "nearest")
  end
  -- Clé des sorties (pixel art du développeur, 06/12/2026)
  if love.filesystem.getInfo("assets/gfx/key_exit.png", "file") then
    self.exit_key_image = love.graphics.newImage("assets/gfx/key_exit.png")
    self.exit_key_image:setFilter("nearest", "nearest")
  end
  self.exit_key_image = self.exit_key_image or self.key_image
  self:load_mechanisms()
  self.draw_list = {}   -- réutilisée à chaque image
  self.draw_count = 0
  return self
end

-- Brouillard (06/12/2026) : image d'une case par pixel, blanche là où le chat a déjà vu.
-- explored : table indice de case → true (celle de la scène, persistante).
function TempleRenderer:set_fog(explored, spec)
  local w, h = self.map.w, self.map.h
  self.explored = explored
  self.fog_data = love.image.newImageData(w, h)
  self.fog_data:mapPixel(function() return 0, 0, 0, 1 end)
  for i in pairs(explored) do -- remplissage : ordre sans effet
    local x, y = (i - 1) % w, math.floor((i - 1) / w)
    self.fog_data:setPixel(x, y, 1, 1, 1, 1)
  end
  self.fog_image = love.graphics.newImage(self.fog_data)
  self.fog_image:setFilter("linear", "linear") -- bords adoucis entre zones vues et noir
  self.lighting.fog = { image = self.fog_image, ts = self.set.def.tile_size, dark = spec.dark,
                        explored = spec.explored, cam_x = 0, cam_y = 0 }
  self.fog_dirty = false
end

function TempleRenderer:reveal(i)
  if not self.fog_data then return end
  local w = self.map.w
  self.fog_data:setPixel((i - 1) % w, math.floor((i - 1) / w), 1, 1, 1, 1)
  self.fog_dirty = true
end

-- Case vue (ou pas de brouillard) : les lumières des zones jamais vues restent éteintes
function TempleRenderer:seen(tx, ty)
  return not self.explored or self.explored[ty * self.map.w + tx + 1] == true
end

function TempleRenderer:update(dt)
  self.time = self.time + dt
end

function TempleRenderer:release()
  self.tilemap:release()
end

-- Case visible à l'écran (marge de 2 cases)
local function visible(tx, ty, ts, cam_x, cam_y, vw, vh)
  local x, y = tx * ts - cam_x, ty * ts - cam_y
  return x > -2 * ts and y > -2 * ts and x < vw + ts and y < vh + ts
end

-- Décor d'ossements -------------------------------------------------------------
-- Placement décidé au rendu à partir de la seed du temple et du numéro de salle (hachage) :
-- identique à chaque visite, sans toucher au générateur ni à la sauvegarde.
local function dhash(a, b, c)
  local h = bit.bxor(a * 73856093, b * 19349663, c * 83492791)
  h = bit.bxor(h, bit.rshift(h, 13))
  return bit.band(h * 1274126177, 0x7FFFFFFF)
end

function TempleRenderer:place_bones()
  self.bones = {}
  local spec, t = self.set.def.bones, self.temple
  if not spec or not t or not love.filesystem.getInfo(spec.image, "file") then return end
  self.bones_image = love.graphics.newImage(spec.image)
  self.bones_image:setFilter("nearest", "nearest")
  self.bones_quads = {}
  for i = 1, spec.count do
    self.bones_quads[i] = love.graphics.newQuad((i - 1) * spec.cell_w, 0, spec.cell_w, spec.cell_h,
      self.bones_image:getDimensions())
  end
  -- Cases occupées par un élément du temple (et leurs voisines pour les portes) : jamais d'os dessus
  local w = t.size
  local busy = {}
  local function take(tx, ty) busy[ty * w + tx + 1] = true end
  for _, list in ipairs({ t.gold, t.chests, t.locks, t.traps, t.creatures, t.doors }) do
    for _, e in ipairs(list) do take(e.tx, e.ty) end
  end
  take(t.treasure.tx, t.treasure.ty)
  -- bouts des ponts de corde : leurs poteaux débordent sur le sol
  for _, c in ipairs(t.chasms or {}) do
    local b = c.bridge
    for x = b.tx - 1, b.tx + b.w do take(x, b.ty - 1); take(x, b.ty + b.h) end
  end
  -- rivières : eau et berges (rochers, feuillages)
  for _, rv in ipairs(t.rivers or {}) do
    for y = rv.y, rv.y + rv.h - 1 do
      for x = rv.x - 1, rv.x + rv.w do take(x, y) end
    end
  end
  for _, list in ipairs({ t.plates or {}, t.exits }) do
    for _, e in ipairs(list) do take(e.tx, e.ty) end
  end
  self.decor_busy = busy
  local seed = t.seed or 0
  for id, room in ipairs(t.rooms) do
    local chance = room.role == "secret" and spec.secret_chance or spec.room_chance
    local skip = room.role == "entrance" or room.role == "treasure" or room.role == "vault" or id == t.treasure_room
    if not skip and room.w >= 3 and room.h >= 3 and dhash(seed, id, 1) % 100 < chance then
      -- jusqu'à 6 essais pour une case libre à l'intérieur de la salle (anneau du bord exclu)
      for k = 1, 6 do
        local tx = room.x + 1 + dhash(seed, id, 10 + k) % math.max(1, room.w - 2)
        local ty = room.y + 1 + dhash(seed, id, 20 + k) % math.max(1, room.h - 2)
        if not busy[ty * w + tx + 1] and self.map:get(tx, ty) == 0 then
          take(tx, ty)
          self.bones[#self.bones + 1] = { tx = tx, ty = ty, variant = dhash(seed, id, 3) % spec.count + 1,
                                          flip = dhash(seed, id, 4) % 2 == 1 }
          break
        end
      end
    end
  end
end

-- Herses de pics et dalles de pression --------------------------------------------

function TempleRenderer:load_mechanisms()
  local spec = self.set.def.mechanisms
  self.spike_changed = {} -- case → instant du dernier changement (animation)
  if not spec or not love.filesystem.getInfo(spec.image, "file") then return end
  self.mech_image = love.graphics.newImage(spec.image)
  self.mech_image:setFilter("nearest", "nearest")
  self.mech_quads = {}
  local n = math.floor(self.mech_image:getWidth() / spec.frame_w)
  for i = 1, n do
    self.mech_quads[i] = love.graphics.newQuad((i - 1) * spec.frame_w, 0, spec.frame_w, spec.frame_h,
      self.mech_image:getDimensions())
  end
end

function TempleRenderer:draw_mech(frame, tx, ty, cam_x, cam_y)
  local spec, ts = self.set.def.mechanisms, self.set.def.tile_size
  love.graphics.draw(self.mech_image, self.mech_quads[frame], tx * ts - cam_x, (ty + 1) * ts - spec.frame_h - cam_y)
end

-- Dalles : au niveau du sol (avant le joueur)
function TempleRenderer:draw_plates(cam_x, cam_y, vw, vh)
  local t, st = self.temple, self.state
  if not t or not self.mech_image then return end
  local spec, ts = self.set.def.mechanisms, self.set.def.tile_size
  for _, l in ipairs(t.locks) do
    if l.kind == "plate" and visible(l.tx, l.ty, ts, cam_x, cam_y, vw, vh) then
      self:draw_mech((st and st.levers[l.id]) and spec.plate_down or spec.plate_up, l.tx, l.ty, cam_x, cam_y)
    end
  end
  for i, pl in ipairs(t.plates or {}) do
    if visible(pl.tx, pl.ty, ts, cam_x, cam_y, vw, vh) then
      local down = st and (st.plates_pressed[i] or (pl.kind == "vault" and st.vaults_opened and st.vaults_opened[pl.vault]))
      self:draw_mech(down and spec.plate_down or spec.plate_up, pl.tx, pl.ty, cam_x, cam_y)
    end
  end
end

-- Image des pics selon la case (levés / baissés) et l'animation de transition
function TempleRenderer:spike_frame(tx, ty)
  local spec, map = self.set.def.mechanisms, self.map
  local code = map:get(tx, ty)
  local changed = self.spike_changed[ty * map.w + tx + 1]
  if changed and self.time - changed < spec.spikes_anim then return spec.spikes_half end
  if code == 7 then return spec.spikes_up end
  if code == 8 then return spec.spikes_down end
  return nil
end

-- Cascade animée ------------------------------------------------------------------
-- Une par temple : salle choisie d'après la seed, contre un mur du haut plein (sans ouverture).
function TempleRenderer:place_waterfall()
  local spec, t = self.set.def.waterfall, self.temple
  self.waterfall = nil
  if not spec or not t or not love.filesystem.getInfo(spec.image, "file") then return end
  local map, w = self.map, self.map.w
  local busy = self.decor_busy or {}
  local function load_frames()
    self.waterfall_image = love.graphics.newImage(spec.image)
    self.waterfall_image:setFilter("nearest", "nearest")
    local iw, ih = self.waterfall_image:getDimensions()
    local fw = iw / spec.frames
    self.waterfall_quads = {}
    for i = 1, spec.frames do
      self.waterfall_quads[i] = love.graphics.newQuad((i - 1) * fw, 0, fw, ih, iw, ih)
    end
    return fw, ih
  end
  -- S'il y a une rivière, la cascade est sa source : elle sort du mur au-dessus de l'eau
  for _, rv in ipairs(t.rivers or {}) do
    local ok = true
    for x = rv.x - 1, rv.x + rv.w do
      if map:get(x, rv.y - 1) ~= 1 then ok = false end
    end
    if ok then
      local fw, ih = load_frames()
      self.waterfall = { tx = rv.x, ty = rv.y, w = fw, h = ih, px = (rv.x + rv.w / 2) * self.set.def.tile_size }
      return
    end
  end
  local order = {}
  for id, room in ipairs(t.rooms) do
    if (room.role == "normal" or room.role == "exit") and room.w >= spec.min_room_w and room.h >= 4 then
      order[#order + 1] = { id = id, key = dhash(t.seed or 0, id, 500) }
    end
  end
  table.sort(order, function(a, b) return a.key < b.key end)
  for _, o in ipairs(order) do
    local room = t.rooms[o.id]
    local cx, y = room.x + math.floor(room.w / 2), room.y
    local ok = true
    for x = cx - 2, cx + 2 do
      if map:get(x, y - 1) ~= 1 then ok = false end -- mur plein au-dessus (pas de couloir ni de porte)
    end
    for x = cx - 2, cx + 2 do
      for yy = y, y + 1 do
        if busy[yy * w + x + 1] or map:get(x, yy) ~= 0 then ok = false end
      end
    end
    if ok then
      for x = cx - 2, cx + 2 do
        for yy = y, y + 1 do busy[yy * w + x + 1] = true end
      end
      self.waterfall_image = love.graphics.newImage(spec.image)
      self.waterfall_image:setFilter("nearest", "nearest")
      local iw, ih = self.waterfall_image:getDimensions()
      local fw = iw / spec.frames
      self.waterfall_quads = {}
      for i = 1, spec.frames do
        self.waterfall_quads[i] = love.graphics.newQuad((i - 1) * fw, 0, fw, ih, iw, ih)
      end
      self.waterfall = { tx = cx, ty = y, w = fw, h = ih }
      return
    end
  end
end

function TempleRenderer:draw_waterfall(cam_x, cam_y)
  local wf, spec, ts = self.waterfall, self.set.def.waterfall, self.set.def.tile_size
  local f = math.floor(self.time / spec.frame_time) % spec.frames + 1
  local x = math.floor((wf.px or (wf.tx * ts + ts / 2)) - wf.w / 2 - cam_x)
  -- l'écume touche le sol de la première rangée ; les rochers du bassin débordent un peu dessous
  local y = math.floor((wf.ty + 1) * ts - (wf.h - (spec.base or 0)) - cam_y)
  love.graphics.draw(self.waterfall_image, self.waterfall_quads[f], x, y)
end

-- Gouffres et ponts de corde --------------------------------------------------------
-- Le vide est dessiné par-dessus le sol de la grille ; le pont tangue tant que le chat (ou une
-- créature) est dessus, puis se stabilise. Purement visuel : la collision est dans la grille.

function TempleRenderer:load_bridges()
  self.bridges = {}
  local t, def = self.temple, self.set.def
  if not t or not t.chasms or #t.chasms == 0 or not def.chasm or not def.bridge then return end
  if not love.filesystem.getInfo(def.chasm.image, "file") or not love.filesystem.getInfo(def.bridge.image, "file") then
    return
  end
  local ts = def.tile_size
  -- Paroi de terre (planche du développeur, 07/12/2026) : blocs de 32 × 32 px, la hauteur de la bande
  if def.chasm.dirt and love.filesystem.getInfo(def.chasm.dirt, "file") then
    self.dirt_image = love.graphics.newImage(def.chasm.dirt)
    self.dirt_image:setFilter("nearest", "nearest")
    local dw, dh = self.dirt_image:getDimensions()
    self.dirt_quads = {}
    for i = 0, 7 do self.dirt_quads[i + 1] = love.graphics.newQuad(i * 16, 0, 16, 32, dw, dh) end
  end
  self.chasm_image = love.graphics.newImage(def.chasm.image)
  self.chasm_image:setFilter("nearest", "nearest")
  local cw, chh = self.chasm_image:getDimensions()
  self.chasm_quads = {}
  for i = 1, 4 do self.chasm_quads[i] = love.graphics.newQuad((i - 1) * ts, 0, ts, ts, cw, chh) end
  self.chasm_lip_quad = love.graphics.newQuad(2 * ts, ts - 3, ts, 3, cw, chh) -- rebord de la tuile de vide
  self.bridge_image = love.graphics.newImage(def.bridge.image)
  self.bridge_image:setFilter("nearest", "nearest")
  local iw, ih = self.bridge_image:getDimensions()
  self.bridge_w, self.bridge_h = iw / def.bridge.frames, ih
  self.bridge_quads = {}
  for i = 1, def.bridge.frames do
    self.bridge_quads[i] = love.graphics.newQuad((i - 1) * self.bridge_w, 0, self.bridge_w, ih, iw, ih)
  end
  for _, c in ipairs(t.chasms) do
    self.bridges[#self.bridges + 1] = { chasm = c, b = c.bridge, mode = "idle", since = 0, on = false }
  end
end

local function on_bridge(b, x, y, ts)
  return x >= b.tx * ts and x < (b.tx + b.w) * ts and y >= b.ty * ts - 3 and y < (b.ty + b.h) * ts + 3
end

-- Met à jour l'animation (appelé à chaque image avec la position des pieds du chat)
function TempleRenderer:update_bridges(px, py)
  if #self.bridges == 0 then return 0 end
  local ts, spec = self.set.def.tile_size, self.set.def.bridge
  local bob = 0
  for _, br in ipairs(self.bridges) do
    local cat = on_bridge(br.b, px, py, ts)
    local on = cat
    if not on and self.dangers then
      for _, cr in ipairs(self.dangers.creatures) do
        if on_bridge(br.b, cr.x, cr.y, ts) then on = true break end
      end
    end
    if on and not br.on then br.mode, br.since = "sway", self.time
    elseif not on and br.on then br.mode, br.since = "settle", self.time end
    br.on = on
    local k = math.floor((self.time - br.since) * spec.fps)
    if br.mode == "sway" then
      br.frame = spec.sway[k % #spec.sway + 1]
    elseif br.mode == "settle" and k < #spec.settle then
      br.frame = spec.settle[k + 1]
    else
      br.mode, br.frame = "idle", 1
    end
    if cat then bob = spec.bob[br.frame] or 0 end
  end
  return bob
end

function TempleRenderer:draw_bridges(cam_x, cam_y, vw, vh)
  if #self.bridges == 0 then return end
  local ts = self.set.def.tile_size
  love.graphics.setColor(1, 1, 1, 1)
  for _, br in ipairs(self.bridges) do
    local c = br.chasm
    if visible(c.x, c.y, ts, cam_x, cam_y, vw + c.w * ts, vh) then
      for y = c.y, c.y + c.h - 1 do
        for x = c.x, c.x + c.w - 1 do
          local q = (y == c.y and 1 or 3) + (x % 2)
          if self.dirt_image then q = 3 + (x % 2) end -- vide derrière la paroi de terre
          love.graphics.draw(self.chasm_image, self.chasm_quads[q], x * ts - cam_x, y * ts - cam_y)
        end
      end
      if self.dirt_image then
        -- paroi de terre du bord opposé : bout gauche, milieux (parfois l'arête de poisson), bout droit ;
        -- chaque bloc de 32 px est posé en deux moitiés de 16 px
        local seed = (self.temple and self.temple.seed) or 0
        for x = c.x, c.x + c.w - 1 do
          local half = (x - c.x) % 2
          local q
          if x == c.x then q = 1
          elseif x == c.x + c.w - 1 then q = 6
          else
            local pair = math.floor((x - c.x) / 2)
            local fish = dhash(seed, c.x * 31 + c.y, pair) % 7 == 0
            q = (fish and 7 or 3) + half
          end
          love.graphics.draw(self.dirt_image, self.dirt_quads[q], x * ts - cam_x, c.y * ts - cam_y)
        end
        -- rebord côté joueur (bas de la bande)
        for x = c.x, c.x + c.w - 1 do
          love.graphics.draw(self.chasm_image, self.chasm_lip_quad, x * ts - cam_x, (c.y + c.h) * ts - 3 - cam_y)
        end
      end
      local b = br.b
      local x = math.floor((b.tx + b.w / 2) * ts - self.bridge_w / 2 - cam_x)
      local y = math.floor((b.ty + b.h / 2) * ts - self.bridge_h / 2 - cam_y)
      love.graphics.draw(self.bridge_image, self.bridge_quads[br.frame or 1], x, y)
    end
  end
end

-- Rivières et piranhas -------------------------------------------------------------
-- La rivière est dessinée au sol (l'eau ondule, les berges restent fixes) ; les piranhas nagent
-- dessous (ombre), puis les remous, le bond et la gerbe d'eau suivent leur état (src/game/dangers.lua).

function TempleRenderer:load_rivers()
  local t, def = self.temple, self.set.def
  self.rivers = (t and t.rivers) or {}
  if #self.rivers == 0 or not def.river or not love.filesystem.getInfo(def.river.image, "file") then
    self.rivers = {}
    return
  end
  local rs = def.river
  self.river_image = love.graphics.newImage(rs.image)
  self.river_image:setFilter("nearest", "nearest")
  local iw, ih = self.river_image:getDimensions()
  self.river_fw, self.river_ih = iw / rs.frames, ih
  self.river_quads = {}
  for _, rv in ipairs(self.rivers) do
    local h = math.min(ih, rv.h * def.tile_size)
    local y0 = math.floor((ih - h) / 2)
    local list = {}
    for i = 1, rs.frames do
      list[i] = love.graphics.newQuad((i - 1) * self.river_fw, y0, self.river_fw, h, iw, ih)
    end
    self.river_quads[rv] = list
  end
  local ps = def.piranha
  if ps and love.filesystem.getInfo(ps.image, "file") then
    self.piranha_image = love.graphics.newImage(ps.image)
    self.piranha_image:setFilter("nearest", "nearest")
    local pw, ph = self.piranha_image:getDimensions()
    self.piranha_cw, self.piranha_ch = pw / 8, ph / 2
    self.piranha_quads = {}
    for row = 0, 1 do
      for col = 0, 7 do
        self.piranha_quads[row * 8 + col + 1] = love.graphics.newQuad(col * self.piranha_cw, row * self.piranha_ch,
          self.piranha_cw, self.piranha_ch, pw, ph)
      end
    end
  end
end

-- Image de la planche du piranha posée sur la surface de l'eau en (x, y) (pixels du monde)
function TempleRenderer:draw_piranha_frame(i, x, y, flip, cam_x, cam_y)
  love.graphics.draw(self.piranha_image, self.piranha_quads[i], math.floor(x - cam_x), math.floor(y - cam_y), 0,
    flip and -1 or 1, 1, math.floor(self.piranha_cw / 2), self.piranha_ch)
end

function TempleRenderer:draw_rivers(cam_x, cam_y, vw, vh)
  if #self.rivers == 0 then return end
  local ts, rs = self.set.def.tile_size, self.set.def.river
  local f = math.floor(self.time * rs.fps) % rs.frames + 1
  for _, rv in ipairs(self.rivers) do
    if visible(rv.x, rv.y, ts, cam_x, cam_y, vw + 64, vh + rv.h * ts) then
      local x = math.floor((rv.x + rv.w / 2) * ts - rs.water_center - cam_x)
      love.graphics.setColor(1, 1, 1, 1)
      love.graphics.draw(self.river_image, self.river_quads[rv][f], x, rv.y * ts - cam_y)
    end
  end
  -- ombres des piranhas qui nagent, remous d'annonce
  local dz = self.dangers
  if not dz or not dz.piranhas or not self.piranha_image then return end
  for _, pr in ipairs(dz.piranhas) do
    if pr.state == "lurk" then
      love.graphics.setColor(0.05, 0.16, 0.26, 0.45)
      love.graphics.draw(self.piranha_image, self.piranha_quads[1], math.floor(pr.x - cam_x), math.floor(pr.y - cam_y),
        math.pi / 2 * (pr.vy > 0 and 1 or -1), 0.75, 0.75, math.floor(self.piranha_cw / 2), math.floor(self.piranha_ch * 0.8))
    elseif pr.state == "warn" then
      love.graphics.setColor(1, 1, 1, 1)
      self:draw_piranha_frame(math.floor(pr.state_t * 8) % 2 == 0 and 16 or 15, pr.tx, pr.ty + 5, false, cam_x, cam_y)
    end
  end
  love.graphics.setColor(1, 1, 1, 1)
end

-- Bond et gerbe : triés en profondeur avec le chat
function TempleRenderer:draw_piranha(pr, cam_x, cam_y)
  local spec = dcfg.creatures.piranha
  if pr.state == "jump" then
    local k = math.min(5, math.floor((1 - pr.timer / spec.jump) * 6))
    self:draw_piranha_frame(3 + k, pr.tx, pr.ty + 5, pr.facing < 0, cam_x, cam_y)
  elseif pr.state == "splash" then
    local k = math.min(7, math.floor((1 - pr.timer / spec.splash) * 8))
    self:draw_piranha_frame(9 + k, pr.tx, pr.ty + 5, false, cam_x, cam_y)
  end
end

-- Éléments de décor (data/props.lua) ---------------------------------------------
-- Placement décidé au rendu (seed du temple + numéro de salle) : identique à chaque visite.
-- Au sol : sur l'anneau de bord de la salle, jamais devant une ouverture (couloir, porte).
-- Au mur : sur la rangée du haut, contre le mur.
-- Herbes, buttes, souches et racines (planche du développeur, 07/12/2026) ---------------
-- Décor seulement (aucun effet sur le jeu ni sur la génération), placé avec parcimonie :
-- touffes et buttes d'herbe au sol (triées en profondeur), herbes retombantes accrochées en haut des
-- murs (au-dessus de la face du mur), souches et racines épineuses au pied des murs.

function TempleRenderer:place_grass()
  self.grass = {}
  self.grass_hang = {}
  local spec, t = self.set.def.grass, self.temple
  if not spec or not t or not love.filesystem.getInfo(spec.image, "file") then return end
  local layout = require(spec.layout)
  self.grass_image = love.graphics.newImage(spec.image)
  self.grass_image:setFilter("nearest", "nearest")
  local iw, ih = self.grass_image:getDimensions()
  self.grass_quads, self.grass_size = {}, {}
  for name, rr in pairs(layout) do -- chargement : ordre sans effet
    self.grass_quads[name] = love.graphics.newQuad(rr.x, rr.y, rr.w, rr.h, iw, ih)
    self.grass_size[name] = { rr.w, rr.h }
  end
  local map, w, ts = self.map, self.map.w, self.set.def.tile_size
  local busy = self.decor_busy or {}
  local taken = {}
  local function key(x, y) return y * w + x + 1 end
  local function block(x, y, r)
    r = r or 0
    for dy = -r, r do for dx = -r, r do taken[key(x + dx, y + dy)] = true end end
  end
  for _, tr in ipairs(t.traps or {}) do block(tr.tx, tr.ty, 1) end
  for _, c in ipairs(t.creatures or {}) do block(c.tx, c.ty, 1) end
  for _, list in ipairs({ t.chests or {}, t.plates or {}, t.locks or {}, t.doors or {}, t.gold or {} }) do
    for _, e in ipairs(list) do if e.tx then block(e.tx, e.ty) end end
  end
  block(t.treasure.tx, t.treasure.ty, 1)
  local function free(x, y)
    return map:get(x, y) == 0 and not busy[key(x, y)] and not taken[key(x, y)]
  end
  -- empreinte au sol d'un élément posé en bas au milieu de la case (x, y)
  local function fits(name, x, y)
    local sw = self.grass_size[name][1]
    local x0 = math.floor((x * ts + ts / 2 - sw / 2) / ts)
    local x1 = math.floor((x * ts + ts / 2 + sw / 2 - 1) / ts)
    for xx = x0, x1 do if not free(xx, y) then return false end end
    return true, x0, x1
  end
  local function claim(x0, x1, y)
    for xx = x0, x1 do taken[key(xx, y)] = true end
  end
  local seed = t.seed or 0
  local stumps, thorns = 0, 0
  for id, room in ipairs(t.rooms) do
    if room.role ~= "vault" and room.w >= 3 and room.h >= 3 then
      local area = room.w * room.h
      -- 1) touffe ou butte d'herbe au sol
      if dhash(seed, id, 800) % 1000 < spec.ground_permille then
        local names = spec.small
        if area >= spec.big_area and dhash(seed, id, 801) % 3 == 0 then names = spec.big
        elseif area >= spec.mid_area and dhash(seed, id, 802) % 2 == 0 then names = spec.mid end
        local name = names[dhash(seed, id, 803) % #names + 1]
        for attempt = 1, 12 do
          local x = room.x + dhash(seed, id, 810 + attempt) % room.w
          local y = room.y + dhash(seed, id, 830 + attempt) % room.h
          local ok, x0, x1 = fits(name, x, y)
          if ok then
            claim(x0, x1, y)
            self.grass[#self.grass + 1] = { name = name, tx = x, ty = y, flip = dhash(seed, id, 850) % 2 == 1 }
            break
          end
        end
      end
      -- 2) herbes retombantes en haut du mur du fond (au-dessus de cases de sol libres)
      if dhash(seed, id, 860) % 1000 < spec.hang_permille then
        local n = 1 + dhash(seed, id, 861) % spec.hang_max
        for k = 1, n do
          local x = room.x + dhash(seed, id, 870 + k) % room.w
          local torch = false
          for _, tc in ipairs(self.tilemap.torches or {}) do
            if tc.ty == room.y - 1 and math.abs(tc.tx - x) <= 1 then torch = true end
          end
          if not torch and map:get(x, room.y - 1) == 1 and map:get(x, room.y) == 0 then
            local dup = false
            for _, hg in ipairs(self.grass_hang) do if hg.ty == room.y - 1 and math.abs(hg.tx - x) < 2 then dup = true end end
            if not dup then
              self.grass_hang[#self.grass_hang + 1] = { name = (k % 2 == 1) and "hang_left" or "hang_right",
                                                        tx = x, ty = room.y - 1 }
            end
          end
        end
      end
      -- 3) souche ou racines épineuses au pied du mur du fond (rare)
      local want = (stumps < spec.stumps_max and dhash(seed, id, 880) % 1000 < spec.stump_permille and "stump")
        or (thorns < spec.thorns_max and dhash(seed, id, 881) % 1000 < spec.thorn_permille and "thorns") or nil
      if want then
        for attempt = 1, 8 do
          local x = room.x + dhash(seed, id, 890 + attempt) % room.w
          local y = room.y
          local ok, x0, x1 = fits(want, x, y)
          if ok and map:get(x, y - 1) == 1 then
            claim(x0, x1, y)
            self.grass[#self.grass + 1] = { name = want, tx = x, ty = y, flip = dhash(seed, id, 899) % 2 == 1 }
            if want == "stump" then stumps = stumps + 1 else thorns = thorns + 1 end
            break
          end
        end
      end
    end
  end
end

function TempleRenderer:draw_grass_item(g, cam_x, cam_y)
  local ts = self.set.def.tile_size
  local sw, sh = self.grass_size[g.name][1], self.grass_size[g.name][2]
  local x = math.floor(g.tx * ts + ts / 2 - cam_x)
  local y = math.floor((g.ty + 1) * ts + 1 - cam_y)
  love.graphics.draw(self.grass_image, self.grass_quads[g.name], x, y, 0, g.flip and -1 or 1, 1,
    math.floor(sw / 2), sh)
end

-- Herbes accrochées en haut des murs : par-dessus la face du mur, derrière tout le reste
function TempleRenderer:draw_grass_hang(cam_x, cam_y, vw, vh)
  if not self.grass_hang or #self.grass_hang == 0 then return end
  local ts = self.set.def.tile_size
  love.graphics.setColor(1, 1, 1, 1)
  for _, g in ipairs(self.grass_hang) do
    if visible(g.tx, g.ty, ts, cam_x, cam_y, vw + 32, vh + 32) then
      local sw = self.grass_size[g.name][1]
      love.graphics.draw(self.grass_image, self.grass_quads[g.name],
        math.floor(g.tx * ts + ts / 2 - sw / 2 - cam_x), math.floor(g.ty * ts + 2 - cam_y))
    end
  end
end

-- Branches d'arbre au-dessus des allées (07/12/2026) ------------------------------------

function TempleRenderer:place_branches()
  self.branches = {}
  local spec, t = self.set.def.branches, self.temple
  if not spec or not t or not love.filesystem.getInfo(spec.image, "file") then return end
  self.branch_image = love.graphics.newImage(spec.image)
  self.branch_image:setFilter("nearest", "nearest")
  local iw, ih = self.branch_image:getDimensions()
  self.branch_quads = {}
  for i = 1, spec.count do
    self.branch_quads[i] = love.graphics.newQuad((i - 1) * spec.cell_w, 0, spec.cell_w, spec.cell_h, iw, ih)
  end
  -- cases interdites sous une branche : ce qu'on doit toujours voir
  local map, w = self.map, self.map.w
  local ts = self.set.def.tile_size
  local forbid = {}
  local function no(x, y, r)
    r = r or 0
    for dy = -r, r do
      for dx = -r, r do forbid[(y + dy) * w + (x + dx) + 1] = true end
    end
  end
  for _, tr in ipairs(t.traps or {}) do no(tr.tx, tr.ty) end
  for _, c in ipairs(t.creatures or {}) do no(c.tx, c.ty, 1) end
  for _, list in ipairs({ t.chests or {}, t.plates or {}, t.locks or {}, t.doors or {} }) do
    for _, e in ipairs(list) do if e.tx then no(e.tx, e.ty) end end
  end
  no(t.treasure.tx, t.treasure.ty, 1)
  for _, ex in ipairs(t.exits or {}) do no(ex.tx, ex.ty, 1) end
  if t.entrance then no(t.entrance.tx, t.entrance.ty, 1) end
  if t.pyramid then -- pyramide : rien sur les leviers, le coffre, le mur fragile ni devant la porte
    for _, l in ipairs(t.pyramid.levers) do no(l.tx, l.ty, 1) end
    no(t.pyramid.chest.tx, t.pyramid.chest.ty, 2)
    for _, c in ipairs(t.pyramid.wall) do no(c[1], c[2], 1) end
  end
  local seed = t.seed or 0
  for id, room in ipairs(t.rooms) do
    if #self.branches >= spec.max then break end
    if room.role ~= "vault" and room.role ~= "secret" and room.w >= spec.min_room and room.h >= 3
       and dhash(seed, id, 700) % 1000 < spec.per_room_permille then
      for attempt = 1, 24 do
        local v = dhash(seed, id, 710 + attempt) % spec.count + 1
        local flip = dhash(seed, id, 720 + attempt) % 2 == 1
        local ax = room.x + dhash(seed, id, 730 + attempt) % room.w
        local ay = room.y + dhash(seed, id, 740 + attempt) % room.h
        -- empreinte : cases couvertes par l'image posée en bas au milieu de (ax, ay)
        local x0 = math.floor((ax * ts + ts / 2 - spec.cell_w / 2) / ts)
        local x1 = math.floor((ax * ts + ts / 2 + spec.cell_w / 2 - 1) / ts)
        local y0 = math.floor(((ay + 1) * ts - spec.cell_h - spec.lift) / ts)
        local ok, floor = map:get(ax, ay) == 0, 0
        for y = y0, ay do
          for x = x0, x1 do
            if forbid[y * w + x + 1] then ok = false end
            if map:get(x, y) == 0 then floor = floor + 1 end
          end
        end
        -- au-dessus du labyrinthe, pas d'une autre branche
        for _, b in ipairs(self.branches) do
          if math.abs(b.tx - ax) < 6 and math.abs(b.ty - ay) < 4 then ok = false end
        end
        if ok and floor >= 4 then
          self.branches[#self.branches + 1] = { tx = ax, ty = ay, v = v, flip = flip, alpha = 1,
                                                x0 = x0, x1 = x1, y0 = y0, y1 = ay }
          break
        end
      end
    end
  end
end

-- Position d'écran d'une branche (avec le décalage de hauteur)
function TempleRenderer:branch_xy(b, cam_x, cam_y, vw, vh)
  local spec, ts = self.set.def.branches, self.set.def.tile_size
  local wx, wy = b.tx * ts + ts / 2, (b.ty + 1) * ts
  local sx, sy = wx - cam_x, wy - cam_y
  local px = (sx - vw / 2) * spec.parallax
  local py = (sy - vh / 2) * spec.parallax
  return sx + px, sy + py - spec.lift, sx, sy
end

function TempleRenderer:draw_branch_shadows(cam_x, cam_y, vw, vh)
  if not self.branches or #self.branches == 0 then return end
  local spec = self.set.def.branches
  local lg = love.graphics
  for _, b in ipairs(self.branches) do
    if visible(b.tx, b.ty, self.set.def.tile_size, cam_x, cam_y, vw + spec.cell_w, vh + spec.cell_h) then
      local _, _, sx, sy = self:branch_xy(b, cam_x, cam_y, vw, vh)
      lg.setColor(0, 0, 0, spec.shadow)
      -- ombre aplatie sur le sol, sous la branche
      lg.draw(self.branch_image, self.branch_quads[b.v], math.floor(sx), math.floor(sy), 0,
        b.flip and -1 or 1, 0.45, spec.cell_w / 2, spec.cell_h)
    end
  end
  lg.setColor(1, 1, 1, 1)
end

function TempleRenderer:draw_branches(px, py, cam_x, cam_y, vw, vh, dt)
  if not self.branches or #self.branches == 0 then return end
  local spec, ts = self.set.def.branches, self.set.def.tile_size
  local lg = love.graphics
  -- silhouette du chat à l'écran (pieds en px, py ; environ 16 × 24 px)
  local cx0, cx1, cy0, cy1 = px - cam_x - 8, px - cam_x + 8, py - cam_y - 24, py - cam_y
  for _, b in ipairs(self.branches) do
    local x, y = self:branch_xy(b, cam_x, cam_y, vw, vh)
    -- le chat dessous (les images se recouvrent, avec une marge) : la branche devient transparente
    local m = 4
    local under = cx1 > x - spec.cell_w / 2 + m and cx0 < x + spec.cell_w / 2 - m
      and cy1 > y - spec.cell_h + m and cy0 < y - m
    local target = under and spec.fade or 1
    b.alpha = b.alpha + (target - b.alpha) * math.min(1, (dt or 0.016) * 8)
    if visible(b.tx, b.ty, ts, cam_x, cam_y, vw + spec.cell_w, vh + spec.cell_h) then
      lg.setColor(1, 1, 1, b.alpha)
      lg.draw(self.branch_image, self.branch_quads[b.v], math.floor(x), math.floor(y), 0,
        b.flip and -1 or 1, 1, spec.cell_w / 2, spec.cell_h)
    end
  end
  lg.setColor(1, 1, 1, 1)
end

function TempleRenderer:place_props()
  self.props = {}
  self.ground_props = {} -- à plat sur le sol, toujours sous le chat (donjons, 17/12/2026)
  -- décor du biome (data/tilesets/<biome>.lua, champ props ; jungle : data/props.lua)
  local ok, pdef = pcall(require, self.set.def.props or "data.props")
  local t = self.temple
  if not ok or not t or not love.filesystem.getInfo(pdef.image, "file") then return end
  self.props_def = pdef
  self.props_image = love.graphics.newImage(pdef.image)
  self.props_image:setFilter("nearest", "nearest")
  self.props_quads = {}
  local iw, ih = self.props_image:getDimensions()
  local names = {}
  for name, r in pairs(pdef.layout) do
    self.props_quads[name] = love.graphics.newQuad(r.x, r.y, r.w, r.h, iw, ih)
    names[#names + 1] = name
  end
  table.sort(names) -- ordre stable (le tirage ne dépend pas de l'ordre de pairs)
  local floor_names, wall_names, ground_names = {}, {}, {}
  for _, name in ipairs(names) do
    local d = pdef.defs[name]
    if d then
      for _ = 1, d.weight or 1 do
        if d.place == "wall" then wall_names[#wall_names + 1] = name
        elseif d.place == "ground" then ground_names[#ground_names + 1] = name
        else floor_names[#floor_names + 1] = name end
      end
    end
  end
  local map, w = self.map, self.map.w
  local busy = self.decor_busy or {}
  if t.pyramid then -- pyramide : aucun décor sur les leviers et leurs dalles, ni autour du coffre (23/12/2026)
    local function mark(cx, cy, r)
      for dy = -r, r do for dx = -r, r do busy[(cy + dy) * w + (cx + dx) + 1] = true end end
    end
    for _, l in ipairs(t.pyramid.levers) do mark(l.tx, l.ty, 1) end
    mark(t.pyramid.chest.tx, t.pyramid.chest.ty, 2)
  end
  local function free(x, y) return not busy[y * w + x + 1] and map:get(x, y) == 0 end
  -- une case de l'anneau ne doit toucher aucune ouverture vers l'extérieur de la salle
  local function near_opening(room, x, y)
    for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } }) do
      local nx, ny = x + d[1], y + d[2]
      local inside = nx >= room.x and ny >= room.y and nx < room.x + room.w and ny < room.y + room.h
      if not inside and not map:is_solid(nx, ny) then return true end
      if not inside and map:get(nx, ny) ~= 1 then return true end -- porte, herse, mur secret…
    end
    return false
  end
  local seed = t.seed or 0
  for id, room in ipairs(t.rooms) do
    if room.role ~= "vault" and room.w >= 3 and room.h >= 3 then
      local area = room.w * room.h
      local maxn = area >= pdef.big_room_area and pdef.per_room[2] or pdef.per_room[2] - 1
      local n = pdef.per_room[1] + dhash(seed, id, 300) % (maxn - pdef.per_room[1] + 1)
      local ring = {}
      for x = room.x, room.x + room.w - 1 do
        ring[#ring + 1] = { x, room.y, "top" }
        ring[#ring + 1] = { x, room.y + room.h - 1, "bottom" }
      end
      for y = room.y + 1, room.y + room.h - 2 do
        ring[#ring + 1] = { room.x, y, "side" }
        ring[#ring + 1] = { room.x + room.w - 1, y, "side" }
      end
      local placed = 0
      for k = 1, 24 do
        if placed >= n then break end
        local c = ring[dhash(seed, id, 310 + k) % #ring + 1]
        local x, y = c[1], c[2]
        if free(x, y) and not near_opening(room, x, y) then
          local wall = c[3] == "top" and dhash(seed, id, 330 + k) % 3 == 0 and #wall_names > 0
          local list = wall and wall_names or floor_names
          local name = list[dhash(seed, id, 350 + k) % #list + 1]
          -- toile d'araignée : dans le coin du mur du haut (17/12/2026)
          local corner = pdef.defs[name].corner
          if corner then
            x = corner == "left" and room.x or room.x + room.w - 1
            if not free(x, y) or near_opening(room, x, y) then corner = nil; name = floor_names[1] end
          end
          busy[y * w + x + 1] = true
          -- les voisines restent libres : pas deux objets collés
          busy[y * w + x + 2] = true; busy[y * w + x] = true
          self.props[#self.props + 1] = { tx = x, ty = y, name = name, def = pdef.defs[name],
                                          flip = dhash(seed, id, 370 + k) % 2 == 1 and pdef.defs[name].place ~= "wall" }
          placed = placed + 1
        end
      end
      -- éléments à plat au milieu de la salle (toute leur surface sur des cases libres)
      local gp = pdef.ground_per_room
      if gp and #ground_names > 0 and room.w >= 4 and room.h >= 4 then
        local ng = gp[1] + dhash(seed, id, 400) % (gp[2] - gp[1] + 1)
        local done = 0
        for k = 1, 16 do
          if done >= ng then break end
          local name = ground_names[dhash(seed, id, 410 + k) % #ground_names + 1]
          local r = pdef.layout[name]
          local cw, ch = math.ceil(r.w / 16), math.ceil(r.h / 16)
          local x = room.x + 1 + dhash(seed, id, 430 + k) % math.max(1, room.w - 2)
          local y = room.y + 1 + dhash(seed, id, 450 + k) % math.max(1, room.h - 2)
          local ok_cells = true
          local x0, y0 = x - math.floor((cw - 1) / 2), y - ch + 1
          for yy = y0, y do
            for xx = x0, x0 + cw - 1 do
              if xx <= room.x - 1 or xx >= room.x + room.w or yy < room.y or not free(xx, yy) then ok_cells = false end
            end
          end
          if ok_cells then
            for yy = y0, y do
              for xx = x0, x0 + cw - 1 do busy[yy * w + xx + 1] = true end
            end
            self.ground_props[#self.ground_props + 1] = { tx = x, ty = y, name = name, def = pdef.defs[name],
                                                          flip = dhash(seed, id, 470 + k) % 2 == 1 }
            done = done + 1
          end
        end
      end
    end
  end
end

-- Décor à plat (cercle magique, dalles, ossements) : au niveau du sol, sous le chat
function TempleRenderer:draw_ground_props(cam_x, cam_y, vw, vh)
  if not self.ground_props or #self.ground_props == 0 then return end
  local ts = self.set.def.tile_size
  love.graphics.setColor(1, 1, 1, 1)
  for _, p in ipairs(self.ground_props) do
    if visible(p.tx, p.ty, ts, cam_x, cam_y, vw + 32, vh + 32) then self:draw_prop(p, cam_x, cam_y) end
  end
end

function TempleRenderer:draw_prop(p, cam_x, cam_y)
  local r = self.props_def.layout[p.name]
  local ts = self.set.def.tile_size
  if p.def.corner then
    -- toile d'angle : accrochée au coin du mur du haut, elle descend sur la face du mur et le sol
    local x = p.def.corner == "left" and p.tx * ts or (p.tx + 1) * ts - r.w
    love.graphics.draw(self.props_image, self.props_quads[p.name], math.floor(x - cam_x), math.floor(p.ty * ts - 7 - cam_y))
    return
  end
  local x = math.floor(p.tx * ts + ts / 2 - cam_x)
  local y = math.floor((p.ty + 1) * ts - (p.def.place == "wall" and 2 or 1) - cam_y)
  love.graphics.draw(self.props_image, self.props_quads[p.name], x, y, 0, p.flip and -1 or 1, 1,
    math.floor(r.w / 2), r.h)
end

-- Au niveau du sol, comme les pièges : le joueur passe toujours devant
function TempleRenderer:draw_bones(cam_x, cam_y, vw, vh)
  if #self.bones == 0 then return end
  local spec, ts = self.set.def.bones, self.set.def.tile_size
  for _, b in ipairs(self.bones) do
    if visible(b.tx, b.ty, ts, cam_x, cam_y, vw, vh) then
      local x = math.floor(b.tx * ts + ts / 2 - cam_x)
      local y = math.floor(b.ty * ts + ts - 1 - cam_y)
      love.graphics.draw(self.bones_image, self.bones_quads[b.variant], x, y, 0, b.flip and -1 or 1, 1,
        math.floor(spec.cell_w / 2), spec.cell_h)
    end
  end
end

-- Liste de dessin triée par profondeur (pied des éléments) -----------------------

function TempleRenderer:push(sort_y, kind, a, b, c)
  self.draw_count = self.draw_count + 1
  local e = self.draw_list[self.draw_count]
  if not e then
    e = {}
    self.draw_list[self.draw_count] = e
  end
  e.sort, e.kind, e.a, e.b, e.c = sort_y, kind, a, b, c
end

local function by_depth(u, v)
  if u.sort ~= v.sort then return u.sort < v.sort end
  return u.kind < v.kind
end


function TempleRenderer:collect(player_x, player_y, player, cam_x, cam_y, vw, vh)
  self.draw_count = 0
  local t, ts = self.temple, self.set.def.tile_size
  local st = self.state -- état de visite (src/game/temple_state.lua), facultatif
  if t then
    for i, g in ipairs(t.gold) do
      if not (st and (st.gold_taken[i] or (st.gold_lost and st.gold_lost[i]))) and visible(g.tx, g.ty, ts, cam_x, cam_y, vw, vh) then
        -- pièces d'une salle au trésor ouverte : clignotent pendant les dernières secondes
        local hide = false
        if st and g.vault and st.vault_timers and st.vault_timers[g.vault] then
          local left = st.vault_timers[g.vault]
          if left < require("data.interactions").vault_warn then
            hide = math.floor(self.time * (left < 2 and 12 or 6)) % 2 == 0
          end
        end
        if not hide then self:push(g.ty * ts + 12, "coin", g.tx, g.ty) end
      end
    end
    for i, c in ipairs(t.chests) do
      if visible(c.tx, c.ty, ts, cam_x, cam_y, vw, vh) then
        if self.chest_image then
          self:push(c.ty * ts + 14, "chest_anim", c.tx, c.ty, i)
        else
          self:push(c.ty * ts + 14, (st and st.chests_opened[i]) and "chest_open" or "chest", c.tx, c.ty)
        end
      end
    end
    -- Fragment de carte : sort du coffre qui vient de s'ouvrir et flotte au-dessus
    if st and self.fragment_image and st.fragment_waiting and st:fragment_waiting() then
      local c = t.chests[st.fragment_chest]
      if visible(c.tx, c.ty, ts, cam_x, cam_y, vw, vh) then self:push(c.ty * ts + 15, "fragment", c.tx, c.ty) end
    end
    -- Vêtement du chat : même chose (data/garments.lua)
    if st and st.garment_waiting and st:garment_waiting() and self.garment_images[st.garment.id] then
      local c = t.chests[st.garment_chest]
      if visible(c.tx, c.ty, ts, cam_x, cam_y, vw, vh) then self:push(c.ty * ts + 15, "garment", c.tx, c.ty) end
    end
    for i_lock, l in ipairs(t.locks) do
      if visible(l.tx, l.ty, ts, cam_x, cam_y, vw, vh) then
        if l.kind == "key" and self.chest_image and st then
          -- coffre de la clé (même animation que les autres coffres), puis clé qui sort et flotte
          self:push(l.ty * ts + 14, "key_chest", l, i_lock)
          if st:key_waiting(i_lock) then self:push(l.ty * ts + 15, "key_float", l) end
        elseif l.kind == "key" then
          if not (st and st.keys[l.id]) then self:push(l.ty * ts + 13, "key", l.tx, l.ty) end
        elseif l.kind == "lever" then -- les dalles de verrou sont dessinées au sol (draw_plates)
          self:push(l.ty * ts + 13, (st and st.levers[l.id]) and "lever_down" or "lever", l.tx, l.ty)
        end
      end
    end
    local dz = self.dangers -- pièges et créatures vivants (Mission 07), sinon marqueurs fixes
    if dz then
      for _, cr in ipairs(dz.creatures) do
        if visible(math.floor(cr.x / ts), math.floor(cr.y / ts), ts, cam_x, cam_y, vw, vh) then
          self:push(cr.y + cr.hh, "creature_live", cr)
        end
      end
      for _, tr in ipairs(dz.traps) do
        if visible(tr.tx, tr.ty, ts, cam_x, cam_y, vw, vh) then
          if tr.kind == "spikes" and self.mech_image then
            local spec = self.set.def.mechanisms
            local f = tr.state == "on" and spec.spikes_up or tr.state == "warn" and spec.spikes_half or spec.spikes_down
            self:push(tr.ty * ts + 15, "spikes", tr.tx, tr.ty, f)
          elseif tr.kind == "bear_trap" and self.bear_image then
            self:push(tr.ty * ts + 14, "bear_trap", tr)
          elseif tr.kind == "flames" and tr.state == "on" and not tr.off then
            self:push(tr.ty * ts + 15, "flame", tr.tx, tr.ty)
          end
        end
      end
    else
      for _, e in ipairs(t.creatures) do
        if visible(e.tx, e.ty, ts, cam_x, cam_y, vw, vh) then self:push(e.ty * ts + 13, "creature", e.tx, e.ty, e.kind) end
      end
    end
    if self.mech_image then
      -- Herses de pics (verrous à dalle) et pics des pièges qui se referment : triés en profondeur
      for _, d in ipairs(t.doors) do
        if d.kind == "spikes" and visible(d.tx, d.ty, ts, cam_x, cam_y, vw, vh) then
          local f = self:spike_frame(d.tx, d.ty)
          if f then self:push(d.ty * ts + 15, "spikes", d.tx, d.ty, f) end
        end
      end
      for _, pl in ipairs(t.plates or {}) do
        if pl.kind == "trap" then
          for _, c in ipairs(pl.spikes) do
            if visible(c[1], c[2], ts, cam_x, cam_y, vw, vh) then
              local f = self:spike_frame(c[1], c[2])
              if f then self:push(c[2] * ts + 15, "spikes", c[1], c[2], f) end
            end
          end
        end
      end
    end
    -- Éboulements : tas de rochers (permanents) et animation de la chute
    if self.collapse_image then
      local mw = self.map.w
      for i in pairs(self.tilemap.rubble) do -- liste triée ensuite par profondeur : ordre sans effet
        local tx, ty = (i - 1) % mw, math.floor((i - 1) / mw)
        if visible(tx, ty, ts, cam_x, cam_y, vw, vh) then self:push(ty * ts + 15, "rubble_pile", tx, ty) end
      end
      local spec = self.set.def.collapse
      for k = #self.collapse_anims, 1, -1 do
        local a = self.collapse_anims[k]
        local f = spec.fall[1] + math.floor((self.time - a.t0) * spec.fps)
        if f > spec.fall[2] then
          table.remove(self.collapse_anims, k)
        elseif visible(a.tx, a.ty, ts, cam_x, cam_y, vw, vh) then
          self:push(a.ty * ts + 15.5, "collapse_anim", a.tx, a.ty, f)
        end
      end
    end
    -- Piranhas qui jaillissent (devant ou derrière le chat selon la profondeur)
    if dz and dz.piranhas and self.piranha_image then
      for _, pr in ipairs(dz.piranhas) do
        if (pr.state == "jump" or pr.state == "splash") and visible(math.floor(pr.tx / ts), math.floor(pr.ty / ts), ts, cam_x, cam_y, vw, vh) then
          self:push(pr.ty + 5, "piranha", pr)
        end
      end
    end
    -- Cascade : derrière tout ce qui est dans la salle
    local wf = self.waterfall
    if wf and visible(wf.tx, wf.ty, ts, cam_x, cam_y, vw + 48, vh + 96) then
      self:push(wf.ty * ts + 1, "waterfall")
    end
    -- Herbes, souches, racines (triées en profondeur)
    for _, g in ipairs(self.grass or {}) do
      if visible(g.tx, g.ty, ts, cam_x, cam_y, vw + 64, vh + 32) then self:push(g.ty * ts + 12, "grass", g) end
    end
    -- Éléments de décor (triés en profondeur : le chat passe devant ou derrière)
    local pyr = self.pyramid
    if pyr then
      local pl = pyr.pl
      self:push(-1e6, "pyr_steps", pyr) -- marches : sous tout le reste
      for _, r in ipairs(pyr.rails) do self:push(r.base, "pyr_rail", r) end
      for i, l in ipairs(pl.levers) do self:push(l.ty * ts + 13, "pyr_lever", l, i) end
      self:push(pl.d.chest.ty * ts + 13, "pyr_chest", pl)
      self:push(pl.d.door[2][2] * ts + 15, "pyr_door", pl)
      if pl.scepter == "rising" or pl.scepter == "flying" then self:push(1e6, "pyr_scepter", pl) end
    end
    local sgr = self.sarcophagus
    if sgr and visible(sgr.sg.tx, sgr.sg.ty, ts, cam_x, cam_y, vw, vh + 32) then
      self:push(sgr.sg.ty * ts + 13, "sarcophagus", sgr)
    end
    local rw = self.runaway
    if rw and visible(math.floor(rw.rc.x / ts), math.floor(rw.rc.y / ts), ts, cam_x, cam_y, vw, vh) then
      self:push(rw.rc.y + 6, "runaway", rw)
    end
    local sq = self.squirrel
    if sq and visible(sq.tx, sq.ty, ts, cam_x, cam_y, vw, vh) then self:push(sq.ty * ts + 13, "squirrel", sq) end
    for _, pr in ipairs(self.props or {}) do
      if visible(pr.tx, pr.ty, ts, cam_x, cam_y, vw, vh) then
        self:push(pr.ty * ts + (pr.def.place == "wall" and 2 or 13), "prop", pr)
      end
    end
    -- Artefact : emporté pendant l'évasion ; fantôme translucide s'il a déjà été rapporté (D07)
    if not (st and st.carrying) and not t.bonus and not t.pyramid and visible(t.treasure.tx, t.treasure.ty, ts, cam_x, cam_y, vw, vh) then
      self:push(t.treasure.ty * ts + 14, "treasure", t.treasure.tx, t.treasure.ty)
    end
  end
  self.player_ref = player -- le sceptre de la pyramide vole jusqu'au chat
  self:push(player_y, "hero", player_x, player_y, player)
  -- Les entrées inutilisées (images précédentes) sont repoussées en fin de liste par le tri :
  -- la liste est réutilisée sans allocation.
  local list = self.draw_list
  for i = self.draw_count + 1, #list do list[i].sort = math.huge end
  table.sort(list, by_depth)
end

-- Dessin -----------------------------------------------------------------------

-- Orientation horizontale à partir des 8 directions (1=E … 8=NE) ; N et S gardent la précédente
-- Vêtement sorti après le fragment du même coffre : sa montée part de ce moment-là
-- Écureuil qui danse dans la 1re salle au trésor (22/12/2026, src/game/squirrel.lua) : 20 images en boucle
function TempleRenderer:set_squirrel(sq)
  self.squirrel = nil
  if not sq then return end
  local ok, L = pcall(require, "data.creatures.squirrel_layout")
  local path = "assets/gfx/squirrel_dance.png"
  if not ok or not love.filesystem.getInfo(path, "file") then return end
  local img = love.graphics.newImage(path)
  img:setFilter("nearest", "nearest")
  local iw, ih = img:getDimensions()
  local quads = {}
  for f = 1, L.frames do quads[f] = love.graphics.newQuad((f - 1) * L.cell_w, 0, L.cell_w, L.cell_h, iw, ih) end
  self.squirrel = { tx = sq.tx, ty = sq.ty, image = img, quads = quads, L = L }
end

-- Pyramide (23/12/2026, src/gen/pyramid.lua et src/game/pyramid_level.lua) : escalier à rambarde dorée,
-- leviers, coffre félin, sceptre qui sort du coffre, grande porte à patte de chat
local PYR_IMAGES = { rail = "pyramid_rail", chest = "pyramid_chest", lever = "pyramid_lever",
                     scepter = "pyramid_scepter", door = "pyramid_door" }
function TempleRenderer:set_pyramid(pl)
  self.pyramid = nil
  if not pl then return end
  local L = require("data.pyramid_sprites")
  L.door = { w = 48, h = 44, frames = 2 }
  local pr = { pl = pl, img = {}, quads = {}, L = L }
  for k, name in pairs(PYR_IMAGES) do
    local path = "assets/gfx/" .. name .. ".png"
    if not love.filesystem.getInfo(path, "file") then return end
    local img = love.graphics.newImage(path)
    img:setFilter("nearest", "nearest")
    pr.img[k] = img
    local iw, ih = img:getDimensions()
    pr.quads[k] = {}
    for f = 1, L[k].frames do pr.quads[k][f] = love.graphics.newQuad((f - 1) * L[k].w, 0, L[k].w, L[k].h, iw, ih) end
  end
  -- rambardes : morceaux posés bout à bout le long des deux bords de l'escalier (pommeau sur pommeau)
  local st, ts = pl.d.stair, self.set.def.tile_size
  -- d'un pommeau à l'autre et pommeau gauche, mesurés sur l'image à ×0,2 (53 px de large)
  local k = L.rail.w / 53
  local step_x, step_y = 35 * k, 17.5 * k
  local knob_x, knob_y = 9 * k, 24 * k
  local x0 = st.x0 * ts
  local base0 = (st.y0 + 1) * ts           -- bord bas de l'escalier au départ
  pr.rails = {}
  local n = math.ceil(((st.x1 + 1 - st.x0) * ts) / step_x)
  for i = 0, n - 1 do
    local kx = x0 + i * step_x
    local ky = base0 - 2 - i * step_y
    pr.rails[#pr.rails + 1] = { x = kx - knob_x, y = ky - knob_y, base = ky + (L.rail.h - knob_y), front = true }
    pr.rails[#pr.rails + 1] = { x = kx - knob_x, y = ky - knob_y - st.thick * ts, base = ky - st.thick * ts + 2, front = false }
  end
  self.pyramid = pr
end

-- Sceptre patte de chat dans la main du chat (23/12/2026 : il le garde dans tous les mondes)
function TempleRenderer:set_hold_scepter(on)
  if on and not self.scepter_small then
    local path = "assets/gfx/pyramid_scepter_small.png"
    if love.filesystem.getInfo(path, "file") then
      self.scepter_small = love.graphics.newImage(path)
      self.scepter_small:setFilter("nearest", "nearest")
    end
  end
  self.hold_scepter = on and self.scepter_small ~= nil
end

function TempleRenderer:draw_held_scepter(px, py, player, cam_x, cam_y, behind)
  local f = player.facing or 3
  local left = f == 4 or f == 5 or f == 6 or f == 7
  if (f == 7) ~= behind then return end -- de dos, le sceptre passe derrière le chat
  local img = self.scepter_small
  local w, h = img:getDimensions()
  local bob = player:speed() > 5 and math.floor(math.sin(player.distance / 4) * 1.2) or 0
  local x = math.floor(px - cam_x + (left and -8 or 8))
  local y = math.floor(py - cam_y - 9 + bob)
  love.graphics.setColor(1, 1, 1, 1)
  love.graphics.draw(img, x, y, left and -0.35 or 0.35, left and -1 or 1, 1, w / 2, h)
end

-- Momie rigolote qui sort de son sarcophage (23/12/2026, src/game/sarcophagus.lua)
function TempleRenderer:set_sarcophagus(sg)
  self.sarcophagus = nil
  if not sg then return end
  local ok, L = pcall(require, "data.creatures.mummy_sarcophagus_layout")
  local path = "assets/gfx/mummy_sarcophagus.png"
  if not ok or not love.filesystem.getInfo(path, "file") then return end
  local img = love.graphics.newImage(path)
  img:setFilter("nearest", "nearest")
  local iw, ih = img:getDimensions()
  local quads = {}
  for f = 1, L.frames do quads[f] = love.graphics.newQuad((f - 1) * L.cell_w, 0, L.cell_w, L.cell_h, iw, ih) end
  self.sarcophagus = { sg = sg, image = img, quads = quads, L = L }
end

-- Coffre rigolo qui s'enfuit (23/12/2026, src/game/runaway_chest.lua) : trottine sur place, puis court
function TempleRenderer:set_runaway(rc)
  self.runaway = nil
  if not rc then return end
  local ok, L = pcall(require, "data.creatures.runaway_chest_layout")
  local path = "assets/gfx/runaway_chest.png"
  if not ok or not love.filesystem.getInfo(path, "file") then return end
  local img = love.graphics.newImage(path)
  img:setFilter("nearest", "nearest")
  local iw, ih = img:getDimensions()
  local quads = {}
  for f = 1, L.frames do quads[f] = love.graphics.newQuad((f - 1) * L.cell_w, 0, L.cell_w, L.cell_h, iw, ih) end
  self.runaway = { rc = rc, image = img, quads = quads, L = L }
end

-- Artefact propre au temple (data/artifacts.lua, 16/12/2026) : remplace celui du jeu de tuiles
function TempleRenderer:set_artifact(def)
  if def and love.filesystem.getInfo(def.image, "file") then
    self.artifact_image = love.graphics.newImage(def.image)
    self.artifact_image:setFilter("nearest", "nearest")
    self.artifact_float = def.float
  end
end

function TempleRenderer:garment_out()
  self.garment_out_at = self.time - 0.3
end

function TempleRenderer:draw_character(px, py, player, cam_x, cam_y)
  -- empoisonné : le corps flashe en vert par intermittence jusqu'à l'antidote (07/12/2026)
  local h = self.health
  local flash = nil
  if h and h:poisoned() and (self.time % 0.5) < 0.18 then flash = { 0.3, 1.0, 0.25 } end
  self.character:draw(px - cam_x, py - cam_y, player, self.time, 1, flash)
end

function TempleRenderer:draw_hero(px, py, player, cam_x, cam_y)
  local h = self.health
  if h and h.invulnerable > 0 and math.floor(self.time * 14) % 2 == 0 then return end -- clignote
  if self.character then
    if self.hold_scepter then self:draw_held_scepter(px, py, player, cam_x, cam_y, true) end
    self:draw_character(px, py, player, cam_x, cam_y)
    love.graphics.setColor(1, 1, 1, 1)
    if self.hold_scepter then self:draw_held_scepter(px, py, player, cam_x, cam_y, false) end
    return
  end
  if h and h:poisoned() then love.graphics.setColor(0.7, 1.0, 0.6, 1) end -- héros provisoire
  local def, set = self.set.def, self.set
  local h = def.hero
  local dir = HERO_DIR[player.facing]
  local frame = 0
  if player:speed() > 5 then frame = math.floor(player.distance / 5) % h.frames end
  local q = set.quad("hero", frame, h.rows[dir[1]], h.frame_w, h.frame_h)
  local fx = math.floor(px - cam_x + 0.5)
  local fy = math.floor(py - cam_y + 0.5)
  if dir[2] then
    love.graphics.draw(set.hero, q, fx + h.frame_w / 2, fy - h.frame_h, 0, -1, 1)
  else
    love.graphics.draw(set.hero, q, fx - h.frame_w / 2, fy - h.frame_h)
  end
end

function TempleRenderer:draw_entry(e, cam_x, cam_y)
  local def, set, ts = self.set.def, self.set, self.set.def.tile_size
  local lg = love.graphics
  local function cell(c, tx, ty)
    lg.draw(set.objects, set.quad("objects", c[1], c[2]), tx * ts - cam_x, ty * ts - cam_y)
  end
  local kind = e.kind
  if kind == "hero" then
    self:draw_hero(e.a, e.b, e.c, cam_x, cam_y)
  elseif kind == "coin" then
    local f = (math.floor(self.time * 8) + e.a + e.b) % 4 + 1
    cell(def.coin[f], e.a, e.b)
  elseif kind == "waterfall" then
    self:draw_waterfall(cam_x, cam_y)
  elseif kind == "rubble_pile" then
    self:draw_collapse_frame(self.set.def.collapse.pile, e.a, e.b, cam_x, cam_y)
  elseif kind == "collapse_anim" then
    self:draw_collapse_frame(e.c, e.a, e.b, cam_x, cam_y)
  elseif kind == "piranha" then
    self:draw_piranha(e.a, cam_x, cam_y)
  elseif kind == "bear_trap" then
    -- 1 ouvert, 2–5 claquement, 6–8 fermé, 9–12 réouverture
    local tr = e.a
    local spec = dcfg.traps.bear_trap
    local f = 1
    if tr.state == "snap" then
      f = 2 + math.min(3, math.floor((1 - tr.timer / spec.snap) * 4))
    elseif tr.state == "closed" then
      f = 6 + math.floor(self.time * 2 + tr.index) % 3
    elseif tr.state == "reopen" then
      f = 9 + math.min(3, math.floor((1 - tr.timer / spec.reopen) * 4))
    end
    lg.draw(self.bear_image, self.bear_quads[f], math.floor(tr.tx * ts + ts / 2 - self.bear_w / 2 - cam_x),
      math.floor((tr.ty + 1) * ts - self.bear_h - cam_y))
  elseif kind == "key_chest" then
    local l = e.a
    local st = self.state
    local f = self:chest_frame_for(st.key_chests_open[l.id], self.key_chest_opened_at[l.id], l.id + 7)
    self:draw_chest_frame(f, l.tx, l.ty, cam_x, cam_y)
  elseif kind == "key_float" then
    local l = e.a
    self:draw_rising(l.exit and self.exit_key_image or self.key_image, l.tx, l.ty, self.key_chest_opened_at[l.id], cam_x, cam_y)
  elseif kind == "prop" then
    self:draw_prop(e.a, cam_x, cam_y)
  elseif kind == "grass" then
    self:draw_grass_item(e.a, cam_x, cam_y)
  elseif kind == "fragment" or kind == "garment" then
    -- montée de 0,7 s depuis le coffre (après l'ouverture du couvercle), puis flottement et éclat
    local st = self.state
    local img = kind == "fragment" and self.fragment_image or self.garment_images[st.garment.id]
    local w, h = img:getDimensions()
    local t0 = self.chest_opened_at[kind == "fragment" and st.fragment_chest or st.garment_chest]
    if kind == "garment" and st.garment_chest == st.fragment_chest then t0 = self.garment_out_at end
    local rise = 1
    if t0 then rise = math.max(0, math.min(1, (self.time - t0 - 0.3) / 0.7)) end
    local ease = 1 - (1 - rise) * (1 - rise)
    local bob = rise >= 1 and math.floor(math.sin(self.time * 3) * 1.5 + 0.5) or 0
    local cx = e.a * ts + ts / 2 - cam_x
    local base = e.b * ts + 6 - cam_y           -- intérieur du coffre
    local y = base - h - math.floor(14 * ease) - bob
    local alpha = math.min(1, rise * 3)
    lg.setColor(1, 0.95, 0.6, 0.25 * alpha)
    lg.ellipse("fill", cx, y + h / 2, w * 0.7, h * 0.6)
    lg.setColor(1, 1, 1, alpha)
    lg.draw(img, math.floor(cx - w / 2), math.floor(y))
    lg.setColor(1, 1, 1, 1)
  elseif kind == "chest_anim" then
    self:draw_chest_frame(self:chest_frame(e.c), e.a, e.b, cam_x, cam_y)
  elseif kind == "chest" then
    cell(def.chest_closed, e.a, e.b)
  elseif kind == "chest_open" then
    cell(def.chest_open, e.a, e.b)
  elseif kind == "lever" then
    cell(def.lever_up, e.a, e.b)
  elseif kind == "lever_down" then
    cell(def.lever_down, e.a, e.b)
  elseif kind == "spikes" then
    self:draw_mech(e.c, e.a, e.b, cam_x, cam_y)
  elseif kind == "pyr_steps" then
    -- marches de l'escalier : chaque colonne de cases, une arête claire en haut et une ombre en bas
    local st = e.a.pl.d.stair
    for x = st.x0, st.x1 do
      local yc = require("src.gen.pyramid").stair_center(x)
      local sx = x * ts - cam_x
      for y = yc - st.thick + 1, yc do
        local sy = y * ts - cam_y
        lg.setColor(1, 0.9, 0.6, 0.22)
        lg.rectangle("fill", sx, sy, ts, 2)
        lg.setColor(0.25, 0.14, 0.04, 0.28)
        lg.rectangle("fill", sx, sy + ts - 3, ts, 3)
        if x % 2 == 1 then lg.rectangle("fill", sx + ts - 2, sy, 2, ts) end
      end
    end
    lg.setColor(1, 1, 1, 1)
  elseif kind == "pyr_rail" then
    local pyr = self.pyramid
    local r = e.a
    lg.setColor(1, 1, 1, 1)
    lg.draw(pyr.img.rail, pyr.quads.rail[1], math.floor(r.x - cam_x), math.floor(r.y - cam_y))
    -- étincelle de temps en temps sur la main courante de cristal
    local tw = math.sin(self.time * 2.3 + r.x * 0.07)
    if tw > 0.93 then
      lg.setColor(0.85, 0.9, 1, (tw - 0.93) * 14)
      local sx, sy = math.floor(r.x + 26 - cam_x), math.floor(r.y + 12 - cam_y)
      lg.rectangle("fill", sx - 1, sy - 3, 2, 7)
      lg.rectangle("fill", sx - 3, sy - 1, 7, 2)
    end
    lg.setColor(1, 1, 1, 1)
  elseif kind == "pyr_lever" then
    -- 1-11 s'abaisse, 11 baissé, 17-24 remonte, 25-32 brille (énigme résolue), 1 levé.
    -- 23/12/2026 : les images 12 à 16 de la planche ont le bras tordu (demande du développeur) : plus utilisées.
    local pyr, l = self.pyramid, e.a
    local pl, L = pyr.pl, pyr.L.lever
    local P = require("src.game.pyramid_level")
    local f
    if l.anim == "down" then f = 1 + math.min(10, math.floor(l.t / P.LEVER_DOWN_TIME * 11))
    elseif l.anim == "up" then f = 17 + math.min(7, math.floor(l.t / P.LEVER_UP_TIME * 7))
    elseif pl.solved then f = 25 + math.floor(self.time * 8) % 8
    elseif l.down then f = 11
    else f = 1 end
    local x, y = math.floor(l.tx * ts + ts / 2 - cam_x), math.floor((l.ty + 1) * ts - cam_y)
    -- Dalle lumineuse au pied du levier : verte pour un bon levier, rouge pour un mauvais (et pendant que
    -- tout remonte), éteinte au repos ; toutes vertes et pulsantes une fois l'énigme résolue.
    local col
    if pl.solved then col = { 0.3, 1, 0.4, 0.75 + 0.25 * math.sin(self.time * 5) }
    elseif l.anim == "up" or (l.down and l.good == false) then col = { 1, 0.25, 0.2, 0.85 + 0.15 * math.sin(self.time * 18) }
    elseif l.down and l.good then col = { 0.3, 1, 0.4, 0.95 }
    end
    lg.setColor(0.16, 0.12, 0.08, 1)
    lg.rectangle("fill", x - 9, y - 4, 18, 7)
    lg.setColor(0.42, 0.33, 0.2, 1)
    lg.rectangle("line", x - 8.5, y - 3.5, 17, 6)
    if col then
      lg.setColor(col[1], col[2], col[3], 0.28 * col[4])
      lg.ellipse("fill", x, y, 15, 7)
      lg.setColor(col[1], col[2], col[3], col[4])
      lg.rectangle("fill", x - 7, y - 2, 14, 4)
      lg.setColor(1, 1, 1, 0.5 * col[4])
      lg.rectangle("fill", x - 6, y - 2, 6, 1)
    else
      lg.setColor(0.3, 0.27, 0.22, 1)
      lg.rectangle("fill", x - 7, y - 2, 14, 4)
    end
    lg.setColor(0, 0, 0, 0.3)
    lg.ellipse("fill", x, y - 1, 7, 2)
    lg.setColor(1, 1, 1, 1)
    lg.draw(pyr.img.lever, pyr.quads.lever[f], x - math.floor(L.w / 2), y - L.h)
  elseif kind == "pyr_chest" then
    local pyr, pl = self.pyramid, e.a
    local L = pyr.L.chest
    local P = require("src.game.pyramid_level")
    local f = 1
    if pl.chest == "opening" then f = 2 + math.min(10, math.floor(pl.chest_t / P.CHEST_OPEN_TIME * 10))
    elseif pl.chest == "open" then f = 10 + math.floor(self.time * 5) % 3 end
    local c = pl.d.chest
    local x, y = math.floor(c.tx * ts + ts / 2 - cam_x), math.floor((c.ty + 1) * ts - cam_y)
    lg.setColor(0, 0, 0, 0.3)
    lg.ellipse("fill", x, y - 1, 14, 3)
    lg.setColor(1, 1, 1, 1)
    lg.draw(pyr.img.chest, pyr.quads.chest[f], x - math.floor(L.w / 2), y - L.h)
  elseif kind == "pyr_door" then
    local pyr, pl = self.pyramid, e.a
    local d = pl.d.door -- grande porte posée sur ses 3 cases, le haut dépasse sur le mur
    local x = d[1][1] * ts - cam_x
    local y = (d[1][2] + 1) * ts - cam_y - 44
    lg.setColor(1, 1, 1, 1)
    lg.draw(pyr.img.door, pyr.quads.door[pl.saved.door_open and 2 or 1], math.floor(x), math.floor(y))
  elseif kind == "pyr_scepter" then
    -- le sceptre sort du coffre en tournant, puis vole jusqu'à la main du chat
    local pyr, pl = self.pyramid, e.a
    local L = pyr.L.scepter
    local p = self.player_ref
    local sx, sy = pl:scepter_pos(p and p.x or 0, p and p.y or 0)
    if sx then
      local f = 1 + math.floor(self.time * 12) % L.frames
      lg.setBlendMode("add")
      lg.setColor(1, 0.85, 0.4, 0.5)
      lg.circle("fill", math.floor(sx - cam_x), math.floor(sy - cam_y - L.h / 2), 14 + math.sin(self.time * 9) * 2)
      lg.setBlendMode("alpha")
      lg.setColor(1, 1, 1, 1)
      lg.draw(pyr.img.scepter, pyr.quads.scepter[f], math.floor(sx - cam_x - L.w / 2), math.floor(sy - cam_y - L.h))
    end
  elseif kind == "sarcophagus" then
    -- sarcophage doré : fermé, s'ouvre, puis la momie fait le V de la victoire ; ombre au sol
    local sgr, L = e.a, e.a.L
    local sg = sgr.sg
    local x, y = math.floor(sg.tx * ts + ts / 2 - cam_x), math.floor((sg.ty + 1) * ts - 1 - cam_y)
    lg.setColor(0, 0, 0, 0.3)
    lg.ellipse("fill", x, y - 1, 10, 3)
    lg.setColor(1, 1, 1, 1)
    lg.draw(sgr.image, sgr.quads[sg:frame()], x - math.floor(L.cell_w / 2), y - L.cell_h)
  elseif kind == "runaway" then
    -- coffre qui s'enfuit : trottine sur place (6 images/s), court (16 images/s), retourné vers la gauche
    local rw, L = e.a, e.a.L
    local rc = rw.rc
    local seq = rc.state == "run" and L.run or L.idle
    local fps = rc.state == "run" and 16 or 6
    local f = seq[1] + math.floor(self.time * fps) % (seq[2] - seq[1] + 1)
    local x, y = math.floor(rc.x - cam_x), math.floor(rc.y + 6 - cam_y)
    lg.setColor(0, 0, 0, 0.3)
    lg.ellipse("fill", x, y - 1, 7, 2)
    lg.setColor(1, 1, 1, 1)
    local flip = rc.facing < 0
    lg.draw(rw.image, rw.quads[f], x, y, 0, flip and -1 or 1, 1, math.floor(L.cell_w / 2), L.cell_h)
  elseif kind == "squirrel" then
    -- écureuil qui danse (10 images par seconde), petite ombre au sol
    local sq, L = e.a, e.a.L
    local f = math.floor(self.time * 10) % L.frames + 1
    local x, y = sq.tx * ts + ts / 2 - cam_x, (sq.ty + 1) * ts - 1 - cam_y
    lg.setColor(0, 0, 0, 0.3)
    lg.ellipse("fill", math.floor(x), math.floor(y - 1), 6, 2)
    lg.setColor(1, 1, 1, 1)
    lg.draw(sq.image, sq.quads[f], math.floor(x - L.cell_w / 2), math.floor(y - L.cell_h))
  elseif kind == "creature_live" then
    self:draw_creature(e.a, cam_x, cam_y)
  elseif kind == "flame" and self.flame_image then
    -- jet de flammes (16/12/2026) : 4 images en boucle, bouche comprise (même case que le sol)
    local f = 2 + math.floor(self.time * 12) % 4
    lg.draw(self.flame_image, self.flame_quads[f + 1], e.a * ts - cam_x, (e.b + 1) * ts - cam_y - 32)
  elseif kind == "flame" then
    local f = math.floor(self.time * 12) % 2 + 1
    lg.draw(set.objects, set.quad("objects", def.flame[f][1], def.flame[f][2]), e.a * ts - cam_x, e.b * ts - cam_y - 4)
    lg.draw(set.objects, set.quad("objects", def.flame[3 - f][1], def.flame[3 - f][2]), e.a * ts - cam_x, e.b * ts - cam_y - 12)
  elseif kind == "key" and self.key_image then
    -- Clé ancienne (pixel art du développeur) : flotte et scintille pour attirer l'œil
    local bob = math.floor(math.sin(self.time * 3) * 1.5 + 0.5)
    local kw, kh = self.key_image:getDimensions()
    local x = math.floor(e.a * ts + ts / 2 - kw / 2 - cam_x)
    local y = math.floor(e.b * ts + ts - kh - 2 - cam_y) - bob
    lg.setColor(0, 0, 0, 0.3)
    lg.ellipse("fill", e.a * ts + ts / 2 - cam_x, e.b * ts + ts - 2 - cam_y, 8, 2)
    lg.setColor(1, 1, 1, 1)
    lg.draw(self.key_image, x, y)
    local k = math.floor(self.time * 5) % 6
    if k < 2 then
      lg.setColor(1, 1, 1, 0.9)
      local sx, sy = x + ({ 6, 22 })[k + 1], y + ({ 3, 5 })[k + 1]
      lg.rectangle("fill", sx - 1, sy, 3, 1)
      lg.rectangle("fill", sx, sy - 1, 1, 3)
      lg.setColor(1, 1, 1, 1)
    end
  elseif kind == "key" then
    local bob = math.floor(self.time * 3) % 2
    lg.draw(set.objects, set.quad("objects", def.key[1], def.key[2]), e.a * ts - cam_x, e.b * ts - cam_y - bob)
  elseif kind == "creature" then
    local frames = def[e.c] or def.spider
    cell(frames[math.floor(self.time * 3 + e.a) % 2 + 1], e.a, e.b)
  elseif kind == "treasure" and self.artifact_image then
    -- Artefact : posé au centre de sa case (ou flottant au-dessus, def.float), halo doré qui pulse,
    -- éclats de lumière
    local img = self.artifact_image
    local w, h = img:getDimensions()
    local cx, by = e.a * ts + ts / 2 - cam_x, e.b * ts + ts - 1 - cam_y
    local pulse = 0.5 + 0.5 * math.sin(self.time * 2.5)
    local glow = def.artifact.glow
    local lift = self.artifact_float and math.floor(3 + 2 * math.sin(self.time * 2)) or 0
    lg.setColor(glow[1], glow[2], glow[3], 0.10 + 0.08 * pulse)
    lg.ellipse("fill", cx, by - lift - h * 0.55, w * 0.75, h * 0.6)
    lg.setColor(0, 0, 0, 0.35 - lift * 0.03)
    lg.ellipse("fill", cx, by - 1, w * 0.45 - lift, 3)
    lg.setColor(1, 1, 1, (self.state and self.state.artifact_taken) and 0.4 or 1)
    lg.draw(img, math.floor(cx - w / 2), math.floor(by - lift - h))
    lg.setColor(1, 1, 1, 1)
    local k = math.floor(self.time * 4) % 8
    if k < 3 then
      local pts = { { -0.33, 0.77 }, { 0.29, 0.62 }, { -0.1, 0.92 } }   -- en fraction de la taille
      local p = { pts[k + 1][1] * w, -pts[k + 1][2] * h - lift }
      lg.setColor(1, 0.97, 0.7, 0.95)
      lg.rectangle("fill", math.floor(cx + p[1]) - 1, math.floor(by + p[2]), 3, 1)
      lg.rectangle("fill", math.floor(cx + p[1]), math.floor(by + p[2]) - 1, 1, 3)
      lg.setColor(1, 1, 1, 1)
    end
  elseif kind == "treasure" then
    cell(def.pedestal, e.a, e.b)
    local bob = math.floor(self.time * 2) % 2
    lg.draw(set.objects, set.quad("objects", def.artifact[1], def.artifact[2]),
      e.a * ts - cam_x, (e.b - 1) * ts - cam_y + 6 - bob)
  end
end

-- Serpent animé : une animation par état (data/creatures/snake.lua), retourné quand il regarde à gauche
function TempleRenderer:draw_snake(cr, cam_x, cam_y)
  local lg = love.graphics
  local sd = self.snake_def
  local st = sd.states[cr.state] or sd.states.sleep
  local quads = self.snake_quads[st.anim]
  local n = #quads
  local f = math.floor((cr.state_t or 0) * st.fps)
  if st.once then f = math.min(f, n - 1) else f = (f + cr.index) % n end
  local L = sd.layout
  local x = math.floor(cr.x - cam_x + 0.5)
  local y = math.floor(cr.y + cr.hh + 2 - cam_y + 0.5)
  lg.setColor(0, 0, 0, 0.3)
  lg.ellipse("fill", x, y - 1, 7, 2)
  lg.setColor(1, 1, 1, 1)
  local flip = cr.facing < 0
  lg.draw(self.snake_image, quads[f + 1], x, y, 0, flip and -1 or 1, 1, math.floor(L.cell_w / 2), L.cell_h)
  if cr.state == "alert" then -- annonce de la charge
    lg.setColor(1, 0.9, 0.2, 1)
    lg.rectangle("fill", x - 1, y - L.cell_h - 8, 2, 6)
    lg.rectangle("fill", x - 1, y - L.cell_h, 2, 2)
  elseif cr.state == "sleep" then -- petits « z » bleus qui montent
    local k = (self.time * 0.8 + cr.index * 0.3) % 1
    lg.setColor(0.55, 0.75, 1, 1 - k)
    local zx, zy = x + 6 + math.floor(k * 4), math.floor(y - 18 - k * 8)
    lg.line(zx, zy, zx + 3, zy, zx, zy + 3, zx + 3, zy + 3)
  end
  lg.setColor(1, 1, 1, 1)
end

-- Scorpion animé (16/12/2026) : marche en errant, attaque quand il pince le chat ; les images regardent à
-- gauche, retournées quand il va à droite
function TempleRenderer:draw_scorpion(cr, cam_x, cam_y)
  local lg = love.graphics
  local sd = self.scorpion_def
  local now = self.dangers and self.dangers.time or self.time
  local a
  local t
  if cr.attack_at and now - cr.attack_at < sd.attack_time then
    a, t = sd.anims.attack, now - cr.attack_at
  else
    a, t = sd.anims.walk, self.time
  end
  local quads = self.scorpion_quads[a.anim]
  local n = #quads
  local f = math.floor(t * a.fps)
  if a.once then f = math.min(f, n - 1) else f = (f + cr.index) % n end
  local L = sd.layout
  local x = math.floor(cr.x - cam_x + 0.5)
  local y = math.floor(cr.y + cr.hh + 2 - cam_y + 0.5)
  lg.setColor(0, 0, 0, 0.3)
  lg.ellipse("fill", x, y - 1, 9, 2)
  lg.setColor(1, 1, 1, 1)
  local flip = (cr.facing > 0) == (sd.faces_left == true)
  lg.draw(self.scorpion_image, quads[f + 1], x, y, 0, flip and -1 or 1, 1, math.floor(L.cell_w / 2), L.cell_h)
end

-- Araignée (18/12/2026) : de profil quand elle va à gauche ou à droite, de dos quand elle monte, de
-- face sinon ; se ramasse puis bondit (rangée « pounce »), reprend son souffle de face.
function TempleRenderer:draw_spider(cr, cam_x, cam_y)
  local lg = love.graphics
  local sd = self.spider_def
  local vx, vy = cr.vx or 0, cr.vy or 0
  local name, f
  local t = self.time
  if cr.state == "crouch" then
    name, f = "pounce", math.floor(t * sd.fps.crouch) % 2
  elseif cr.state == "leap" then
    name, f = "pounce", 2 + math.floor(t * sd.fps.leap) % 5
  elseif cr.state == "rest" or (vx == 0 and vy == 0) then
    name, f = "idle", math.floor(t * sd.fps.idle + cr.index)
  elseif math.abs(vx) >= math.abs(vy) then
    name, f = vx > 0 and "walk_right" or "walk_left", math.floor(t * sd.fps.walk + cr.index)
  elseif vy < 0 then
    name, f = "back", math.floor(t * sd.fps.walk + cr.index)
  else
    name, f = "idle", math.floor(t * sd.fps.walk + cr.index)
  end
  local quads = self.spider_quads[name]
  f = f % #quads
  local L = sd.layout
  local x = math.floor(cr.x - cam_x + 0.5)
  local y = math.floor(cr.y + cr.hh + 2 - cam_y + 0.5)
  local lift = cr.state == "leap" and 4 or 0 -- en l'air pendant le bond
  lg.setColor(0, 0, 0, 0.3)
  lg.ellipse("fill", x, y - 1, 8, 2)
  lg.setColor(1, 1, 1, 1)
  -- le bond utilise la vue de face : retournée selon la direction visée
  local flip = name == "pounce" and (cr.look or 1) < 0
  lg.draw(self.spider_image, quads[f + 1], x, y - lift, 0, flip and -1 or 1, 1, math.floor(L.cell_w / 2), L.cell_h)
end

-- Squelette (17/12/2026) : erre ou poursuit le chat (marche plus rapide), coup de poing, puis étourdi
-- avec des étoiles qui tournent au-dessus du crâne. Profil vers la droite, retourné vers la gauche.
function TempleRenderer:draw_skeleton(cr, cam_x, cam_y)
  local lg = love.graphics
  local sd = self[cr.kind .. "_def"] -- squelette ou momie (21/12/2026)
  local image, all_quads = self[cr.kind .. "_image"], self[cr.kind .. "_quads"]
  local now = self.dangers and self.dangers.time or self.time
  local a, t
  local moving = (cr.vx or 0) ~= 0 or (cr.vy or 0) ~= 0
  if cr.attack_at and now - cr.attack_at < sd.attack_time then
    a, t = sd.anims.attack, now - cr.attack_at
  elseif cr.state == "dizzy" then
    a, t = sd.anims.dizzy, self.time
  elseif cr.state == "chase" then
    a, t = sd.anims.chase, self.time
  elseif moving then
    a, t = sd.anims.walk, self.time
  else
    a, t = sd.anims.idle, self.time
  end
  local quads = all_quads[a.anim]
  local n = #quads
  local f = math.floor(t * a.fps)
  if a.once then f = math.min(f, n - 1) else f = (f + cr.index) % n end
  local L = sd.layout
  local x = math.floor(cr.x - cam_x + 0.5)
  local y = math.floor(cr.y + cr.hh + 2 - cam_y + 0.5)
  lg.setColor(0, 0, 0, 0.3)
  lg.ellipse("fill", x, y - 1, 8, 2)
  lg.setColor(1, 1, 1, 1)
  if (cr.vx or 0) ~= 0 then cr.look = cr.vx > 0 and 1 or -1 end
  local flip = (cr.look or 1) < 0
  lg.draw(image, quads[f + 1], x, y, 0, flip and -1 or 1, 1, math.floor(L.cell_w / 2), L.cell_h)
  if cr.state == "dizzy" and not (cr.attack_at and now - cr.attack_at < sd.attack_time) then
    -- étoiles d'étourdissement
    for k = 0, 2 do
      local ang = self.time * 5 + k * 2.094
      local sx, sy = x + math.cos(ang) * 7, y - L.cell_h + 2 + math.sin(ang) * 2
      lg.setColor(1, 0.86, 0.2, 1)
      lg.rectangle("fill", math.floor(sx), math.floor(sy) - 1, 1, 3)
      lg.rectangle("fill", math.floor(sx) - 1, math.floor(sy), 3, 1)
    end
    lg.setColor(1, 1, 1, 1)
  end
end

-- Créature vivante (position en pixels, regard gauche/droite, état du serpent)
function TempleRenderer:draw_creature(cr, cam_x, cam_y)
  if cr.kind == "skeleton" and self.skeleton_image then return self:draw_skeleton(cr, cam_x, cam_y) end
  if cr.kind == "mummy" and self.mummy_image then return self:draw_skeleton(cr, cam_x, cam_y) end
  if cr.kind == "spider" and self.spider_image then return self:draw_spider(cr, cam_x, cam_y) end
  if cr.kind == "snake" and self.snake_image then return self:draw_snake(cr, cam_x, cam_y) end
  if cr.kind == "scorpion" and self.scorpion_image then return self:draw_scorpion(cr, cam_x, cam_y) end
  local def, set = self.set.def, self.set
  local lg = love.graphics
  local frames = def[cr.kind] or def.spider
  local moving = not (cr.kind == "snake" and (cr.state == "sleep" or cr.state == "rest"))
  local f = moving and (math.floor(self.time * (cr.state == "charge" and 10 or 5) + cr.index) % 2 + 1) or 1
  local x = math.floor(cr.x - cam_x + 0.5)
  local y = math.floor(cr.y + cr.hh - cam_y + 0.5)
  local flip = cr.facing < 0
  lg.draw(set.objects, set.quad("objects", frames[f][1], frames[f][2]), x, y, 0, flip and -1 or 1, 1, 8, 14)
  if cr.kind == "snake" then
    local font = lg.getFont()
    if cr.state == "alert" then -- annonce de la charge
      lg.setColor(1, 0.9, 0.2, 1)
      lg.rectangle("fill", x - 1, y - 24, 2, 6)
      lg.rectangle("fill", x - 1, y - 16, 2, 2)
    elseif cr.state == "sleep" then
      local bob = math.floor(self.time * 1.5) % 2
      lg.setColor(0.85, 0.9, 1, 0.8)
      lg.line(x + 3, y - 18 - bob, x + 6, y - 18 - bob, x + 3, y - 15 - bob, x + 6, y - 15 - bob)
    end
    lg.setColor(1, 1, 1, 1)
  end
end

-- Pièges : au niveau du sol, dessinés avant tout le reste
function TempleRenderer:draw_traps(cam_x, cam_y, vw, vh)
  local t = self.temple
  if not t then return end
  if self.dangers then return self:draw_live_traps(cam_x, cam_y, vw, vh) end
  local def, set, ts = self.set.def, self.set, self.set.def.tile_size
  local CELLS = { spikes = def.spikes_in, fragile_floor = def.fragile_floor,
                  flames = def.flame_vent }
  for _, e in ipairs(t.traps) do
    if visible(e.tx, e.ty, ts, cam_x, cam_y, vw, vh) then
      local c = CELLS[e.kind] or def.spikes_in
      love.graphics.draw(set.objects, set.quad("objects", c[1], c[2]), e.tx * ts - cam_x, e.ty * ts - cam_y)
    end
  end
end

-- Pièges vivants : sol fragile (fissures, trou), fléchettes (annonce), bouches à flammes (fumée)
function TempleRenderer:draw_live_traps(cam_x, cam_y, vw, vh)
  local def, set, ts = self.set.def, self.set, self.set.def.tile_size
  local lg = love.graphics
  for _, tr in ipairs(self.dangers.traps) do
    if visible(tr.tx, tr.ty, ts, cam_x, cam_y, vw, vh) then
      local x, y = tr.tx * ts - cam_x, tr.ty * ts - cam_y
      if tr.kind == "fragile_floor" then
        if tr.state == "open" then
          lg.setColor(0.05, 0.03, 0.02, 1)
          lg.rectangle("fill", x + 1, y + 1, ts - 2, ts - 2)
          lg.setColor(0.35, 0.22, 0.12, 1)
          lg.rectangle("line", x + 1.5, y + 1.5, ts - 3, ts - 3)
          lg.setColor(1, 1, 1, 1)
        else
          local jitter = tr.state == "crack" and (math.floor(self.time * 30) % 2) or 0
          lg.draw(set.objects, set.quad("objects", def.fragile_floor[1], def.fragile_floor[2]), x + jitter, y)
          if tr.state == "crack" then
            lg.setColor(0.1, 0.06, 0.03, 1)
            lg.line(x + 3, y + 4, x + 8, y + 8, x + 13, y + 5)
            lg.line(x + 8, y + 8, x + 6, y + 13)
            lg.setColor(1, 1, 1, 1)
          end
        end
      elseif tr.kind == "flames" and tr.off then
        -- bouche éteinte (temple d'avant le 3e labyrinthe) : rien à voir
      elseif tr.kind == "flames" and self.flame_image then
        -- bouche à flammes en pierre ; elle rougeoie avant le jet (la flamme est triée en profondeur)
        local cell = (tr.state == "warn" or tr.state == "on") and 2 or 1
        lg.draw(self.flame_image, self.flame_quads[cell], x, y + ts - 32)
        if tr.state == "warn" then
          local k = math.floor(self.time * 8) % 3
          lg.setColor(0.6, 0.6, 0.6, 0.6)
          lg.circle("fill", x + 6 + k, y + 4 - k * 2, 2)
          lg.circle("fill", x + 10 - k, y + 2 - k * 2, 1.5)
          lg.setColor(1, 1, 1, 1)
        end
      elseif tr.kind == "flames" then
        lg.draw(set.objects, set.quad("objects", def.flame_vent[1], def.flame_vent[2]), x, y)
        if tr.state == "warn" then
          local k = math.floor(self.time * 8) % 3
          lg.setColor(0.6, 0.6, 0.6, 0.7)
          lg.circle("fill", x + 6 + k, y + 6 - k * 2, 2)
          lg.circle("fill", x + 10 - k, y + 4 - k * 2, 1.5)
          lg.setColor(1, 1, 1, 1)
        end
      end
    end
  end
end

-- Éboulement : nuage de poussière et pierres projetées autour des cases (effet visuel, 1,2 s)
-- Pièces qui s'évaporent : petites étincelles dorées qui montent
function TempleRenderer:coin_vanish(tiles)
  self.bursts = self.bursts or {}
  local ts = self.set.def.tile_size
  for _, t in ipairs(tiles) do
    local parts = {}
    for k = 1, 8 do
      parts[k] = { x = t[1] * ts + 4 + love.math.random() * 8, y = t[2] * ts + 6 + love.math.random() * 6,
                   vx = (love.math.random() - 0.5) * 16, vy = -20 - love.math.random() * 25,
                   size = 1, gold = true }
    end
    self.bursts[#self.bursts + 1] = { t0 = self.time, parts = parts }
  end
end

-- Éboulement animé (planche du développeur, 06/12/2026) : quand le plafond cède, un tas de rochers
-- apparaît sur la case (image 1, il reste : c'est lui qui bouche le passage) et l'animation des
-- rochers qui tombent et du nuage de poussière qui se dissipe (images 6 à 18) joue par-dessus.
function TempleRenderer:load_collapse()
  self.collapse_anims = {}
  local spec = self.set.def.collapse
  if not spec or not love.filesystem.getInfo(spec.image, "file") then return end
  self.collapse_image = love.graphics.newImage(spec.image)
  self.collapse_image:setFilter("nearest", "nearest")
  local iw, ih = self.collapse_image:getDimensions()
  self.collapse_cw, self.collapse_ch = iw / spec.frames, ih
  self.collapse_quads = {}
  for i = 1, spec.frames do
    self.collapse_quads[i] = love.graphics.newQuad((i - 1) * self.collapse_cw, 0, self.collapse_cw, ih, iw, ih)
  end
end

function TempleRenderer:collapse_burst(tiles)
  if not self.collapse_image then return end
  for _, t in ipairs(tiles) do
    self.collapse_anims[#self.collapse_anims + 1] = { tx = t[1], ty = t[2], t0 = self.time }
  end
end

-- Chute de pierres « d'ambiance » pendant l'évasion (à chaque grondement) : au pied d'un mur proche du
-- chat et visible à l'écran, sans boucher le passage (le petit tas disparaît avec la poussière).
-- Les vrais éboulements, eux, peuvent tomber loin du chat : celles-ci rendent l'effondrement visible.
function TempleRenderer:ambient_fall(px, py)
  if not self.collapse_image then return false end
  local ts, map = self.set.def.tile_size, self.map
  local ptx, pty = math.floor(px / ts), math.floor(py / ts)
  local busy = {}
  for _, a in ipairs(self.collapse_anims) do busy[a.ty * map.w + a.tx] = true end
  local walls, open = {}, {}
  for ty = pty - 4, pty + 3 do
    for tx = ptx - 6, ptx + 6 do
      local d = math.max(math.abs(tx - ptx), math.abs(ty - pty))
      -- case de sol libre à 2 cases au moins du chat, pas déjà sous une chute ;
      -- de préférence au pied d'un mur (les pierres se détachent de la paroi), sinon du plafond
      if d >= 2 and map:get(tx, ty) == 0 and not busy[ty * map.w + tx] and self:seen(tx, ty) then
        local wall = map:get(tx, ty - 1) == 1 or map:get(tx - 1, ty) == 1 or map:get(tx + 1, ty) == 1
        local list = wall and walls or open
        list[#list + 1] = { tx, ty }
      end
    end
  end
  local spots = (#walls > 0 and love.math.random() < 0.7) and walls or (#open > 0 and open or walls)
  if #spots == 0 then return false end
  local s = spots[love.math.random(1, #spots)]
  self.collapse_anims[#self.collapse_anims + 1] = { tx = s[1], ty = s[2], t0 = self.time }
  self:dust_burst({ s })
  return true
end

function TempleRenderer:draw_collapse_frame(f, tx, ty, cam_x, cam_y)
  local ts = self.set.def.tile_size
  love.graphics.draw(self.collapse_image, self.collapse_quads[f],
    math.floor(tx * ts + ts / 2 - self.collapse_cw / 2 - cam_x),
    math.floor((ty + 1) * ts + (self.set.def.collapse.sink or 0) - self.collapse_ch - cam_y))
end

function TempleRenderer:dust_burst(tiles)
  self.bursts = self.bursts or {}
  local ts = self.set.def.tile_size
  for _, t in ipairs(tiles) do
    local parts = {}
    for k = 1, 22 do
      local angle = love.math.random() * math.pi * 2
      local speed = 15 + love.math.random() * 45
      parts[k] = { x = t[1] * ts + ts / 2, y = t[2] * ts + ts / 2, vx = math.cos(angle) * speed,
                   vy = math.sin(angle) * speed - 20, size = love.math.random(1, 3), rock = k % 3 == 0 }
    end
    self.bursts[#self.bursts + 1] = { t0 = self.time, parts = parts }
  end
end

function TempleRenderer:draw_bursts(cam_x, cam_y)
  if not self.bursts then return end
  local lg = love.graphics
  lg.push("all")
  for i = #self.bursts, 1, -1 do
    local b = self.bursts[i]
    local age = self.time - b.t0
    if age > 1.2 then
      table.remove(self.bursts, i)
    else
      for _, p in ipairs(b.parts) do
        local x = p.x + p.vx * age
        local y = p.y + p.vy * age + (p.gold and 0 or 60 * age * age) -- la poussière retombe
        if p.gold then
          lg.setColor(1, 0.9, 0.35, 1 - age / 1.2)
          lg.rectangle("fill", math.floor(x - cam_x), math.floor(y - cam_y), 1, 1)
          if math.floor(age * 10) % 2 == 0 then
            lg.rectangle("fill", math.floor(x - cam_x) - 1, math.floor(y - cam_y), 3, 1)
          end
        elseif p.rock then
          lg.setColor(0.35, 0.28, 0.22, 1 - age / 1.2)
          lg.rectangle("fill", math.floor(x - cam_x), math.floor(y - cam_y), p.size + 1, p.size + 1)
        else
          lg.setColor(0.72, 0.64, 0.52, 0.55 * (1 - age / 1.2))
          lg.circle("fill", x - cam_x, y - cam_y, p.size + age * 6)
        end
      end
    end
  end
  lg.pop()
end

-- Éboulement imminent : poussière et petites pierres qui tombent sur les cases concernées
function TempleRenderer:draw_collapse_warnings(cam_x, cam_y)
  local esc = self.escape
  if not esc then return end
  local ts = self.set.def.tile_size
  local lg = love.graphics
  lg.push("all")
  for _, ev in ipairs(esc:warnings()) do
    for _, t in ipairs(ev.tiles) do
      local x0, y0 = t[1] * ts - cam_x, t[2] * ts - cam_y
      lg.setColor(0.55, 0.45, 0.35, 0.35)
      lg.rectangle("fill", x0, y0, ts, ts)
      for k = 0, 5 do
        local phase = (self.time * 1.6 + k * 0.37) % 1
        local px = x0 + (k * 5 + t[1] * 3) % ts
        local py = y0 - 12 + phase * (ts + 12)
        lg.setColor(0.45, 0.35, 0.25, 1 - phase * 0.5)
        lg.rectangle("fill", math.floor(px), math.floor(py), k % 2 + 1, k % 2 + 1)
      end
    end
  end
  lg.pop()
end

-- Torche : petites étincelles sur les murs secrets proches (révélation)
function TempleRenderer:draw_torch_reveal(px, py, cam_x, cam_y)
  local items, st, t = self.items, self.state, self.temple
  if not (items and items:torch_active() and st and t) then return end
  local ts = self.set.def.tile_size
  local r = dcfg.items.torch.reveal_tiles * ts
  local lg = love.graphics
  lg.push("all")
  for i, s in ipairs(t.secrets) do
    if not st.secrets_found[i] then
      local sx, sy = s.wall[1] * ts + ts / 2, s.wall[2] * ts + ts / 2
      local dx, dy = sx - px, sy - py
      if dx * dx + dy * dy <= r * r then
        local k = (math.floor(self.time * 6) + i) % 4
        local x, y = math.floor(sx - cam_x), math.floor(sy - cam_y)
        lg.setColor(1, 0.95, 0.6, 0.9)
        local o = ({ { -4, -3 }, { 3, -5 }, { 4, 2 }, { -3, 4 } })[k + 1]
        lg.rectangle("fill", x + o[1] - 1, y + o[2], 3, 1)
        lg.rectangle("fill", x + o[1], y + o[2] - 1, 1, 3)
      end
    end
  end
  lg.pop()
end

function TempleRenderer:collect_lights(px, py, cam_x, cam_y, vw, vh)
  local L, ts = self.lighting, self.set.def.tile_size
  L:begin_frame()
  if L.fog then
    L.fog.cam_x, L.fog.cam_y = cam_x, cam_y
    if self.fog_dirty then self.fog_image:replacePixels(self.fog_data); self.fog_dirty = false end
  end
  local lh = self.character and self.character.def.light_height or 10
  local radius = (self.items and self.items:torch_active()) and dcfg.items.torch.light
    or require("data.player").light_radius or 60
  L:add(px - cam_x, py - lh - cam_y, radius, 1.0, 0.92, 0.75) -- le héros éclaire autour de lui
  if L.full_light then L:add(px - cam_x, py - lh - cam_y, 46, 0.25, 0.5, 1.0) end -- lueur bleue de l'épée
  local flicker = (math.floor(self.time * 10) % 3) * 2
  for _, t in ipairs(self.tilemap.torches) do
    if visible(t.tx, t.ty, ts, cam_x, cam_y, vw + 48, vh + 48) and self:seen(t.tx, t.ty) then
      L:add(t.tx * ts + 8 - cam_x, t.ty * ts + 2 - cam_y, 52 + flicker, 1.0, 0.88, 0.50)
    end
  end
  local temple = self.temple
  if temple then
    for _, ex in ipairs(temple.exits) do
      if visible(ex.tx, ex.ty, ts, cam_x, cam_y, vw + 48, vh + 48) and self:seen(ex.tx, ex.ty) then
        L:add(ex.tx * ts + 8 - cam_x, ex.ty * ts + 8 - cam_y, 40, 0.9, 0.9, 0.7)
      end
    end
    -- Jets de flammes : lueur orangée qui vacille pendant le jet, faible pendant l'avertissement
    if self.dangers then
      for _, tr in ipairs(self.dangers.traps) do
        if tr.kind == "flames" and not tr.off and (tr.state == "on" or tr.state == "warn")
          and visible(tr.tx, tr.ty, ts, cam_x, cam_y, vw + 48, vh + 48) and self:seen(tr.tx, tr.ty) then
          local r = tr.state == "on" and (56 + flicker * 2) or 18
          L:add(tr.tx * ts + 8 - cam_x, tr.ty * ts - cam_y, r, 1.0, 0.6, 0.25)
        end
      end
    end
    -- Cascade : reflet bleuté qui ondule
    local wf = self.waterfall
    if wf and visible(wf.tx, wf.ty, ts, cam_x, cam_y, vw + 64, vh + 64) and self:seen(wf.tx, wf.ty) then
      local l = self.set.def.waterfall.light
      local f = math.sin(self.time * 3) * 3
      L:add(wf.tx * ts + 8 - cam_x, (wf.ty + 1) * ts - 10 - cam_y, l.radius + f, l.color[1], l.color[2], l.color[3])
    end
    -- Lanternes et foyers du décor : lumière chaude qui vacille un peu
    for list_i, list in ipairs({ self.props or {}, self.ground_props or {} }) do
      for i, pr in ipairs(list) do
        local l = pr.def.light
        if l and visible(pr.tx, pr.ty, ts, cam_x, cam_y, vw + 64, vh + 64) and self:seen(pr.tx, pr.ty) then
          local f = math.sin(self.time * 7 + i * 1.7 + list_i) * 2 + math.sin(self.time * 13 + i) * 1
          local c = l.color or { 1.0, 0.82, 0.48 } -- couleur de la lumière (cristal, runes…)
          L:add(pr.tx * ts + 8 - cam_x, (pr.ty + 1) * ts - l.dy - cam_y, l.radius + f, c[1], c[2], c[3])
        end
      end
    end
    local tr = temple.treasure
    if visible(tr.tx, tr.ty, ts, cam_x, cam_y, vw + 48, vh + 48) and self:seen(tr.tx, tr.ty) then
      L:add(tr.tx * ts + 8 - cam_x, tr.ty * ts - cam_y, 36, 0.3, 0.9, 0.9)
    end
  end
end

-- px, py : position interpolée des pieds du héros (pixels logiques) ; camera : render/camera
function TempleRenderer:draw(px, py, player, camera)
  local vw, vh = display.logical_w, display.logical_h
  local cam_x, cam_y = camera.x, camera.y
  self.tilemap:draw(cam_x, cam_y, vw, vh)
  local bob = self:update_bridges(px, py)
  self:draw_rivers(cam_x, cam_y, vw, vh)
  self:draw_bridges(cam_x, cam_y, vw, vh)
  self:draw_grass_hang(cam_x, cam_y, vw, vh)
  self.tilemap:draw_torches(cam_x, cam_y, vw, vh, self.time)
  self:draw_traps(cam_x, cam_y, vw, vh)
  self:draw_bones(cam_x, cam_y, vw, vh)
  self:draw_ground_props(cam_x, cam_y, vw, vh)
  self:draw_plates(cam_x, cam_y, vw, vh)
  self:draw_branch_shadows(cam_x, cam_y, vw, vh)
  self:collect(px, py + bob, player, cam_x, cam_y, vw, vh)
  for i = 1, self.draw_count do
    self:draw_entry(self.draw_list[i], cam_x, cam_y)
  end
  -- branches au-dessus de tout (le chat passe dessous), avant l'éclairage (brouillard)
  local now = self.time
  self:draw_branches(px, py, cam_x, cam_y, vw, vh, now - (self.branch_time or now))
  self.branch_time = now
  -- nuages de poussière et éclats : avant l'éclairage (le brouillard les cache dans le noir)
  self:draw_bursts(cam_x, cam_y)
  self:collect_lights(px, py, cam_x, cam_y, vw, vh)
  self.lighting:apply()
  self:draw_collapse_warnings(cam_x, cam_y)
  self:draw_target_marker(cam_x, cam_y)
  self:draw_torch_reveal(px, py, cam_x, cam_y)
end

-- Assistance de proximité : petite flèche qui sautille au-dessus de l'élément ciblé
-- (dessinée après l'éclairage pour rester lisible dans le noir)
function TempleRenderer:draw_target_marker(cam_x, cam_y)
  local target = self.state and self.state.target
  if not target then return end
  local ts = self.set.def.tile_size
  local lg = love.graphics
  local bob = math.floor(self.time * 4) % 2
  local x = math.floor(target.tx * ts + ts / 2 - cam_x)
  local y = math.floor(target.ty * ts - cam_y - 5 - bob)
  lg.push("all")
  if target.actionable then lg.setColor(1.0, 0.86, 0.35, 1) else lg.setColor(0.85, 0.85, 0.85, 0.9) end
  lg.polygon("fill", x - 3, y - 3, x + 3, y - 3, x, y + 1)
  lg.setColor(0.15, 0.08, 0.02, 1)
  lg.setLineWidth(1)
  lg.polygon("line", x - 3.5, y - 3.5, x + 3.5, y - 3.5, x, y + 1.5)
  lg.pop()
end

-- Coffre posé au pied de sa case, centré (les images peuvent dépasser la case de 16 px)
function TempleRenderer:draw_chest_frame(f, tx, ty, cam_x, cam_y)
  local ca, ts = self.set.def.chest_anim, self.set.def.tile_size
  local cw, ch = ca.cell_w or ca.cell, ca.cell_h or ca.cell
  love.graphics.draw(self.chest_image, self.chest_quads[f],
    math.floor(tx * ts + ts / 2 - cw / 2 - cam_x), math.floor((ty + 1) * ts - ch - cam_y))
end

-- Image d'un coffre : reflet de temps en temps s'il est fermé, ouverture animée puis ouvert
function TempleRenderer:chest_frame_for(opened, t0, phase)
  local ca = self.set.def.chest_anim
  if opened then
    if t0 then
      local f = math.floor((self.time - t0) * ca.opening_fps) + 1
      if f <= #ca.opening then return ca.opening[f] end
    end
    return ca.open
  end
  local cycle = (self.time + phase * 1.37) % ca.shimmer_every
  local f = math.floor(cycle * ca.shimmer_fps) + 1
  return ca.shimmer[f] or ca.closed
end

function TempleRenderer:chest_frame(i)
  local st = self.state
  return self:chest_frame_for(st and st.chests_opened[i], self.chest_opened_at[i], i)
end

-- Objet qui sort d'un coffre ouvert (montée de 0,7 s après le couvercle), puis flotte et luit
function TempleRenderer:draw_rising(img, tx, ty, t0, cam_x, cam_y)
  if not img then return end
  local lg = love.graphics
  local ts = self.set.def.tile_size
  local w, h = img:getDimensions()
  local rise = 1
  if t0 then rise = math.max(0, math.min(1, (self.time - t0 - 0.3) / 0.7)) end
  local ease = 1 - (1 - rise) * (1 - rise)
  local bob = rise >= 1 and math.floor(math.sin(self.time * 3) * 1.5 + 0.5) or 0
  local cx = tx * ts + ts / 2 - cam_x
  local y = ty * ts + 6 - cam_y - h - math.floor(14 * ease) - bob
  local alpha = math.min(1, rise * 3)
  lg.setColor(1, 0.95, 0.6, 0.25 * alpha)
  lg.ellipse("fill", cx, y + h / 2, w * 0.7, h * 0.9)
  lg.setColor(1, 1, 1, alpha)
  lg.draw(img, math.floor(cx - w / 2), math.floor(y))
  lg.setColor(1, 1, 1, 1)
end

-- Un coffre de clé vient d'être ouvert
function TempleRenderer:key_chest_opened(lock_id)
  self.key_chest_opened_at[lock_id] = self.time
end

-- Un coffre vient d'être ouvert : lancer l'animation du couvercle
function TempleRenderer:chest_opened(i)
  self.chest_opened_at[i] = self.time
end

-- Une case a changé (porte ouverte, mur révélé) : reconstruire les blocs concernés
function TempleRenderer:tile_changed(tx, ty)
  self.tilemap:invalidate(tx, ty)
  self.spike_changed[ty * self.map.w + tx + 1] = self.time
end

return TempleRenderer

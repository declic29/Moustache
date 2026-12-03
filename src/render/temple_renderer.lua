-- src/render/temple_renderer.lua — Rendu complet d'une carte (temple généré ou carte de test) :
-- tuiles, torches, éléments du temple, héros, tri en profondeur, éclairage.
-- Ne modifie jamais l'état du jeu (CLAUDE.md §4).
local display = require("src.platform.display")
local assets = require("src.render.assets")
local Tilemap = require("src.render.tilemap")
local Lighting = require("src.render.lighting")
local game_cfg = require("data.game")

local TempleRenderer = {}
TempleRenderer.__index = TempleRenderer

-- Direction du joueur (1=E … 8=NE) → rangée de la planche du héros et miroir
local HERO_DIR = {
  { "E", false }, { "SE", false }, { "S", false }, { "SE", true },
  { "E", true }, { "NE", true }, { "N", false }, { "NE", false },
}

-- Charge le personnage principal (data/characters/hero.lua). Retourne nil si une planche manque :
-- le héros provisoire 8 directions de la planche du biome est alors utilisé.
local function load_character(name)
  local ok, def = pcall(require, "data.characters." .. name)
  if not ok then return nil end
  local character = { def = def, anims = {} }
  for anim_name, a in pairs(def.animations) do -- chargement : ordre sans effet
    if not love.filesystem.getInfo(a.image, "file") then return nil end
    local image = love.graphics.newImage(a.image)
    image:setFilter("nearest", "nearest")
    local quads = {}
    for i = 1, a.frames do
      quads[i] = love.graphics.newQuad((i - 1) * a.frame_w, 0, a.frame_w, a.frame_h, image:getDimensions())
    end
    character.anims[anim_name] = { def = a, image = image, quads = quads }
  end
  return character
end

function TempleRenderer.new(map, temple, biome)
  local self = setmetatable({}, TempleRenderer)
  self.set = assets.biome(biome or "jungle")
  self.character = load_character(game_cfg.player_character or "hero")
  self.hero_flip = false -- dernière orientation horizontale (vrai = vers la gauche)
  self.map, self.temple = map, temple
  self.tilemap = Tilemap.new(map, self.set)
  self.lighting = Lighting.new(self.set.light)
  self.time = 0
  self.draw_list = {}   -- réutilisée à chaque image
  self.draw_count = 0
  return self
end

function TempleRenderer:update(dt)
  self.time = self.time + dt
end

function TempleRenderer:release()
  self.tilemap:release()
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

local function visible(tx, ty, ts, cam_x, cam_y, vw, vh)
  local x, y = tx * ts - cam_x, ty * ts - cam_y
  return x > -2 * ts and y > -2 * ts and x < vw + ts and y < vh + ts
end

function TempleRenderer:collect(player_x, player_y, player, cam_x, cam_y, vw, vh)
  self.draw_count = 0
  local t, ts = self.temple, self.set.def.tile_size
  local st = self.state -- état de visite (src/game/temple_state.lua), facultatif
  if t then
    for i, g in ipairs(t.gold) do
      if not (st and st.gold_taken[i]) and visible(g.tx, g.ty, ts, cam_x, cam_y, vw, vh) then
        self:push(g.ty * ts + 12, "coin", g.tx, g.ty)
      end
    end
    for i, c in ipairs(t.chests) do
      if visible(c.tx, c.ty, ts, cam_x, cam_y, vw, vh) then
        self:push(c.ty * ts + 14, (st and st.chests_opened[i]) and "chest_open" or "chest", c.tx, c.ty)
      end
    end
    for _, l in ipairs(t.locks) do
      if visible(l.tx, l.ty, ts, cam_x, cam_y, vw, vh) then
        if l.kind == "key" then
          if not (st and st.keys[l.id]) then self:push(l.ty * ts + 13, "key", l.tx, l.ty) end
        else
          self:push(l.ty * ts + 13, (st and st.levers[l.id]) and "lever_down" or "lever", l.tx, l.ty)
        end
      end
    end
    for _, e in ipairs(t.creatures) do
      if visible(e.tx, e.ty, ts, cam_x, cam_y, vw, vh) then self:push(e.ty * ts + 13, "creature", e.tx, e.ty, e.kind) end
    end
    if visible(t.treasure.tx, t.treasure.ty, ts, cam_x, cam_y, vw, vh) then
      self:push(t.treasure.ty * ts + 14, "treasure", t.treasure.tx, t.treasure.ty)
    end
  end
  self:push(player_y, "hero", player_x, player_y, player)
  -- Les entrées inutilisées (images précédentes) sont repoussées en fin de liste par le tri :
  -- la liste est réutilisée sans allocation.
  local list = self.draw_list
  for i = self.draw_count + 1, #list do list[i].sort = math.huge end
  table.sort(list, by_depth)
end

-- Dessin -----------------------------------------------------------------------

-- Orientation horizontale à partir des 8 directions (1=E … 8=NE) ; N et S gardent la précédente
local FLIP_BY_FACING = { false, false, nil, true, true, true, nil, false }

function TempleRenderer:draw_character(px, py, player, cam_x, cam_y)
  local c = self.character
  local flip = FLIP_BY_FACING[player.facing]
  if flip ~= nil then self.hero_flip = flip end

  -- Vue : de face (vers le bas), de dos (vers le haut) ou de profil (toutes les autres directions).
  -- Profil gauche : planche dédiée si elle existe (« _left »), sinon miroir de la planche de droite.
  local view = ""
  if player.facing == 3 and c.anims.idle_down then view = "_down"
  elseif player.facing == 7 and c.anims.idle_up then view = "_up"
  elseif self.hero_flip and c.anims.idle_left then view = "_left" end

  local anim, frame
  local hop = 0
  local progress = player:jump_progress()
  if progress > 0 then
    hop = math.floor(math.sin(progress * math.pi) * (c.def.jump_height or 10) + 0.5)
    anim = (view == "" and c.anims.jump) or c.anims["jump" .. view] or c.anims["idle" .. view]
    frame = 1
  elseif player:speed() > 5 then
    anim = c.anims["run" .. view]
    frame = math.floor(player.distance / anim.def.distance_per_frame) % anim.def.frames + 1
  else
    anim = c.anims["idle" .. view]
    frame = math.floor(self.time / anim.def.frame_time) % anim.def.frames + 1
  end

  local fx = math.floor(px - cam_x + 0.5)
  local fy = math.floor(py - cam_y + 0.5)
  -- Ombre au sol (rétrécit pendant le saut)
  love.graphics.setColor(0, 0, 0, 0.32)
  love.graphics.ellipse("fill", fx, fy - 1, 6 - math.floor(hop / 4), 2)
  love.graphics.setColor(1, 1, 1, 1)

  -- Les vues de face/de dos ne sont jamais retournées ; le profil l'est selon l'orientation
  local mirror = false
  if view == "" then mirror = self.hero_flip ~= (anim.def.facing == "left") end
  love.graphics.draw(anim.image, anim.quads[frame], fx, fy - hop, 0, mirror and -1 or 1, 1,
    anim.def.anchor_x, anim.def.anchor_y)
end

function TempleRenderer:draw_hero(px, py, player, cam_x, cam_y)
  if self.character then
    return self:draw_character(px, py, player, cam_x, cam_y)
  end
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
  elseif kind == "chest" then
    cell(def.chest_closed, e.a, e.b)
  elseif kind == "chest_open" then
    cell(def.chest_open, e.a, e.b)
  elseif kind == "lever" then
    cell(def.lever_up, e.a, e.b)
  elseif kind == "lever_down" then
    cell(def.lever_down, e.a, e.b)
  elseif kind == "key" then
    local bob = math.floor(self.time * 3) % 2
    lg.draw(set.objects, set.quad("objects", def.key[1], def.key[2]), e.a * ts - cam_x, e.b * ts - cam_y - bob)
  elseif kind == "creature" then
    local frames = def[e.c] or def.spider
    cell(frames[math.floor(self.time * 3 + e.a) % 2 + 1], e.a, e.b)
  elseif kind == "treasure" then
    cell(def.pedestal, e.a, e.b)
    local bob = math.floor(self.time * 2) % 2
    lg.draw(set.objects, set.quad("objects", def.artifact[1], def.artifact[2]),
      e.a * ts - cam_x, (e.b - 1) * ts - cam_y + 6 - bob)
  end
end

-- Pièges : au niveau du sol, dessinés avant tout le reste
function TempleRenderer:draw_traps(cam_x, cam_y, vw, vh)
  local t = self.temple
  if not t then return end
  local def, set, ts = self.set.def, self.set, self.set.def.tile_size
  local CELLS = { spikes = def.spikes_in, darts = def.dart_hole, fragile_floor = def.fragile_floor,
                  flames = def.flame_vent }
  for _, e in ipairs(t.traps) do
    if visible(e.tx, e.ty, ts, cam_x, cam_y, vw, vh) then
      local c = CELLS[e.kind] or def.spikes_in
      love.graphics.draw(set.objects, set.quad("objects", c[1], c[2]), e.tx * ts - cam_x, e.ty * ts - cam_y)
    end
  end
end

function TempleRenderer:collect_lights(px, py, cam_x, cam_y, vw, vh)
  local L, ts = self.lighting, self.set.def.tile_size
  L:begin_frame()
  local lh = self.character and self.character.def.light_height or 10
  L:add(px - cam_x, py - lh - cam_y, 60, 1.0, 0.92, 0.75) -- le héros éclaire autour de lui
  local flicker = (math.floor(self.time * 10) % 3) * 2
  for _, t in ipairs(self.tilemap.torches) do
    if visible(t.tx, t.ty, ts, cam_x, cam_y, vw + 48, vh + 48) then
      L:add(t.tx * ts + 8 - cam_x, t.ty * ts + 2 - cam_y, 52 + flicker, 1.0, 0.88, 0.50)
    end
  end
  local temple = self.temple
  if temple then
    for _, ex in ipairs(temple.exits) do
      if visible(ex.tx, ex.ty, ts, cam_x, cam_y, vw + 48, vh + 48) then
        L:add(ex.tx * ts + 8 - cam_x, ex.ty * ts + 8 - cam_y, 40, 0.9, 0.9, 0.7)
      end
    end
    local tr = temple.treasure
    if visible(tr.tx, tr.ty, ts, cam_x, cam_y, vw + 48, vh + 48) then
      L:add(tr.tx * ts + 8 - cam_x, tr.ty * ts - cam_y, 36, 0.3, 0.9, 0.9)
    end
  end
end

-- px, py : position interpolée des pieds du héros (pixels logiques) ; camera : render/camera
function TempleRenderer:draw(px, py, player, camera)
  local vw, vh = display.logical_w, display.logical_h
  local cam_x, cam_y = camera.x, camera.y
  self.tilemap:draw(cam_x, cam_y, vw, vh)
  self.tilemap:draw_torches(cam_x, cam_y, vw, vh, self.time)
  self:draw_traps(cam_x, cam_y, vw, vh)
  self:collect(px, py, player, cam_x, cam_y, vw, vh)
  for i = 1, self.draw_count do
    self:draw_entry(self.draw_list[i], cam_x, cam_y)
  end
  self:collect_lights(px, py, cam_x, cam_y, vw, vh)
  self.lighting:apply()
  self:draw_target_marker(cam_x, cam_y)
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

-- Une case a changé (porte ouverte, mur révélé) : reconstruire les blocs concernés
function TempleRenderer:tile_changed(tx, ty)
  self.tilemap:invalidate(tx, ty)
end

return TempleRenderer

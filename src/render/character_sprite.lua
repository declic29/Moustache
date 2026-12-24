-- src/render/character_sprite.lua — Le personnage principal (data/characters/<nom>.lua) : chargement
-- des planches et dessin animé (repos, course, saut ; vues de face, de dos, de profil).
-- Partagé par les temples et la carte du monde (Mission 09) : le chat y est le même.
local CharacterSprite = {}
CharacterSprite.__index = CharacterSprite

-- Direction (1=E … 8=NE) → profil tourné vers la gauche ? (nil : vue de face ou de dos)
local FLIP_BY_FACING = { false, false, nil, true, true, true, nil, false }

-- Retourne nil si une planche manque (le héros provisoire du biome est alors utilisé)
function CharacterSprite.load(name)
  local ok, def = pcall(require, "data.characters." .. name)
  if not ok then return nil end
  local self = setmetatable({ def = def, anims = {}, flip = false }, CharacterSprite)
  for anim_name, a in pairs(def.animations) do -- chargement : ordre sans effet
    if not love.filesystem.getInfo(a.image, "file") then return nil end
    local image = love.graphics.newImage(a.image)
    image:setFilter("nearest", "nearest")
    local quads = {}
    for i = 1, a.frames do
      quads[i] = love.graphics.newQuad((i - 1) * a.frame_w, 0, a.frame_w, a.frame_h, image:getDimensions())
    end
    self.anims[anim_name] = { def = a, image = image, quads = quads }
  end
  return self
end

-- Vêtements portés (data/garments.lua, ids de progression.garments) : calques dessinés par-dessus
-- chaque image (même découpe), dans l'ordre de data/garments.lua
function CharacterSprite:set_garments(ids)
  local owned = {}
  for _, id in ipairs(ids or {}) do owned[id] = true end
  self.layers = {}
  for _, g in ipairs(require("data.garments")) do
    if owned[g.id] and g.layer then
      local layer = {}
      for anim_name, a in pairs(self.anims) do -- chargement : ordre sans effet
        local path = a.def.image:gsub("%.png$", "__" .. g.layer .. ".png")
        if love.filesystem.getInfo(path, "file") then
          local img = love.graphics.newImage(path)
          img:setFilter("nearest", "nearest")
          -- Calque plus haut que la planche (chapeau, 17/12/2026) : lignes ajoutées en haut de chaque
          -- image ; découpe propre et dessin remonté d'autant
          local pad = img:getHeight() - a.image:getHeight()
          if pad > 0 then
            local quads = {}
            for i, q in ipairs(a.quads) do
              local qx, qy, qw, qh = q:getViewport()
              quads[i] = love.graphics.newQuad(qx, qy, qw, qh + pad, img:getWidth(), img:getHeight())
            end
            layer[anim_name] = { image = img, pad = pad, quads = quads }
          else
            layer[anim_name] = img
          end
        end
      end
      self.layers[#self.layers + 1] = layer
    end
  end
end

-- Dessine le personnage, pieds en (x, y) (pixels d'écran ou de monde déjà décalés).
-- player : facing, distance, jump_progress(), speed() ; time : horloge de l'animation de repos ;
-- scale : agrandissement (1 dans les temples, entier sur la carte).
-- flash (facultatif) : teinte { r, g, b } du corps (vêtements compris), ex. vert quand empoisonné.
function CharacterSprite:draw(x, y, player, time, scale, flash)
  scale = scale or 1
  local flip = FLIP_BY_FACING[player.facing]
  if flip ~= nil then self.flip = flip end

  -- Vue : de face (vers le bas), de dos (vers le haut) ou de profil (toutes les autres directions).
  -- Profil gauche : planche dédiée si elle existe (« _left »), sinon miroir de la planche de droite.
  local c = self
  local view = ""
  if player.facing == 3 and c.anims.idle_down then view = "_down"
  elseif player.facing == 7 and c.anims.idle_up then view = "_up"
  elseif self.flip and c.anims.idle_left then view = "_left" end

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
    frame = math.floor(time / anim.def.frame_time) % anim.def.frames + 1
  end

  local fx = math.floor(x + 0.5)
  local fy = math.floor(y + 0.5)
  -- Ombre au sol (rétrécit pendant le saut)
  love.graphics.setColor(0, 0, 0, 0.32)
  love.graphics.ellipse("fill", fx, fy - scale, (6 - math.floor(hop / 4)) * scale, 2 * scale)
  love.graphics.setColor(1, 1, 1, 1)

  -- Les vues de face/de dos ne sont jamais retournées ; le profil l'est selon l'orientation
  local mirror = false
  if view == "" then mirror = self.flip ~= (anim.def.facing == "left") end
  local function body()
    love.graphics.draw(anim.image, anim.quads[frame], fx, fy - hop * scale, 0, (mirror and -1 or 1) * scale, scale,
      anim.def.anchor_x, anim.def.anchor_y)
    for _, layer in ipairs(self.layers or {}) do
      local img
      for anim_name, a in pairs(self.anims) do -- recherche de l'animation courante : ordre sans effet
        if a == anim then img = layer[anim_name] end
      end
      if type(img) == "table" then
        love.graphics.draw(img.image, img.quads[frame], fx, fy - hop * scale, 0, (mirror and -1 or 1) * scale, scale,
          anim.def.anchor_x, anim.def.anchor_y + img.pad)
      elseif img then
        love.graphics.draw(img, anim.quads[frame], fx, fy - hop * scale, 0, (mirror and -1 or 1) * scale, scale,
          anim.def.anchor_x, anim.def.anchor_y)
      end
    end
  end
  if flash then love.graphics.setColor(flash[1], flash[2], flash[3], 1) end -- teinte (le pelage orange vire au vert)
  body()
  love.graphics.setColor(1, 1, 1, 1)
end

return CharacterSprite

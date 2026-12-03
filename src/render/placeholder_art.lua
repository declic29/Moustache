-- src/render/placeholder_art.lua — Graphismes PROVISOIRES dessinés par le code (Mission 04).
-- Aucun asset extérieur. Ces planches sont exportées en PNG (assets/gfx/placeholder_*.png) pour
-- servir de gabarits : le développeur peut les redessiner en gardant la même disposition
-- (voir data/tilesets/jungle.lua et ART_DIRECTION.md §11).
-- Déterministe : le « bruit » des textures vient de rng.hash32, jamais d'un tirage aléatoire.
local rng = require("src.core.rng")

local art = {}

local T = 16

-- Palette jungle (16 bits : teintes limitées, contrastes nets)
local C = {
  out = { 0.08, 0.07, 0.06 },
  floor = { 0.58, 0.52, 0.38 }, floor_hi = { 0.66, 0.60, 0.45 }, floor_lo = { 0.50, 0.45, 0.32 },
  mortar = { 0.42, 0.37, 0.26 },
  moss = { 0.31, 0.47, 0.22 }, moss_hi = { 0.42, 0.58, 0.28 }, moss_lo = { 0.22, 0.35, 0.16 },
  dirt = { 0.40, 0.30, 0.20 }, dirt_lo = { 0.32, 0.23, 0.15 },
  -- Dessus des murs : végétation sombre (jungle) — doit contraster nettement avec le sol
  top = { 0.17, 0.27, 0.14 }, top_hi = { 0.25, 0.37, 0.18 }, top_lo = { 0.11, 0.18, 0.09 },
  rim = { 0.40, 0.55, 0.26 }, rim2 = { 0.29, 0.42, 0.19 },
  face = { 0.30, 0.26, 0.19 }, face_hi = { 0.36, 0.31, 0.23 }, face_mortar = { 0.20, 0.17, 0.13 },
  face_base = { 0.12, 0.10, 0.08 },
  wood = { 0.50, 0.32, 0.16 }, wood_hi = { 0.62, 0.42, 0.22 }, wood_lo = { 0.36, 0.22, 0.11 },
  iron = { 0.30, 0.30, 0.32 }, iron_hi = { 0.55, 0.55, 0.58 },
  gold = { 0.95, 0.78, 0.22 }, gold_hi = { 1.00, 0.95, 0.60 }, gold_lo = { 0.70, 0.50, 0.12 },
  gem = { 0.25, 0.90, 0.85 }, gem_hi = { 0.75, 1.00, 0.98 }, gem_lo = { 0.10, 0.55, 0.60 },
  flame = { 1.00, 0.62, 0.18 }, flame_hi = { 1.00, 0.92, 0.50 }, flame_lo = { 0.85, 0.30, 0.10 },
  red = { 0.80, 0.18, 0.14 }, red_lo = { 0.55, 0.10, 0.08 },
  skin = { 0.93, 0.72, 0.55 }, skin_lo = { 0.78, 0.55, 0.40 },
  hat = { 0.55, 0.37, 0.18 }, hat_lo = { 0.40, 0.26, 0.12 }, hat_hi = { 0.66, 0.47, 0.25 },
  shirt = { 0.58, 0.60, 0.38 }, shirt_lo = { 0.45, 0.47, 0.28 },
  pants = { 0.36, 0.28, 0.20 }, boots = { 0.22, 0.15, 0.10 },
  bag = { 0.45, 0.30, 0.15 },
  spider = { 0.20, 0.18, 0.22 }, spider_hi = { 0.40, 0.36, 0.44 },
  snake = { 0.35, 0.55, 0.20 }, snake_lo = { 0.22, 0.38, 0.12 }, snake_hi = { 0.75, 0.70, 0.30 },
  scorpion = { 0.70, 0.45, 0.20 }, scorpion_lo = { 0.50, 0.30, 0.12 },
  stone = { 0.50, 0.47, 0.40 }, stone_lo = { 0.36, 0.33, 0.28 },
  light = { 1.00, 0.95, 0.70 },
  -- Style « jungle en ruines » (Mission 04, inspiration validée le 03/12/2026)
  grass = { 0.24, 0.35, 0.14 }, grass_hi = { 0.31, 0.44, 0.18 }, grass_lo = { 0.18, 0.27, 0.10 },
  grass_dark = { 0.15, 0.22, 0.09 }, grass_dark_lo = { 0.11, 0.17, 0.07 },
  leaf = { 0.36, 0.42, 0.16 }, leaf_hi = { 0.55, 0.58, 0.24 }, leaf_lo = { 0.22, 0.29, 0.11 },
  leaf_dark = { 0.10, 0.15, 0.07 },
  trunk = { 0.22, 0.16, 0.12 }, trunk_hi = { 0.33, 0.25, 0.18 }, trunk_lo = { 0.13, 0.09, 0.07 },
  ruin = { 0.62, 0.62, 0.58 }, ruin_hi = { 0.78, 0.78, 0.74 }, ruin_lo = { 0.42, 0.42, 0.40 },
  ruin_out = { 0.20, 0.20, 0.20 },
  glow_flower = { 0.45, 0.85, 0.85 },
}
art.palette = C

-- Outils de dessin sur ImageData -------------------------------------------

local function new_canvas(w, h)
  return love.image.newImageData(w, h)
end

local function px(img, x, y, c, a)
  if x >= 0 and y >= 0 and x < img:getWidth() and y < img:getHeight() then
    img:setPixel(x, y, c[1], c[2], c[3], a or 1)
  end
end

local function rect(img, x, y, w, h, c, a)
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do px(img, xx, yy, c, a) end
  end
end

local function noise(x, y, salt)
  return rng.hash32(x, y, salt) % 100
end

-- Variation de teinte d'un pixel (texture)
local function textured(img, ox, oy, x, y, base, hi, lo, salt)
  local n = noise(ox + x, oy + y, salt)
  local c = base
  if n < 12 then c = lo elseif n > 88 then c = hi end
  px(img, ox + x, oy + y, c)
end

-- Tuiles de sol --------------------------------------------------------------

local function grass_base(img, ox, oy, salt)
  for y = 0, T - 1 do
    for x = 0, T - 1 do
      local n = noise(ox + x, oy + y, salt)
      local c = C.grass
      if n < 14 then c = C.grass_lo elseif n > 90 then c = C.grass_hi end
      px(img, ox + x, oy + y, c)
    end
  end
  -- brins d'herbe : petits traits verticaux clairs au-dessus d'un pixel sombre
  for k = 0, 5 do
    local n = noise(ox + k, oy, salt + 3)
    local x, y = n % 15, (n * 7) % 14 + 1
    px(img, ox + x, oy + y, C.grass_hi); px(img, ox + x, oy + y + 1, C.grass_lo)
  end
end

local function blob(img, ox, oy, cx, cy, r, c, c_lo, salt)
  for y = -r, r do
    for x = -r, r do
      local d = x * x + y * y
      local n = noise(ox + cx + x, oy + cy + y, salt)
      if d <= r * r - (n % 4) then
        local edge = d > (r - 1) * (r - 1)
        local xx, yy = cx + x, cy + y
        if xx >= 0 and yy >= 0 and xx < T and yy < T then
          if edge then
            if (xx + yy) % 2 == 0 then px(img, ox + xx, oy + yy, c_lo) end -- bord tramé
          else
            px(img, ox + xx, oy + yy, c)
          end
        end
      end
    end
  end
end

local function floor_tile(img, ox, oy, variant)
  grass_base(img, ox, oy, 11 + variant)
  if variant == 3 or variant == 4 then -- tache d'herbe sombre / mousse
    blob(img, ox, oy, variant == 3 and 6 or 10, variant == 3 and 9 or 6, 6, C.grass_dark, C.grass_dark_lo, 31)
  elseif variant == 5 or variant == 6 then -- dalle ancienne qui affleure
    local x0, y0 = (variant == 5) and 2 or 5, (variant == 5) and 4 or 2
    local w, h = 10, 8
    for y = 0, h - 1 do
      for x = 0, w - 1 do
        local n = noise(ox + x0 + x, oy + y0 + y, 61)
        local corner = (x == 0 or x == w - 1) and (y == 0 or y == h - 1)
        if not corner and n > 30 then
          -- dalle usée, à moitié recouverte : peu contrastée pour ne pas ressembler à un objet
          local c = { 0.38, 0.42, 0.30 }
          if y == 0 or x == 0 then c = { 0.45, 0.48, 0.36 } elseif y == h - 1 or x == w - 1 then c = { 0.30, 0.34, 0.22 } end
          px(img, ox + x0 + x, oy + y0 + y, c)
        end
      end
    end
  elseif variant == 7 then -- terre nue
    blob(img, ox, oy, 8, 9, 5, C.dirt, C.dirt_lo, 71)
  end
end

-- Murs (autotiling 4 bits) ----------------------------------------------------
-- mask : voisins qui SONT des murs (N=1, E=2, S=4, O=8).
-- Vue 3/4 : dessus du mur sur toute la case ; si le voisin sud n'est pas un mur,
-- la face avant occupe les 7 rangées du bas.
local FACE_H = 7

-- Grappe de feuillage : disque olive, reflet jaune en haut à gauche, ombre en bas à droite
local function leaf_cluster(img, ox, oy, cx, cy, r, clip_top, clip_bottom, clip_left, clip_right, dim)
  for y = -r, r do
    for x = -r, r do
      local xx, yy = cx + x, cy + y
      if xx >= clip_left and xx <= clip_right and yy >= clip_top and yy <= clip_bottom then
        local d = x * x + y * y
        if d <= r * r then
          local c = C.leaf
          local hl = (x + y) < -r * 0.6 and d > (r * 0.3) ^ 2
          local sh = (x + y) > r * 0.5
          if d > (r - 1) * (r - 1) and sh then c = C.leaf_dark
          elseif sh then c = C.leaf_lo
          elseif hl then c = C.leaf_hi end
          local n = noise(ox + xx, oy + yy, 97)
          if c == C.leaf and n < 4 then c = C.leaf_hi end
          if c == C.leaf and n > 95 then c = C.leaf_lo end
          if dim then -- sous-bois : une teinte plus sombre pour faire ressortir les grands arbres
            if c == C.leaf_hi then c = C.leaf elseif c == C.leaf then c = C.leaf_lo
            elseif c == C.leaf_lo then c = C.leaf_dark end
          end
          px(img, ox + xx, oy + yy, c)
        end
      end
    end
  end
end

-- mask : voisins qui SONT des murs (N=1, E=2, S=4, O=8).
-- Vue 3/4 : la canopée couvre la case ; côtés ouverts : bord bosselé laissant voir l'herbe ;
-- voisin sud ouvert : troncs, racines et ombre sous la canopée (la « face » du mur).
local function wall_tile(img, ox, oy, mask)
  local n_open = mask % 2 == 0
  local e_open = math.floor(mask / 2) % 2 == 0
  local s_open = math.floor(mask / 4) % 2 == 0
  local w_open = math.floor(mask / 8) % 2 == 0
  local canopy_bottom = s_open and (T - FACE_H) or T - 1

  -- Fond : herbe (visible entre les bosses du bord) puis masse sombre de la canopée
  grass_base(img, ox, oy, 401)
  local top_margin = n_open and 2 or 0
  local left_margin = w_open and 2 or 0
  local right_margin = e_open and 2 or 0
  for y = top_margin, canopy_bottom do
    for x = left_margin, T - 1 - right_margin do px(img, ox + x, oy + y, C.leaf_dark) end
  end

  if s_open then
    -- Ombre profonde sous la canopée, puis troncs et racines
    for y = canopy_bottom + 1, T - 1 do
      for x = 0, T - 1 do
        local shade = (y <= canopy_bottom + 2) and C.grass_dark_lo or C.grass_dark
        px(img, ox + x, oy + y, shade)
      end
    end
    for _, tx in ipairs({ 3, 11 }) do
      for y = canopy_bottom - 1, T - 2 do
        px(img, ox + tx, oy + y, C.trunk); px(img, ox + tx + 1, oy + y, C.trunk_lo)
        if y % 3 == 0 then px(img, ox + tx, oy + y, C.trunk_hi) end
      end
      px(img, ox + tx - 1, oy + T - 2, C.trunk); px(img, ox + tx + 2, oy + T - 2, C.trunk_lo) -- racines
      px(img, ox + tx - 2, oy + T - 1, C.trunk_lo); px(img, ox + tx + 3, oy + T - 1, C.trunk_lo)
    end
  end

  -- Grappes de feuillage (positions fixes : les cases voisines se raccordent)
  local ct = n_open and 2 or -4
  local cb = s_open and canopy_bottom + 1 or T + 3
  local cl = w_open and 1 or -4
  local cr = e_open and T - 2 or T + 3
  local clusters = { { 4, 3, 5 }, { 12, 4, 5 }, { 8, 9, 5 }, { 2, 12, 4 }, { 14, 12, 4 }, { 8, 1, 3 } }
  for _, c in ipairs(clusters) do
    if c[2] - c[3] <= cb then
      leaf_cluster(img, ox, oy, c[1], c[2], c[3], ct, cb, cl, cr, mask == 15)
    end
  end
end

-- Recouvrements et éléments de décor (fond transparent) -----------------------

local function overlay_secret(img, ox, oy)
  -- fissure discrète sur la face du mur
  local pts = { { 8, 10 }, { 8, 11 }, { 9, 12 }, { 9, 13 }, { 8, 14 }, { 7, 12 } }
  for _, p in ipairs(pts) do px(img, ox + p[1], oy + p[2], C.face_mortar) end
  px(img, ox + 10, oy + 11, C.face_hi)
end

local function overlay_vines(img, ox, oy, salt)
  for x = 0, T - 1 do
    local n = noise(ox + x, oy, salt)
    if n < 45 then
      local len = 2 + n % 6
      for y = T - FACE_H, T - FACE_H + len do
        px(img, ox + x, oy + y, (y + x) % 3 == 0 and C.moss_hi or C.moss)
      end
    end
  end
end

local function overlay_torch(img, ox, oy, frame)
  -- Pilier de pierre surmonté d'une flamme, posé devant la lisière
  local base = T - 1
  for y = base - 9, base do
    for x = 6, 9 do
      local c = C.ruin
      if x == 6 then c = C.ruin_hi elseif x == 9 then c = C.ruin_lo end
      if y == base then c = C.ruin_out end
      px(img, ox + x, oy + y, c)
    end
  end
  for x = 5, 10 do px(img, ox + x, oy + base - 10, C.ruin_hi); px(img, ox + x, oy + base - 9, C.ruin_lo) end
  local flick = frame == 0 and 0 or 1
  rect(img, ox + 6, oy + base - 13 + flick, 4, 3, C.flame)
  rect(img, ox + 7, oy + base - 15 + flick, 2, 2, C.flame_hi)
  px(img, ox + 7 + flick, oy + base - 16 + flick, C.flame_hi)
end

-- Face de ruine : muret de pierres grises qui remplace les troncs par endroits
local function overlay_ruin_face(img, ox, oy, variant)
  local top = T - FACE_H
  local stones = variant == 0 and { { 0, 5 }, { 5, 6 }, { 11, 5 } } or { { 0, 3 }, { 3, 7 }, { 10, 6 } }
  for row = 0, 1 do
    local y0 = top + row * 3 + 1
    for k, st in ipairs(stones) do
      local x0 = (st[1] + row * 3) % T
      for y = 0, 2 do
        for x = 0, st[2] - 2 do
          local xx = (x0 + x) % T
          local c = C.ruin
          if y == 0 then c = C.ruin_hi elseif y == 2 then c = C.ruin_lo end
          if x == 0 then c = C.ruin_out end
          px(img, ox + xx, oy + y0 + y, c)
        end
      end
    end
  end
  for x = 0, T - 1 do px(img, ox + x, oy + T - 1, C.ruin_out) end
end

local function overlay_shadow(img, ox, oy, kind)
  for y = 0, T - 1 do
    for x = 0, T - 1 do
      local a = 0
      if kind == "top" or kind == "corner" then
        if y == 0 then a = 0.45 elseif y == 1 then a = 0.32 elseif y == 2 then a = 0.18 elseif y == 3 then a = 0.08 end
      end
      if kind == "left" or kind == "corner" then
        local b = 0
        if x == 0 then b = 0.30 elseif x == 1 then b = 0.15 end
        a = math.max(a, b)
      end
      if a > 0 then px(img, ox + x, oy + y, { 0, 0, 0 }, a) end
    end
  end
end

local function door_tile(img, ox, oy, open)
  floor_tile(img, ox, oy, 0)
  -- Encadrement de pierre
  rect(img, ox, oy, 3, T, C.ruin); rect(img, ox + T - 3, oy, 3, T, C.ruin)
  rect(img, ox, oy, T, 3, C.ruin)
  for y = 0, T - 1 do px(img, ox, oy + y, C.ruin_hi); px(img, ox + 2, oy + y, C.ruin_out); px(img, ox + T - 3, oy + y, C.ruin_out) end
  for x = 0, T - 1 do px(img, ox + x, oy, C.ruin_hi); px(img, ox + x, oy + 2, C.ruin_lo) end
  if not open then
    rect(img, ox + 3, oy + 3, T - 6, T - 3, C.wood)
    for y = 3, T - 1 do px(img, ox + 6, oy + y, C.wood_lo); px(img, ox + 9, oy + y, C.wood_lo) end
    for x = 3, T - 4 do px(img, ox + x, oy + 6, C.iron); px(img, ox + x, oy + 12, C.iron) end
    px(img, ox + 4, oy + 4, C.wood_hi); px(img, ox + 7, oy + 4, C.wood_hi); px(img, ox + 10, oy + 4, C.wood_hi)
    rect(img, ox + 7, oy + 8, 2, 2, C.iron_hi) -- serrure
  else
    rect(img, ox + 3, oy + 3, T - 6, 2, { 0.12, 0.10, 0.08 })
  end
end

local function exit_tile(img, ox, oy, entrance)
  floor_tile(img, ox, oy, 0)
  local tint = entrance and { 0.55, 0.70, 0.95 } or C.light
  for y = 0, T - 1 do
    for x = 0, T - 1 do
      local a = 0.55 - y * 0.03
      if (x + y) % 4 == 0 then a = a + 0.1 end
      if a > 0 then
        local r, g, b = img:getPixel(ox + x, oy + y)
        img:setPixel(ox + x, oy + y, r + (tint[1] - r) * a, g + (tint[2] - g) * a, b + (tint[3] - b) * a, 1)
      end
    end
  end
  if entrance then -- marches
    for k = 0, 2 do for x = 2, 13 do px(img, ox + x, oy + 4 + k * 4, C.floor_lo) end end
  end
end

local function rubble_tile(img, ox, oy)
  local stones = { { 3, 9, 5 }, { 8, 6, 6 }, { 10, 11, 5 }, { 2, 4, 4 }, { 11, 2, 4 }, { 6, 12, 3 } }
  for _, s in ipairs(stones) do
    local x0, y0, r = s[1], s[2], s[3]
    for y = 0, r - 1 do
      for x = 0, r - 1 do
        local edge = (x == 0 or y == 0 or x == r - 1 or y == r - 1)
        if not ((x == 0 or x == r - 1) and (y == 0 or y == r - 1)) then
          px(img, ox + x0 + x, oy + y0 + y, edge and C.ruin_out or (y < 2 and C.ruin_hi or C.ruin))
        end
      end
    end
  end
end

local function decor(img, ox, oy, kind)
  if kind == "grass" then
    for _, b in ipairs({ { 4, 11 }, { 6, 10 }, { 8, 12 }, { 10, 10 }, { 12, 11 } }) do
      for k = 0, 3 do px(img, ox + b[1] + (k % 2), oy + b[2] - k, k < 2 and C.moss or C.moss_hi) end
    end
  elseif kind == "roots" then
    local x, y = 1, 7
    for i = 0, 14 do
      px(img, ox + x, oy + y, C.wood_lo); px(img, ox + x, oy + y + 1, C.dirt_lo)
      x = x + 1
      if i % 4 == 1 then y = y + 1 elseif i % 4 == 3 then y = y - 1 end
    end
  elseif kind == "pebbles" then
    for _, s in ipairs({ { 4, 5 }, { 10, 9 }, { 6, 12 }, { 12, 4 } }) do
      px(img, ox + s[1], oy + s[2], C.stone); px(img, ox + s[1] + 1, oy + s[2], C.stone_lo)
      px(img, ox + s[1], oy + s[2] - 1, C.rim)
    end
  elseif kind == "glow" then
    for _, f in ipairs({ { 6, 9 }, { 10, 6 } }) do
      px(img, ox + f[1], oy + f[2] + 1, C.grass_hi); px(img, ox + f[1], oy + f[2] + 2, C.grass_hi)
      px(img, ox + f[1], oy + f[2], C.glow_flower); px(img, ox + f[1] - 1, oy + f[2] - 1, C.glow_flower)
      px(img, ox + f[1] + 1, oy + f[2] - 1, C.gem_hi)
    end
  elseif kind == "flowers" then
    for _, f in ipairs({ { 5, 8 }, { 10, 11 }, { 8, 5 } }) do
      px(img, ox + f[1], oy + f[2] + 1, C.moss); px(img, ox + f[1], oy + f[2] + 2, C.moss)
      px(img, ox + f[1] - 1, oy + f[2], C.red); px(img, ox + f[1] + 1, oy + f[2], C.red)
      px(img, ox + f[1], oy + f[2] - 1, C.red); px(img, ox + f[1], oy + f[2], C.gold)
    end
  end
end

-- Grand arbre vu de dessus (48×48) : grappes superposées, contour sombre, reflets en haut à gauche
local function big_tree(img, ox, oy, variant)
  local S = 48
  local clusters = variant == 0
    and { { 24, 26, 18 }, { 15, 17, 10 }, { 32, 16, 10 }, { 14, 32, 10 }, { 34, 33, 10 }, { 24, 12, 9 }, { 24, 26, 10 } }
    or { { 24, 25, 19 }, { 12, 22, 10 }, { 36, 22, 10 }, { 22, 12, 10 }, { 28, 36, 10 }, { 17, 34, 9 }, { 26, 22, 9 } }
  -- Ombre/contour : disque légèrement plus grand en vert très sombre
  for y = 0, S - 1 do
    for x = 0, S - 1 do
      local dx, dy = x + 0.5 - 24, y + 0.5 - 25
      if dx * dx + dy * dy <= 22 * 22 then px(img, ox + x, oy + y, C.leaf_dark) end
    end
  end
  for i = 2, #clusters do
    local c = clusters[i]
    leaf_cluster(img, ox, oy, c[1], c[2], c[3], 0, S - 1, 0, S - 1)
  end
  local c = clusters[1]
  -- reflet central
  for y = -6, 6 do
    for x = -6, 6 do
      if x * x + y * y <= 30 and noise(ox + x, oy + y, 501 + variant) < 30 then
        px(img, ox + c[1] + x - 4, oy + c[2] + y - 5, C.leaf_hi)
      end
    end
  end
end

-- Planche de tuiles : 16 colonnes × 4 rangées de 16 px, puis grands arbres (48×48) ----------
function art.tiles()
  local img = new_canvas(T * 16, T * 4 + 48)
  for v = 0, 7 do floor_tile(img, v * T, 0, v) end
  for mask = 0, 15 do wall_tile(img, mask * T, T, mask) end
  local y2 = 2 * T
  overlay_secret(img, 0, y2)
  overlay_vines(img, T, y2, 201); overlay_vines(img, 2 * T, y2, 202)
  overlay_torch(img, 3 * T, y2, 0); overlay_torch(img, 4 * T, y2, 1)
  overlay_shadow(img, 5 * T, y2, "top"); overlay_shadow(img, 6 * T, y2, "left"); overlay_shadow(img, 7 * T, y2, "corner")
  door_tile(img, 8 * T, y2, false); door_tile(img, 9 * T, y2, true)
  exit_tile(img, 10 * T, y2, false); exit_tile(img, 11 * T, y2, true)
  rubble_tile(img, 12 * T, y2)
  local y3 = 3 * T
  decor(img, 0, y3, "grass"); decor(img, T, y3, "roots"); decor(img, 2 * T, y3, "pebbles"); decor(img, 3 * T, y3, "flowers")
  decor(img, 4 * T, y3, "glow")
  overlay_ruin_face(img, 13 * T, y2, 0); overlay_ruin_face(img, 14 * T, y2, 1)
  big_tree(img, 0, 4 * T, 0); big_tree(img, 48, 4 * T, 1)
  return img
end

-- Objets et créatures : 16 colonnes × 3 rangées de 16 px ------------------------
local function coin(img, ox, oy, frame)
  local widths = { 6, 4, 2, 4 }
  local w = widths[frame + 1]
  local x0 = 8 - math.floor(w / 2)
  for y = 5, 11 do
    for x = x0, x0 + w - 1 do
      local edge = (x == x0 or x == x0 + w - 1 or y == 5 or y == 11)
      px(img, ox + x, oy + y, edge and C.gold_lo or C.gold)
    end
  end
  if w >= 4 then px(img, ox + x0 + 1, oy + 6, C.gold_hi); px(img, ox + x0 + 1, oy + 7, C.gold_hi) end
  px(img, ox + 6, oy + 13, { 0, 0, 0 }, 0.3); px(img, ox + 8, oy + 13, { 0, 0, 0 }, 0.3)
end

local function chest(img, ox, oy, open)
  rect(img, ox + 2, oy + 7, 12, 7, C.wood)
  rect(img, ox + 2, oy + 13, 12, 1, C.wood_lo)
  for x = 2, 13 do px(img, ox + x, oy + 10, C.iron) end
  rect(img, ox + 2, oy + 7, 1, 7, C.wood_lo); rect(img, ox + 13, oy + 7, 1, 7, C.wood_lo)
  if open then
    rect(img, ox + 3, oy + 7, 10, 2, C.gold); px(img, ox + 5, oy + 7, C.gold_hi); px(img, ox + 9, oy + 7, C.gold_hi)
    rect(img, ox + 2, oy + 2, 12, 4, C.wood_lo); rect(img, ox + 3, oy + 3, 10, 2, C.wood)
  else
    rect(img, ox + 2, oy + 4, 12, 3, C.wood_hi)
    for x = 2, 13 do px(img, ox + x, oy + 4, C.wood_lo) end
    rect(img, ox + 7, oy + 8, 2, 3, C.gold)
  end
  for x = 3, 12 do px(img, ox + x, oy + 14, { 0, 0, 0 }, 0.35) end
end

local function lever(img, ox, oy, down)
  rect(img, ox + 4, oy + 11, 8, 3, C.stone); for x = 4, 11 do px(img, ox + x, oy + 11, C.rim) end
  if down then
    for k = 0, 5 do px(img, ox + 8 + k, oy + 11 - math.floor(k / 2), C.iron) end
    rect(img, ox + 13, oy + 7, 2, 2, C.red)
  else
    for k = 0, 5 do px(img, ox + 8 - k, oy + 11 - k, C.iron) end
    rect(img, ox + 2, oy + 4, 2, 2, C.red)
  end
end

local function key(img, ox, oy)
  for _, p in ipairs({ { 4, 6 }, { 5, 5 }, { 6, 5 }, { 7, 6 }, { 7, 7 }, { 6, 8 }, { 5, 8 }, { 4, 7 } }) do
    px(img, ox + p[1], oy + p[2], C.gold)
  end
  for x = 8, 12 do px(img, ox + x, oy + 7, C.gold) end
  px(img, ox + 11, oy + 8, C.gold); px(img, ox + 12, oy + 9, C.gold); px(img, ox + 9, oy + 8, C.gold)
  px(img, ox + 5, oy + 6, C.gold_hi)
end

local function pedestal(img, ox, oy)
  rect(img, ox + 3, oy + 9, 10, 6, C.stone); rect(img, ox + 2, oy + 8, 12, 2, C.rim)
  rect(img, ox + 3, oy + 14, 10, 1, C.stone_lo)
  for y = 10, 13 do px(img, ox + 3, oy + y, C.rim2); px(img, ox + 12, oy + y, C.stone_lo) end
end

local function artifact(img, ox, oy)
  local rows = { { 7, 2 }, { 6, 4 }, { 5, 6 }, { 5, 6 }, { 6, 4 }, { 7, 2 } }
  for i, r in ipairs(rows) do
    for x = r[1], r[1] + r[2] - 1 do
      px(img, ox + x, oy + 1 + i, (x < 8) and C.gem_hi or C.gem)
    end
  end
  px(img, ox + 6, oy + 4, { 1, 1, 1 }); px(img, ox + 9, oy + 6, C.gem_lo); px(img, ox + 8, oy + 7, C.gem_lo)
end

local function spikes(img, ox, oy, out)
  for _, h in ipairs({ { 3, 3 }, { 9, 3 }, { 6, 8 }, { 12, 8 }, { 3, 12 }, { 9, 12 } }) do
    px(img, ox + h[1], oy + h[2], C.out); px(img, ox + h[1] + 1, oy + h[2], C.out)
    if out then
      px(img, ox + h[1], oy + h[2] - 1, C.iron_hi); px(img, ox + h[1] + 1, oy + h[2] - 1, C.iron)
      px(img, ox + h[1], oy + h[2] - 2, C.iron_hi)
    end
  end
end

local function dart_hole(img, ox, oy)
  rect(img, ox + 6, oy + 6, 4, 3, C.out); px(img, ox + 7, oy + 5, C.face_mortar); px(img, ox + 8, oy + 9, C.rim2)
end

local function fragile_floor(img, ox, oy)
  local pts = { { 3, 4 }, { 4, 5 }, { 5, 5 }, { 6, 6 }, { 7, 8 }, { 8, 8 }, { 9, 9 }, { 10, 11 }, { 12, 6 }, { 11, 7 }, { 6, 10 }, { 5, 11 } }
  for _, p in ipairs(pts) do px(img, ox + p[1], oy + p[2], C.out) end
  px(img, ox + 4, oy + 12, C.stone_lo); px(img, ox + 11, oy + 3, C.stone_lo)
end

local function flame_vent(img, ox, oy, burning, frame)
  rect(img, ox + 5, oy + 10, 6, 4, C.iron); rect(img, ox + 6, oy + 11, 4, 2, C.out)
  if burning then
    local f = frame or 0
    rect(img, ox + 5, oy + 5 - f, 6, 6, C.flame)
    rect(img, ox + 6, oy + 2 - f, 4, 5, C.flame_hi)
    px(img, ox + 4, oy + 8, C.flame_lo); px(img, ox + 11, oy + 7, C.flame_lo)
  end
end

local function spider(img, ox, oy, frame)
  local lift = frame
  rect(img, ox + 6, oy + 6, 4, 4, C.spider); rect(img, ox + 7, oy + 10, 2, 2, C.spider)
  px(img, ox + 7, oy + 7, C.red); px(img, ox + 8, oy + 7, C.red)
  px(img, ox + 6, oy + 6, C.spider_hi)
  for i = 0, 3 do
    local y = oy + 6 + i * 1 + ((i + lift) % 2)
    px(img, ox + 5, y, C.spider); px(img, ox + 4, y + 1, C.spider); px(img, ox + 3, y + 2, C.spider)
    px(img, ox + 10, y, C.spider); px(img, ox + 11, y + 1, C.spider); px(img, ox + 12, y + 2, C.spider)
  end
end

local function snake(img, ox, oy, frame)
  local body = { { 3, 12 }, { 4, 12 }, { 5, 11 }, { 6, 11 }, { 7, 12 }, { 8, 12 }, { 9, 11 }, { 10, 10 }, { 10, 9 }, { 10, 8 } }
  for i, p in ipairs(body) do
    local dy = (frame == 1 and i % 2 == 0) and -1 or 0
    px(img, ox + p[1], oy + p[2] + dy, C.snake); px(img, ox + p[1], oy + p[2] + 1 + dy, C.snake_lo)
  end
  rect(img, ox + 9, oy + 5, 4, 3, C.snake); px(img, ox + 12, oy + 5, C.snake_hi)
  px(img, ox + 11, oy + 6, C.out)
  if frame == 1 then px(img, ox + 13, oy + 7, C.red); px(img, ox + 14, oy + 7, C.red) end
end

local function scorpion(img, ox, oy, frame)
  rect(img, ox + 5, oy + 9, 6, 3, C.scorpion); for x = 5, 10 do px(img, ox + x, oy + 11, C.scorpion_lo) end
  -- pinces
  rect(img, ox + 2, oy + 9, 2, 2, C.scorpion); rect(img, ox + 12, oy + 9, 2, 2, C.scorpion)
  -- queue relevée
  local tail = { { 10, 8 }, { 11, 7 }, { 11, 6 }, { 10, 5 }, { 9, 5 } }
  for _, p in ipairs(tail) do px(img, ox + p[1], oy + p[2] - frame, C.scorpion) end
  px(img, ox + 8, oy + 6 - frame, C.red)
  for x = 5, 10, 2 do px(img, ox + x, oy + 12, C.scorpion_lo) end
end

function art.objects()
  local img = new_canvas(T * 16, T * 3)
  for f = 0, 3 do coin(img, f * T, 0, f) end
  chest(img, 4 * T, 0, false); chest(img, 5 * T, 0, true)
  lever(img, 6 * T, 0, false); lever(img, 7 * T, 0, true)
  key(img, 8 * T, 0); pedestal(img, 9 * T, 0); artifact(img, 10 * T, 0)
  spikes(img, 0, T, false); spikes(img, T, T, true)
  dart_hole(img, 2 * T, T); fragile_floor(img, 3 * T, T)
  flame_vent(img, 4 * T, T, false); flame_vent(img, 5 * T, T, true, 0); flame_vent(img, 6 * T, T, true, 1)
  spider(img, 0, 2 * T, 0); spider(img, T, 2 * T, 1)
  snake(img, 2 * T, 2 * T, 0); snake(img, 3 * T, 2 * T, 1)
  scorpion(img, 4 * T, 2 * T, 0); scorpion(img, 5 * T, 2 * T, 1)
  return img
end

-- Héros : 16×24, 4 images de marche × 5 directions (S, SE, E, NE, N) -----------------
-- Les directions SO, O, NO sont obtenues par miroir horizontal au dessin.
local HW, HH = 16, 24

local function hero_frame(img, ox, oy, dir, frame)
  local front = (dir == 1 or dir == 2)      -- S, SE : visage visible
  local back = (dir == 4 or dir == 5)       -- NE, N : de dos
  local side = (dir == 3)                   -- E : profil
  local shift = (dir == 2 or dir == 3 or dir == 4) and 1 or 0
  local step = (frame == 1) and 1 or ((frame == 3) and -1 or 0)
  local bob = (frame == 1 or frame == 3) and 1 or 0
  local y0 = oy + bob

  -- Ombre
  for x = 4, 11 do px(img, ox + x, oy + 23, { 0, 0, 0 }, 0.35) end
  -- Jambes et bottes
  local lx, rx = 5 + shift, 9 + shift
  if side then lx, rx = 6, 8 end
  rect(img, ox + lx, y0 + 18 + math.max(0, step), 2, 3 - math.max(0, step), C.pants)
  rect(img, ox + rx, y0 + 18 + math.max(0, -step), 2, 3 - math.max(0, -step), C.pants)
  rect(img, ox + lx, y0 + 21, 2, 2 - bob, C.boots)
  rect(img, ox + rx, y0 + 21, 2, 2 - bob, C.boots)
  -- Corps
  rect(img, ox + 4 + shift, y0 + 12, 8 - (side and 1 or 0), 7, C.shirt)
  for y = 12, 18 do px(img, ox + 4 + shift, y0 + y, C.shirt_lo) end
  -- Sangle et sacoche
  if front then
    for k = 0, 5 do px(img, ox + 5 + shift + k, y0 + 12 + k, C.bag) end
    rect(img, ox + 10 + shift, y0 + 16, 3, 3, C.bag)
  elseif back then
    for k = 0, 5 do px(img, ox + 10 + shift - k, y0 + 12 + k, C.bag) end
  else
    rect(img, ox + 4, y0 + 15, 3, 3, C.bag)
  end
  -- Bras (balancement)
  local arm = (frame == 1) and 1 or ((frame == 3) and -1 or 0)
  if not side then
    rect(img, ox + 3 + shift, y0 + 13 + arm, 1, 4, C.skin_lo)
    rect(img, ox + 12 + shift, y0 + 13 - arm, 1, 4, C.skin_lo)
  else
    rect(img, ox + 8, y0 + 13 + arm, 2, 4, C.skin_lo)
  end
  -- Foulard rouge (couleur signature)
  rect(img, ox + 4 + shift, y0 + 11, 8 - (side and 1 or 0), 2, C.red)
  if back then px(img, ox + 7 + shift, y0 + 13, C.red_lo); px(img, ox + 8 + shift, y0 + 14, C.red_lo) end
  -- Tête
  if back then
    -- de dos : cheveux sous le chapeau, nuque visible
    rect(img, ox + 5 + shift, y0 + 6, 6, 4, { 0.30, 0.20, 0.12 })
    rect(img, ox + 6 + shift, y0 + 10, 4, 1, C.skin_lo)
  else
    rect(img, ox + 5 + shift, y0 + 5, 6, 6, C.skin)
  end
  if front then
    px(img, ox + 6 + shift + (dir == 2 and 1 or 0), y0 + 8, C.out)
    px(img, ox + 9 + shift, y0 + 8, C.out)
    px(img, ox + 5 + shift, y0 + 10, C.skin_lo)
  elseif side then
    px(img, ox + 9, y0 + 8, C.out); px(img, ox + 11, y0 + 9, C.skin)
  end
  -- Chapeau à large bord
  rect(img, ox + 2 + shift, y0 + 4, 12, 2, C.hat)
  for x = 2, 13 do px(img, ox + x + shift, y0 + 5, C.hat_lo) end
  rect(img, ox + 5 + shift, y0 + 1, 6, 3, C.hat)
  px(img, ox + 5 + shift, y0 + 1, C.hat_hi); px(img, ox + 6 + shift, y0 + 1, C.hat_hi)
  for x = 5, 10 do px(img, ox + x + shift, y0 + 3, C.hat_lo) end
end

function art.hero()
  local img = new_canvas(HW * 4, HH * 5)
  for dir = 1, 5 do
    for frame = 0, 3 do hero_frame(img, frame * HW, (dir - 1) * HH, dir, frame) end
  end
  return img
end

-- Texture de lumière : disque à paliers (aspect pixel art), utilisée par render/lighting.lua
function art.light(radius)
  -- Halo doux à paliers tramés (aspect pixel art)
  local size = radius * 2
  local img = new_canvas(size, size)
  local bands = { 1.0, 0.85, 0.68, 0.50, 0.33, 0.18 }
  for y = 0, size - 1 do
    for x = 0, size - 1 do
      local d = math.sqrt((x + 0.5 - radius) ^ 2 + (y + 0.5 - radius) ^ 2) / radius
      local v = 0
      if d < 1 then
        local f = d * #bands
        local k = math.floor(f) + 1
        local frac = f - math.floor(f)
        if frac > 0.7 and (x + y) % 2 == 0 then k = k + 1 end -- tramage entre paliers
        v = bands[k] or 0
      end
      img:setPixel(x, y, v, v, v, 1)
    end
  end
  return img
end

return art

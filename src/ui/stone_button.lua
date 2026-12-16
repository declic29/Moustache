-- src/ui/stone_button.lua — Dessin d'un bouton « pierre orange » (14/12/2026), le même que les cases du
-- menu pause (assets/gfx/stone_button.png, _sources/ui/make_stone_button.py) : bouts gauche et droit fixes,
-- milieu étiré à la largeur voulue, agrandi d'un facteur entier (pixel art) ; libellé en lettrage BD brun
-- gravé (reflet clair dessous) ; la pierre s'éclaire à l'appui.
local StoneButton = {}

local IMAGE = "assets/gfx/stone_button.png"
local FONT_PATH = "assets/fonts/Bangers-Regular.ttf"
local CAP = 12 -- px de chaque bout (biseaux) dans l'image
local img, quads, fonts = nil, nil, {}

function StoneButton.image()
  if img == nil then
    img = false
    if love.filesystem.getInfo(IMAGE, "file") then
      img = love.graphics.newImage(IMAGE)
      img:setFilter("nearest", "nearest")
      local w, h = img:getDimensions()
      quads = {
        left = love.graphics.newQuad(0, 0, CAP, h, w, h),
        mid = love.graphics.newQuad(CAP, 0, w - 2 * CAP, h, w, h),
        right = love.graphics.newQuad(w - CAP, 0, CAP, h, w, h),
      }
    end
  end
  return img or nil
end

local function font(size)
  if not fonts[size] then
    fonts[size] = love.filesystem.getInfo(FONT_PATH, "file") and love.graphics.newFont(FONT_PATH, size)
      or love.graphics.newFont(size)
  end
  return fonts[size]
end

-- Facteur d'agrandissement pour une hauteur de bouton voulue (en unités d'écran)
function StoneButton.scale_for(height)
  local im = StoneButton.image()
  if not im then return 1 end
  return math.max(1, math.floor(height / im:getHeight() + 0.5))
end

-- Hauteur et largeur minimale du bouton à l'échelle k
function StoneButton.size(k)
  local im = StoneButton.image()
  if not im then return 0, 0 end
  return im:getHeight() * k, im:getWidth() * k
end

-- Largeur nécessaire pour un libellé à l'échelle k (texte + bouts biseautés)
function StoneButton.width_for(label, k)
  local im = StoneButton.image()
  if not im then return 0 end
  local f = font(math.max(14, math.floor(im:getHeight() * k * 0.62)))
  return f:getWidth(label) + 2 * CAP * k + 4 * k
end

-- Dessine le bouton b ({ x, y, w, h, label, down }) à l'échelle k
function StoneButton.draw(b, k)
  local im = StoneButton.image()
  if not im then return false end
  local lg = love.graphics
  lg.push("all")
  local iw, ih = im:getDimensions()
  local y = math.floor(b.y + (b.h - ih * k) / 2)
  local mid_w = math.max(0, b.w - 2 * CAP * k)
  if b.down then lg.setColor(1, 1, 0.82, 1) else lg.setColor(1, 1, 1, 1) end
  lg.draw(im, quads.left, b.x, y, 0, k, k)
  lg.draw(im, quads.mid, b.x + CAP * k, y, 0, mid_w / (iw - 2 * CAP), k)
  lg.draw(im, quads.right, b.x + CAP * k + mid_w, y, 0, k, k)
  if b.down then -- appui : la pierre s'éclaire
    lg.setColor(1, 1, 0.85, 0.3)
    lg.rectangle("fill", b.x + 3 * k, y + 3 * k, b.w - 6 * k, ih * k - 6 * k, 2 * k, 2 * k)
  end
  local f = font(math.max(14, math.floor(ih * k * 0.62)))
  lg.setFont(f)
  local ty = math.floor(y + (ih * k - f:getHeight()) / 2)
  lg.setColor(1, 0.92, 0.7, 0.6)
  lg.printf(b.label, math.floor(b.x), ty + k, math.floor(b.w), "center")
  lg.setColor(0.28, 0.13, 0.04, 1)
  lg.printf(b.label, math.floor(b.x), ty, math.floor(b.w), "center")
  lg.pop()
  if b.focused then require("src.ui.menu_nav").draw_focus(b.x, y, b.w, ih * k) end -- manette / clavier
  return true
end

return StoneButton

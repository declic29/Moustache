-- src/input/actions.lua — État des actions du joueur, indépendant des périphériques.
-- Le gameplay lit uniquement ce module (CLAUDE.md §4).
--   actions.move_x(), actions.move_y() : vecteur de déplacement, norme ≤ 1
--   actions.consume("interact")        : vrai une seule fois par appui (sûr avec le pas fixe)
--   actions.is_down("item_1")
-- Les sources (clavier, tactile) appellent press/release et set_move_source.
local actions = {}

local BUTTONS = { "interact", "item_1", "item_2", "item_3", "pause" }

local buttons = {}
for _, name in ipairs(BUTTONS) do
  buttons[name] = { holders = 0, pending = 0 }
end

-- Sources de déplacement : chaque source fournit un vecteur ; ils sont additionnés puis bornés.
local move_sources = {}
local move_x, move_y = 0, 0

function actions.press(name)
  local b = buttons[name]
  b.holders = b.holders + 1
  b.pending = b.pending + 1
end

function actions.release(name)
  local b = buttons[name]
  if b.holders > 0 then
    b.holders = b.holders - 1
  end
end

function actions.is_down(name)
  return buttons[name].holders > 0
end

-- Vrai si un appui a eu lieu depuis la dernière consommation (un appui = une fois).
function actions.consume(name)
  local b = buttons[name]
  if b.pending > 0 then
    b.pending = b.pending - 1
    return true
  end
  return false
end

function actions.set_move_source(source, x, y)
  local v = move_sources[source]
  if not v then
    v = { 0, 0 }
    move_sources[source] = v
  end
  v[1], v[2] = x, y
end

-- Recalcule le vecteur combiné (appelé une fois par image par app.lua).
function actions.update()
  local x, y = 0, 0
  for _, v in pairs(move_sources) do -- addition : l'ordre est sans effet
    x = x + v[1]
    y = y + v[2]
  end
  local len = math.sqrt(x * x + y * y)
  if len > 1 then
    x, y = x / len, y / len
  end
  move_x, move_y = x, y
end

function actions.move_x() return move_x end
function actions.move_y() return move_y end

-- Relâche tout (perte de focus, changement de scène).
function actions.reset()
  for _, b in pairs(buttons) do
    b.holders = 0
    b.pending = 0
  end
  for _, v in pairs(move_sources) do
    v[1], v[2] = 0, 0
  end
  move_x, move_y = 0, 0
end

return actions

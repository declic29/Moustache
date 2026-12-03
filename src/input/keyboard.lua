-- src/input/keyboard.lua — Clavier → actions (scancodes : indépendant AZERTY/QWERTY).
-- Le déplacement est relu à chaque image (isScancodeDown) : aucune touche ne peut rester « collée ».
local actions = require("src.input.actions")
local cfg = require("data.input").keys

local keyboard = {}

-- scancode → nom d'action (boutons uniquement)
local button_by_scancode = {}
for _, name in ipairs({ "interact", "item_1", "item_2", "item_3" }) do
  for _, sc in ipairs(cfg[name]) do
    button_by_scancode[sc] = name
  end
end

local held = {} -- scancode → action maintenue par cette touche

local function any_down(list)
  for i = 1, #list do
    if love.keyboard.isScancodeDown(list[i]) then
      return true
    end
  end
  return false
end

function keyboard.update()
  local x, y = 0, 0
  if any_down(cfg.left) then x = x - 1 end
  if any_down(cfg.right) then x = x + 1 end
  if any_down(cfg.up) then y = y - 1 end
  if any_down(cfg.down) then y = y + 1 end
  if x ~= 0 and y ~= 0 then
    x, y = x * 0.70710678, y * 0.70710678 -- diagonales normalisées
  end
  actions.set_move_source("keyboard", x, y)
end

-- Retourne vrai si la touche a été prise en charge.
function keyboard.keypressed(key, scancode, isrepeat)
  if isrepeat then
    return false
  end
  -- Échap et le bouton retour Android (touche « escape ») : pause
  if key == "escape" then
    actions.press("pause")
    actions.release("pause")
    return true
  end
  local name = button_by_scancode[scancode]
  if name and not held[scancode] then
    held[scancode] = name
    actions.press(name)
    return true
  end
  return false
end

function keyboard.keyreleased(key, scancode)
  local name = held[scancode]
  if name then
    held[scancode] = nil
    actions.release(name)
    return true
  end
  return false
end

function keyboard.reset()
  for sc in pairs(held) do
    held[sc] = nil
  end
end

return keyboard

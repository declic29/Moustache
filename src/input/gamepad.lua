-- src/input/gamepad.lua — Manette → actions (16/12/2026), sur PC comme sur mobile (manette USB ou
-- Bluetooth reconnue par le système : LÖVE la présente comme « gamepad » avec des noms de boutons
-- standard : a, b, x, y, leftshoulder, start…).
--   Déplacement : stick gauche (zone morte) ou croix directionnelle, toujours.
--   Boutons : action, sablier, torche, antidote, pause ; réglables dans « Options manette »
--   (réglage « pad_bindings »). Les gâchettes (analogiques) comptent comme des boutons.
local actions = require("src.input.actions")

local gamepad = {}

-- Actions réglables, dans l'ordre de l'écran d'options
gamepad.ACTIONS = {
  { id = "interact", label = "Action" },
  { id = "item_1", label = "Sablier" },
  { id = "item_2", label = "Torche" },
  { id = "item_3", label = "Antidote" },
  { id = "pause", label = "Pause" },
}
local DEFAULTS = { interact = "a", item_1 = "x", item_2 = "y", item_3 = "b", pause = "start" }
local DEAD_ZONE = 0.25
-- la croix sert au déplacement et à la navigation dans les menus : elle n'est pas attribuable
local RESERVED = { dpup = true, dpdown = true, dpleft = true, dpright = true }
local NAMES = {
  a = "A", b = "B", x = "X", y = "Y", leftshoulder = "LB", rightshoulder = "RB",
  lefttrigger = "LT", righttrigger = "RT", back = "Select", start = "Start", guide = "Accueil",
  leftstick = "L3", rightstick = "R3",
}

local bindings = {}
local held = {}          -- bouton → action maintenue
local triggers = { lefttrigger = false, righttrigger = false }
local capture = nil      -- function(bouton) : prochain bouton pour l'écran d'options

local function settings()
  local ok, session = pcall(require, "src.progression.session")
  return ok and session.settings or nil
end

function gamepad.load()
  for k, v in pairs(DEFAULTS) do bindings[k] = v end
  local s = settings()
  local raw = s and s:get("pad_bindings") or ""
  for action, button in raw:gmatch("([%w_]+)=([%w_]+)") do
    if DEFAULTS[action] and not RESERVED[button] then bindings[action] = button end
  end
end

local function save()
  local parts = {}
  for _, a in ipairs(gamepad.ACTIONS) do parts[#parts + 1] = a.id .. "=" .. bindings[a.id] end
  local s = settings()
  if s then s:set("pad_bindings", table.concat(parts, ",")) end
end

function gamepad.binding(action) return bindings[action] end

function gamepad.label(button)
  return NAMES[button] or (button and button:upper()) or "?"
end

-- Attribue un bouton à une action ; l'action qui l'avait prend l'ancien bouton (échange)
function gamepad.set_binding(action, button)
  if RESERVED[button] or not DEFAULTS[action] then return false end
  local old = bindings[action]
  for a, b in pairs(bindings) do
    if b == button and a ~= action then bindings[a] = old end
  end
  bindings[action] = button
  save()
  return true
end

function gamepad.reset_defaults()
  for k, v in pairs(DEFAULTS) do bindings[k] = v end
  save()
end

function gamepad.reserved(button) return RESERVED[button] == true end

-- Prochain bouton appuyé → fn(bouton) au lieu d'une action (écran d'options) ; nil pour annuler
function gamepad.capture(fn) capture = fn end
function gamepad.capturing() return capture ~= nil end

-- Première manette reconnue (nom), ou nil
function gamepad.connected()
  if not (love.joystick and love.joystick.getJoysticks) then return nil end
  for _, js in ipairs(love.joystick.getJoysticks()) do
    if js:isGamepad() then return js:getName() end
  end
  return nil
end

local function action_of(button)
  for a, b in pairs(bindings) do if b == button then return a end end
  return nil
end

-- Bouton appuyé (rappel LÖVE). Retourne vrai s'il a servi.
function gamepad.pressed(button)
  if capture then
    local fn = capture
    capture = nil
    fn(button)
    return true
  end
  local a = action_of(button)
  if a and not held[button] then
    held[button] = a
    actions.press(a)
    return true
  end
  return false
end

function gamepad.released(button)
  local a = held[button]
  if a then
    held[button] = nil
    actions.release(a)
  end
end

-- Déplacement (stick gauche + croix) et gâchettes, relus à chaque image
function gamepad.update()
  local x, y = 0, 0
  if love.joystick and love.joystick.getJoysticks then
    for _, js in ipairs(love.joystick.getJoysticks()) do
      if js:isGamepad() then
        local ax, ay = js:getGamepadAxis("leftx"), js:getGamepadAxis("lefty")
        local len = math.sqrt(ax * ax + ay * ay)
        if len > DEAD_ZONE then
          local k = math.min(1, (len - DEAD_ZONE) / (1 - DEAD_ZONE)) / len
          x, y = x + ax * k, y + ay * k
        end
        if js:isGamepadDown("dpleft") then x = x - 1 end
        if js:isGamepadDown("dpright") then x = x + 1 end
        if js:isGamepadDown("dpup") then y = y - 1 end
        if js:isGamepadDown("dpdown") then y = y + 1 end
        for name in pairs(triggers) do
          local down = js:getGamepadAxis(name == "lefttrigger" and "triggerleft" or "triggerright") > 0.5
          if down and not triggers[name] then
            triggers[name] = true
            gamepad.on_trigger(name)
          elseif not down and triggers[name] then
            triggers[name] = false
            gamepad.released(name)
          end
        end
      end
    end
  end
  actions.set_move_source("gamepad", x, y)
end

-- Gâchette enfoncée : traitée comme un bouton (app.lua la redirige vers les menus si besoin)
function gamepad.on_trigger(name)
  gamepad.pressed(name)
end

function gamepad.reset()
  for b, a in pairs(held) do
    held[b] = nil
    actions.release(a)
  end
end

return gamepad

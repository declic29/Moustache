-- src/ui/menu_nav.lua — Menus à la manette et au clavier (16/12/2026) : pour les scènes qui ont
-- pad_menu = true et une liste self.buttons (écran titre, pause, résultats, options manette).
--   croix ↑ ↓ (ou stick gauche, ou flèches du clavier) : bouton précédent / suivant (encadré lumineux) ;
--   A (ou Entrée, Espace) : valide le bouton choisi ; B, Select (ou Retour arrière) : scene:menu_back().
local menu_nav = {}

local REPEAT = 0.28

local function mark(scene)
  for i, b in ipairs(scene.buttons or {}) do b.focused = (i == scene.focus) end
end

function menu_nav.move(scene, dir)
  local n = #(scene.buttons or {})
  if n == 0 then return end
  if not scene.focus or scene.focus > n then
    scene.focus = dir > 0 and 1 or n
  else
    scene.focus = (scene.focus - 1 + dir) % n + 1
  end
  mark(scene)
end

function menu_nav.activate(scene)
  local b = scene.focus and scene.buttons and scene.buttons[scene.focus]
  if b and b.enabled ~= false and b.on_press then
    b.on_press()
    if scene.buttons then mark(scene) end
    return true
  end
  if not scene.focus and scene.buttons and scene.buttons[1] then -- sans choix : le 1er bouton
    scene.focus = 1
    return menu_nav.activate(scene)
  end
  return false
end

local function back(scene)
  if scene.menu_back then scene:menu_back() return true end
  return false
end

-- À l'ouverture d'un menu : si une manette est branchée, le 1er bouton est déjà choisi
function menu_nav.init(scene, keep)
  local n = #(scene.buttons or {})
  if keep and scene.focus then
    scene.focus = math.min(scene.focus, n)
  elseif require("src.input.gamepad").connected() and n > 0 then
    scene.focus = 1
  end
  mark(scene)
end

-- Bouton de manette ; vrai s'il a servi
function menu_nav.pad(scene, button)
  if button == "dpup" then menu_nav.move(scene, -1) return true end
  if button == "dpdown" then menu_nav.move(scene, 1) return true end
  if button == "a" then return menu_nav.activate(scene) end
  if button == "b" or button == "back" then return back(scene) end
  if button == "start" and scene.menu_start then scene:menu_start() return true end
  return false
end

-- Touche du clavier ; vrai si elle a servi
function menu_nav.key(scene, key)
  if key == "up" then menu_nav.move(scene, -1) return true end
  if key == "down" then menu_nav.move(scene, 1) return true end
  if key == "return" or key == "kpenter" or key == "space" then return menu_nav.activate(scene) end
  if key == "backspace" then return back(scene) end
  return false
end

-- Stick gauche : un pas par inclinaison, répété toutes les 0,28 s si on le garde incliné
function menu_nav.update(scene, dt)
  local y = 0
  if love.joystick and love.joystick.getJoysticks then
    for _, js in ipairs(love.joystick.getJoysticks()) do
      if js:isGamepad() then y = y + js:getGamepadAxis("lefty") end
    end
  end
  local dir = y > 0.6 and 1 or (y < -0.6 and -1 or 0)
  if dir == 0 then scene.nav_timer = nil return end
  scene.nav_timer = (scene.nav_timer or 0) - dt
  if scene.nav_timer <= 0 then
    menu_nav.move(scene, dir)
    scene.nav_timer = REPEAT
  end
end

-- Encadré lumineux autour du bouton choisi (x, y, w, h en unités d'écran)
function menu_nav.draw_focus(x, y, w, h, r)
  local lg = love.graphics
  local a = 0.65 + 0.3 * math.sin(love.timer.getTime() * 6)
  lg.push("all")
  lg.setColor(1, 0.95, 0.55, a)
  lg.setLineWidth(math.max(2, h * 0.07))
  lg.rectangle("line", x - h * 0.08, y - h * 0.08, w + h * 0.16, h * 1.16, r or h * 0.2, r or h * 0.2)
  lg.pop()
end

return menu_nav

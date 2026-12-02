-- src/core/scene_manager.lua — Pile de scènes.
-- Une scène est une table pouvant définir :
--   enter(params), exit(), pause(), resume(),
--   fixed_update(step), update(dt), draw(),
--   keypressed(key, scancode, isrepeat), pointer_pressed/moved/released(id, x, y),
--   pointer_cancel_all(), display_changed()
-- Champs : transparent (la scène dessous reste dessinée), pausable (pause auto en arrière-plan).
local scene_manager = {}

local stack = {}

local function top()
  return stack[#stack]
end

local function call(scene, method, ...)
  if scene and scene[method] then
    return scene[method](scene, ...)
  end
end

function scene_manager.top()
  return top()
end

function scene_manager.push(scene, params)
  call(top(), "pause")
  stack[#stack + 1] = scene
  call(scene, "enter", params)
end

function scene_manager.pop()
  local scene = table.remove(stack)
  call(scene, "exit")
  call(top(), "resume")
  return scene
end

-- Remplace toute la pile par une nouvelle scène.
function scene_manager.switch(scene, params)
  while #stack > 0 do
    call(table.remove(stack), "exit")
  end
  scene_manager.push(scene, params)
end

-- Appelle une méthode sur la scène du sommet uniquement.
function scene_manager.call(method, ...)
  return call(top(), method, ...)
end

-- Appelle une méthode sur toutes les scènes (ex. changement d'affichage).
function scene_manager.broadcast(method, ...)
  for i = 1, #stack do
    call(stack[i], method, ...)
  end
end

-- Dessine depuis la scène opaque la plus haute jusqu'au sommet.
function scene_manager.draw()
  local first = #stack
  while first > 1 and stack[first].transparent do
    first = first - 1
  end
  for i = first, #stack do
    call(stack[i], "draw")
  end
end

return scene_manager

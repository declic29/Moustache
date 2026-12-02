-- src/core/events.lua — Bus d'événements minimal (publish / subscribe).
-- Usage : local unsubscribe = events.subscribe("app_suspend", fn) ; events.publish("app_suspend")
local events = {}

local listeners = {}

function events.subscribe(name, fn)
  local list = listeners[name]
  if not list then
    list = {}
    listeners[name] = list
  end
  list[#list + 1] = fn

  return function()
    for i = #list, 1, -1 do
      if list[i] == fn then
        table.remove(list, i)
        return
      end
    end
  end
end

function events.publish(name, ...)
  local list = listeners[name]
  if not list or #list == 0 then
    return
  end
  -- Copie : un abonné peut se désabonner pendant la diffusion. Les événements sont rares.
  local snapshot = {}
  for i = 1, #list do
    snapshot[i] = list[i]
  end
  for i = 1, #snapshot do
    snapshot[i](...)
  end
end

return events

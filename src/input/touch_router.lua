-- src/input/touch_router.lua — Attribution des identifiants tactiles aux contrôles (MOBILE_CONTROLS.md §4.2).
-- Chaque contrôle implémente : try_capture(id, x, y) → bool, moved(id, x, y), released(id), cancel().
-- Les contrôles sont testés par ordre de priorité (boutons avant joystick).
local TouchRouter = {}
TouchRouter.__index = TouchRouter

function TouchRouter.new()
  local self = setmetatable({}, TouchRouter)
  self.controls = {}
  self.owner = {}       -- id → contrôle
  self.check_timer = 0
  return self
end

function TouchRouter:add(control)
  self.controls[#self.controls + 1] = control
end

function TouchRouter:pressed(id, x, y)
  if self.owner[id] then
    return true
  end
  for i = 1, #self.controls do
    local control = self.controls[i]
    if control:try_capture(id, x, y) then
      self.owner[id] = control
      return true
    end
  end
  return false -- doigt hors de toute zone : ignoré (pas de « vol » de contrôle)
end

function TouchRouter:moved(id, x, y)
  local control = self.owner[id]
  if control then
    control:moved(id, x, y)
    return true
  end
  return false
end

function TouchRouter:released(id)
  local control = self.owner[id]
  if control then
    self.owner[id] = nil
    control:released(id)
    return true
  end
  return false
end

function TouchRouter:cancel_all()
  for id, control in pairs(self.owner) do
    self.owner[id] = nil
    control:cancel()
  end
  for i = 1, #self.controls do
    self.controls[i]:cancel()
  end
end

function TouchRouter:capture_count()
  local n = 0
  for _ in pairs(self.owner) do n = n + 1 end
  return n
end

-- Sécurité : libère les identifiants disparus sans relâchement signalé (MOBILE_CONTROLS.md §4.2).
-- active_ids : table id → true des touchers réellement présents.
function TouchRouter:reconcile(active_ids)
  for id, control in pairs(self.owner) do
    if id ~= "mouse" and not active_ids[id] then
      self.owner[id] = nil
      control:released(id)
    end
  end
end

return TouchRouter

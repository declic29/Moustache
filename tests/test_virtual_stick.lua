local h = require("tests.helpers")
local VirtualStick = require("src.input.virtual_stick")

local function make()
  local s = VirtualStick.new({ radius = 100, dead_zone = 0.12, follow_beyond = 1.15, axis_snap_deg = 6 })
  s:set_layout(0, 0, 500, 500, 100, 400)
  return s
end

return {
  { name = "zone morte : petite poussée = 0", fn = function()
    local s = make()
    h.is_true(s:try_capture(1, 200, 200), "capture")
    s:moved(1, 210, 200)
    local x, y = s:output()
    h.near(x, 0, 1e-9, "x"); h.near(y, 0, 1e-9, "y")
  end },
  { name = "poussée maximale à droite = 1", fn = function()
    local s = make(); s:try_capture(1, 200, 200); s:moved(1, 300, 200)
    local x, y = s:output()
    h.near(x, 1, 1e-6, "x"); h.near(y, 0, 1e-6, "y")
  end },
  { name = "bouton en gélule : toute la largeur répond, pas au-delà (21/12/2026)", fn = function()
    local TouchButton = require("src.input.touch_button")
    local b = TouchButton.new({ action = "pause" })
    b:set_layout(100, 50, 10, 22, 10)
    h.is_true(b:contains(100, 50), "centre")
    h.is_true(b:contains(118, 50), "bout droit (hors de l'ancien rond)")
    h.is_true(b:contains(81, 52), "bout gauche")
    h.is_true(not b:contains(100, 62), "au-dessus de la gélule")
    h.is_true(not b:contains(123, 50), "après le bout")
  end },
  { name = "pleine vitesse : une petite poussée hors zone morte = 1 (20/12/2026)", fn = function()
    local s = VirtualStick.new({ radius = 100, dead_zone = 0.12, full_speed = true })
    s:set_layout(0, 0, 500, 500, 100, 400)
    s:try_capture(1, 200, 200); s:moved(1, 200, 230)
    local x, y = s:output()
    h.near(x, 0, 1e-6, "x"); h.near(y, 1, 1e-6, "y : pleine vitesse vers le bas")
    s:moved(1, 205, 200)
    x, y = s:output()
    h.near(x, 0, 1e-9, "zone morte toujours respectée")
  end },
  { name = "diagonale normalisée (norme ≤ 1)", fn = function()
    local s = make(); s:try_capture(1, 200, 200); s:moved(1, 400, 400)
    local x, y = s:output()
    h.near(math.sqrt(x * x + y * y), 1, 1e-6, "norme")
    h.near(x, y, 1e-6, "diagonale symétrique")
  end },
  { name = "magnétisme des axes (3° → axe)", fn = function()
    local s = make(); s:try_capture(1, 200, 200)
    local a = math.rad(3); s:moved(1, 200 + math.cos(a) * 100, 200 + math.sin(a) * 100)
    local _, y = s:output()
    h.near(y, 0, 1e-9, "y collé à l'axe")
  end },
  { name = "le centre suit un doigt trop éloigné", fn = function()
    local s = make(); s:try_capture(1, 200, 200); s:moved(1, 500, 200)
    h.near(s.cx, 500 - 115, 1e-6, "centre suiveur")
  end },
  { name = "capture hors zone refusée, second doigt ignoré", fn = function()
    local s = make()
    h.is_true(not s:try_capture(1, 600, 200), "hors zone")
    h.is_true(s:try_capture(1, 200, 200), "capture")
    h.is_true(not s:try_capture(2, 210, 210), "second doigt")
    s:moved(2, 300, 200)
    local x = s:output(); h.near(x, 0, 1e-9, "le doigt 2 n'agit pas")
  end },
  { name = "relâchement : sortie nulle et retour au repos", fn = function()
    local s = make(); s:try_capture(1, 200, 200); s:moved(1, 300, 200); s:released(1)
    local x, y = s:output()
    h.near(x, 0); h.near(y, 0); h.near(s.cx, 100); h.near(s.cy, 400)
  end },
}

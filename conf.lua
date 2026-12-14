-- conf.lua — Configuration LÖVE de « Moustache et la patte du destin » (anciennement L'Aventurier)
-- Exécuté avant le chargement des modules : seules des API minimales sont disponibles.

function love.conf(t)
  -- love._os est fourni par LÖVE avant love.conf ; il permet d'adapter la fenêtre au mobile.
  local os_name = love._os or ""
  local is_mobile = (os_name == "Android" or os_name == "iOS")

  t.identity = "laventurier"          -- nom du dossier de sauvegarde (validé en Mission 01) : à garder
                                      -- malgré le nouveau titre, sinon les parties existantes seraient perdues
  t.appendidentity = false
  t.version = "11.5"                  -- version cible (confirmée le 02/12/2026)
  t.console = false
  t.accelerometerjoystick = false     -- évite qu'Android expose l'accéléromètre comme une manette

  t.window.title = "Moustache et la patte du destin"
  t.window.width = 1280               -- largeur > hauteur : paysage
  t.window.height = 720
  t.window.minwidth = 640
  t.window.minheight = 360
  t.window.resizable = not is_mobile  -- bureau : permet de tester toutes les tailles
  t.window.fullscreen = is_mobile     -- mobile : plein écran
  t.window.highdpi = true             -- iOS : indispensable pour la pleine résolution
  t.window.usedpiscale = true
  t.window.vsync = 1

  t.modules.physics = false           -- pas de Box2D (collisions maison, voir ARCHITECTURE.md §7)
  t.modules.video = false
end

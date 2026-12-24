-- data/player.lua — Paramètres du déplacement (valeurs de départ, à régler sur appareil).
-- Unités : pixels logiques (1 tuile = 16 px) et secondes.
return {
  light_radius = 96,       -- px : lumière autour du héros dans les temples (60 avant le 20/12/2026, plus
                           -- large demandé ; 6 cases, comme la vue ; la torche reste à 120)
  max_speed = 96,          -- px/s (6 tuiles/s ; 72 puis 84 le 20/12/2026, encore un peu plus vite demandé)
  acceleration = 1800,     -- px/s² : vitesse max atteinte en ~0,05 s (600 avant le 20/12/2026 : démarrage
                           -- immédiat demandé)
  deceleration = 900,      -- px/s² : arrêt en ~0,08 s
  turn_acceleration = 2200,-- px/s² : changement de direction franc (demi-tour)

  -- Boîte de collision aux pieds (ARCHITECTURE.md §7) : 10×8 px, centrée sur (x, y)
  hitbox_w = 10,
  hitbox_h = 8,

  -- Glissement d'angle : décalage latéral maximal pour contourner un coin de mur
  corner_tolerance = 6,    -- px
  corner_nudge_speed = 60, -- px/s

  -- Rivière (06/12/2026) : dans l'eau, le chat avance moins vite (×0,55)
  water_speed = 0.55,

  facing_threshold = 0.2,  -- entrée minimale pour changer la direction du regard

  -- Saut de joie à la récupération d'une clé ou de l'artefact (demande du 03/12/2026)
  celebrate_duration = 0.45,      -- s
  celebrate_locks_movement = true, -- le joueur s'arrête pendant le saut
  facing_hysteresis_deg = 8,
}

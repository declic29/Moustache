-- data/interactions.lua — Réglages des interactions (Mission 06). Valeurs provisoires, à ajuster en jeu.
return {
  reach_px = 20,          -- distance maximale (centre du joueur → centre de la case) pour interagir
  door_touch_px = 3,      -- marge autour du joueur pour ouvrir une porte avec la clé (au contact)
  exit_sight_tiles = 7,   -- une sortie est « vue » à cette distance si rien ne bloque la vue (D05)
  chest_gold = 5,         -- or contenu dans un coffre ordinaire
  vault_time = 12,        -- s : après l'ouverture d'une salle au trésor, ses pièces disparaissent
                          --     (temps du temple : le sablier le ralentit)
  vault_warn = 4,         -- s : les pièces clignotent pendant les dernières secondes
  message_duration = 2.2, -- s : durée d'affichage d'un message
  lever_shake = { 2, 0.25 },   -- secousse de caméra (amplitude px, durée s) quand un mécanisme s'ouvre
  secret_shake = { 1.5, 0.2 },
  -- Brouillard du labyrinthe (06/12/2026) : tout est presque noir ; ce que le chat voit (ligne de vue,
  -- reveal_tiles cases) se découvre et reste éclairé ; la mini-carte se dessine avec les cases découvertes.
  fog = {
    reveal_tiles = 6,               -- rayon de vue du chat (cases), arrêté par les murs (5 avant le 20/12/2026)
    dark = { 0.035, 0.04, 0.035 },  -- lumière ambiante des zones jamais vues (à peine perceptible)
    explored = { 0.55, 0.58, 0.50 },-- lumière ambiante des zones découvertes
  },
  minimap = {
    size_mm = 22,         -- côté de la mini-carte
    large_fraction = 0.8, -- carte agrandie : fraction de la hauteur de la zone sûre
  },
}

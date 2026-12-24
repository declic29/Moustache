-- data/input.lua — Réglages des commandes (MOBILE_CONTROLS.md). Valeurs à ajuster sur appareil.
return {
  -- Affichage des commandes tactiles : "auto" = mobile uniquement (F4 bascule sur bureau)
  show_touch_controls = "auto",
  -- Accessoires qui ont un bouton tactile (20/12/2026 : l'antidote seul ; sablier = item_1, torche = item_2)
  touch_items = { "item_3" },

  stick = {
    -- 06/12/2026 : course plus longue (11 → 16 mm) pour doser la vitesse. 20/12/2026 : plus de dosage,
    -- pleine vitesse dès qu'on bouge (full_speed).
    radius_mm = 16,          -- déplacement maximal du pouce (11 mm validés en Mission 01)
    dead_zone = 0.15,        -- fraction du rayon sans effet (0,08 avant le 20/12/2026 ; plus large depuis
                             -- que la vitesse est pleine dès la sortie de cette zone)
    full_speed = true,       -- 20/12/2026 (demande du développeur) : pleine vitesse dès qu'on bouge, quelle
                             -- que soit la poussée ; seule la direction compte
    curve = 1.0,             -- réponse : 1 = vitesse proportionnelle à la poussée ; > 1 = plus de finesse au début
    follow_beyond = 1.15,    -- au-delà de rayon × 1,15, le centre suit le doigt
    axis_snap_deg = 6,       -- léger « magnétisme » vers les 4 axes (0 = désactivé)
    zone_width = 0.45,       -- zone d'activation : 45 % gauche de la zone sûre…
    zone_top = 0.30,         -- … sous les 30 % supérieurs (réservés au HUD)
    edge_margin_mm = 6,      -- marge horizontale (gestes système de bord)
    bottom_margin_mm = 5,
  },

  buttons = {
    interact_mm = 14,        -- diamètre du bouton contextuel
    item_mm = 9.5,           -- diamètre des boutons d'accessoires (11 avant le 20/12/2026 : un peu plus petit
                             -- que le bouton d'action, demandé par le développeur)
    gap_mm = 3,
    margin_mm = 5,
    pause_mm = 6.5,          -- hauteur du bouton « PAUSE » (gélule, 21/12/2026 ; 9 → 6,5 le même jour)
    pause_aspect = 2.22,     -- largeur / hauteur de l'image du bouton
    hit_expand = 0.25,       -- tolérance quand le doigt glisse hors d'un bouton capturé
    opacity = 0.75,
  },

  -- Clavier : scancodes = touches physiques. ZQSD (AZERTY) et WASD (QWERTY) sont les mêmes touches.
  -- Libellés des touches affichés dans le jeu (24/12/2026) : à garder d'accord avec les touches ci-dessous
  key_labels = { interact = "O", item_1 = "1", item_2 = "2", item_3 = "P" },
  keys = {
    up = { "w", "up" },
    down = { "s", "down" },
    left = { "a", "left" },
    right = { "d", "right" },
    interact = { "o" },                 -- action : O (E jusqu'au 24/12/2026, demande du développeur)
    item_1 = { "space", "1", "kp1" },   -- sablier : Espace et 1 (décision D22, provisoire)
    item_2 = { "2", "kp2" },            -- torche
    item_3 = { "p", "kp3" },            -- antidote : P (3 jusqu'au 24/12/2026) ; 3 du pavé numérique gardé
  },
}

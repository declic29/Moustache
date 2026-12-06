-- data/input.lua — Réglages des commandes (MOBILE_CONTROLS.md). Valeurs à ajuster sur appareil.
return {
  -- Affichage des commandes tactiles : "auto" = mobile uniquement (F4 bascule sur bureau)
  show_touch_controls = "auto",

  stick = {
    -- 06/12/2026 : course plus longue (11 → 16 mm) pour doser la vitesse : plus on pousse le joystick,
    -- plus le chat va vite, de façon régulière (de la marche lente à la vitesse maximale au bord).
    radius_mm = 16,          -- déplacement maximal du pouce (11 mm validés en Mission 01)
    dead_zone = 0.08,        -- fraction du rayon sans effet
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
    item_mm = 11,            -- diamètre des boutons d'accessoires
    gap_mm = 3,
    margin_mm = 5,
    pause_mm = 9,
    hit_expand = 0.25,       -- tolérance quand le doigt glisse hors d'un bouton capturé
    opacity = 0.75,
  },

  -- Clavier : scancodes = touches physiques. ZQSD (AZERTY) et WASD (QWERTY) sont les mêmes touches.
  keys = {
    up = { "w", "up" },
    down = { "s", "down" },
    left = { "a", "left" },
    right = { "d", "right" },
    interact = { "e" },
    item_1 = { "space", "1", "kp1" },   -- sablier : Espace et 1 (décision D22, provisoire)
    item_2 = { "2", "kp2" },            -- torche
    item_3 = { "3", "kp3" },            -- antidote
  },
}

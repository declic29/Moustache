-- data/game.lua — Constantes générales (équilibrage technique, pas de logique).
return {
  version = "0.1.0-m09",

  -- Boucle à pas fixe (ARCHITECTURE.md §4)
  simulation_hz = 60,
  max_steps_per_frame = 5,   -- évite la « spirale de la mort » après un à-coup
  max_frame_dt = 0.25,       -- un retour de veille ne fait pas avancer le jeu de plusieurs secondes
  interruption_gap = 1.0,    -- écart entre deux images (s) au-delà duquel on considère que le jeu a été interrompu

  -- Personnage principal : fichier de data/characters/ ("cat" = chat aventurier, "hero" = aventurier humain)
  player_character = "cat",

  -- Débogage (20/12/2026 : coupé pour le jeu ; F3 au clavier l'affiche encore)
  debug_overlay = false,     -- affichage FPS/mémoire au démarrage
  dev_tools = false,         -- vrai : bouton « Débogage » du menu pause, geste à 3 doigts, réglage mémorisé
}

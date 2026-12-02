-- data/display.lua — Paramètres d'affichage (ART_DIRECTION.md §4, MOBILE_CONTROLS.md §2).
return {
  tile_size = 16,              -- validé en Mission 01
  target_logical_height = 240, -- échelle = floor(hauteur_px / 240), validé en Mission 01
  max_logical_width = 640,     -- borne du champ de vision horizontal (écrans très larges)

  -- Densité de référence (pixels par pouce pour un facteur de densité de 1) par système.
  -- Android : validé le 02/12/2026 (bouton prévu à 11 mm mesuré à 11 mm à la règle,
  -- densité 2,75, Adreno 618). Autres plateformes : provisoire.
  baseline_dpi = {
    Android = 160,
    iOS = 163,
    Windows = 96,
    Linux = 96,
    ["OS X"] = 110,
  },
  default_baseline_dpi = 96,
}

-- data/garments.lua — Vêtements du chat trouvés dans les coffres (07/12/2026) : un par labyrinthe.
-- Le chat porte tout de suite un vêtement ramassé, puis dans tous les labyrinthes suivants et sur la
-- carte du monde (progression.garments). L'ordre de la liste est l'ordre de superposition.
--   world / temple : labyrinthe (nœud de data/world.lua) dont un coffre contient le vêtement ;
--   icon : l'objet qui sort du coffre ; layer : calques assets/gfx/cat_<animation>__<layer>.png
--   (générés par _sources/garments/make_<layer>.py), dessinés par-dessus le chat.
-- Pour en ajouter un : une ligne ici + son script de conversion (planche du développeur).
return {
  { id = "short", name = "Short d'aventurier", article = "Un", pronoun = "le",
    world = "jungle", temple = "n1", icon = "assets/gfx/garment_short.png", layer = "short" },
}

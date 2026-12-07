-- data/garments.lua — Vêtements du chat trouvés dans les coffres (07/12/2026) : un par labyrinthe.
-- Chaque labyrinthe contient, dans un coffre libre, le prochain vêtement de cette liste que le chat
-- n'a pas encore trouvé : le short dans le 1er labyrinthe visité, les bottes dans le 2e, la veste dans le
-- 3e (quel que soit le chemin pris), etc. Un labyrinthe ne donne qu'un vêtement. Le chat porte tout de suite un
-- vêtement ramassé, puis dans tous les labyrinthes suivants et sur la carte (progression.garments).
-- L'ordre de la liste est aussi l'ordre de superposition sur le chat.
--   icon : l'objet qui sort du coffre ; layer : calques assets/gfx/cat_<animation>__<layer>.png
--   (générés par _sources/garments/make_<layer>.py), dessinés par-dessus le chat ;
--   out / worn : messages à la sortie du coffre et au ramassage.
-- Pour en ajouter un : une ligne ici + son script de conversion (planche du développeur).
return {
  { id = "short", name = "Short d'aventurier", icon = "assets/gfx/garment_short.png", layer = "short",
    out = "Un short d'aventurier sort du coffre ! (E pour le ramasser)",
    worn = "Short d'aventurier ! Le chat le porte désormais." },
  { id = "boots", name = "Bottes de randonnée", icon = "assets/gfx/garment_boots.png", layer = "boots",
    out = "Des bottes de randonnée sortent du coffre ! (E pour les ramasser)",
    worn = "Bottes de randonnée ! Le chat les porte désormais." },
  { id = "vest", name = "Veste d'aventurier", icon = "assets/gfx/garment_vest.png", layer = "vest",
    out = "Une veste d'aventurier sort du coffre ! (E pour la ramasser)",
    worn = "Veste d'aventurier ! Le chat la porte désormais." },
}

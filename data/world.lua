-- data/world.lua — Carte du monde (Mission 09, GDD §2 bis, décisions D12 et D26).
-- 6 mondes de 5 temples + 1 temple caché chacun. Seul le monde 1 (jungle) est jouable pour l'instant ;
-- les autres sont annoncés « à venir » (décision du développeur, 06/12/2026).
--
-- Position des temples : x, y en fraction de l'image de la carte (0 = gauche/haut, 1 = droite/bas).
-- Quand l'illustration du développeur arrive, il suffit d'ajuster ces valeurs.
-- links : temples révélés par les sorties, dans l'ordre (sortie 1 → 1er, sortie 2 → 2e, sortie 3 →
-- 3e ou de nouveau le 1er…) : chaque sortie mène à un temple différent (embranchements, D26).
-- "next_world" : la sortie annonce le monde suivant.
return {
  worlds = {
    {
      id = "jungle", name = "La Jungle",
      image = "assets/gfx/world_jungle.png", -- illustration du développeur (à venir)
      nodes = {
        { id = "n1", name = "Temple des Racines",  difficulty = 1, x = 0.14, y = 0.72, links = { "n2", "n3" } },
        { id = "n2", name = "Temple du Serpent",   difficulty = 2, x = 0.36, y = 0.40, links = { "n4", "n3" } },
        { id = "n3", name = "Temple des Lianes",   difficulty = 2, x = 0.40, y = 0.80, links = { "n4", "n2" } },
        { id = "n4", name = "Temple de la Cascade", difficulty = 3, x = 0.63, y = 0.58, links = { "n5", "n2" } },
        { id = "n5", name = "Temple du Jaguar",    difficulty = 4, x = 0.84, y = 0.36, links = { "next_world" } },
      },
      -- Temple caché : apparaît quand les 5 fragments de carte du monde sont réunis (D29)
      hidden = { id = "h1", name = "Sanctuaire perdu", difficulty = 3, x = 0.62, y = 0.16,
                 fragments = 5, links = { "n5" } },
    },
    { id = "souterrain", name = "Le Souterrain", locked = true },
    { id = "caraibes", name = "Les Caraïbes", locked = true },
    { id = "egypte", name = "L'Égypte", locked = true },
    { id = "ocean", name = "Les Profondeurs", locked = true },
    { id = "cite", name = "La Cité grecque", locked = true },
  },
}

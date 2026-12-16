-- data/world.lua — Carte du monde (Mission 09, GDD §2 bis, décisions D12 et D26).
-- 6 mondes de 5 temples + 1 temple caché chacun. Seul le monde 1 (jungle) est jouable pour l'instant ;
-- les autres sont annoncés « à venir » (décision du développeur, 06/12/2026).
--
-- Positions : x, y en fraction de l'image de la carte (0 = gauche/haut, 1 = droite/bas), placées sur
-- l'illustration du développeur (06/12/2026) : chaque temple est à l'entrée d'un bâtiment dessiné.
-- links : temples révélés par les sorties, dans l'ordre (sortie 1 → 1er, sortie 2 → 2e, sortie 3 →
-- 3e ou de nouveau le 1er…) : chaque sortie mène à un temple différent (embranchements, D26).
-- "next_world" : la sortie annonce le monde suivant.
-- routes : tracé des chemins sur l'illustration (points intermédiaires, du 1er temple vers le 2e),
-- que le chat suit en marchant ; sans tracé, le chemin est une ligne droite. Deux chemins qui partent
-- du même temple par le même tronc doivent avoir exactement les mêmes points sur ce tronc : le chat
-- choisit sa branche à la fourche.
return {
  worlds = {
    {
      id = "jungle", name = "La Jungle",
      image = "assets/gfx/world_jungle.png",       -- illustration du développeur (06/12/2026)
      background = "assets/gfx/world_jungle_bg.png", -- la même, floutée, pour les bords de l'écran
      nodes = {
        -- temple à gauche (pagode)
        { id = "n1", name = "Le Temple du Poil Sacré",  difficulty = 1, x = 0.135, y = 0.635, links = { "n2", "n3" },
          music = "maze" }, -- musique du 1er temple (15/12/2026, data/audio.lua)
        -- château en haut à gauche, au sommet de l'escalier
        { id = "n2", name = "Le Sanctuaire du Grand Ronron",  difficulty = 2, x = 0.215, y = 0.235, links = { "n4", "n3" } },
        -- fort à droite, au bout de la grande clairière
        { id = "n3", name = "Le Temple du Griffe Sacrée",  difficulty = 2, x = 0.760, y = 0.515, links = { "n4", "n2" } },
        -- hutte sur le rocher, en haut, au pied de son escalier
        { id = "n4", name = "Le Machu Miaou", difficulty = 3, x = 0.685, y = 0.285, links = { "n5", "n2" } },
        -- forteresse au bord de l'eau, en bas à droite
        { id = "n5", name = "Les Ruines de Chat-Pultec",  difficulty = 4, x = 0.745, y = 0.790, links = { "next_world" } },
      },
      -- Temple caché : apparaît quand les 5 fragments de carte du monde sont réunis (D29) ;
      -- la petite hutte au bord de la plage
      -- 16/12/2026 : c'est un labyrinthe bonus (bonus = true) : sans danger ni clé, uniquement des pièces,
      -- une entrée, une sortie et 60 s avant l'éboulement (src/gen/generator.lua, BONUS)
      hidden = { id = "h1", name = "Sanctuaire perdu", difficulty = 3, x = 0.385, y = 0.675,
                 fragments = 5, links = { "n5" }, bonus = true },
      -- Monde suivant : la barque sur l'eau
      next_world_at = { x = 0.495, y = 0.850 },
      routes = {
        -- pagode → sable vers l'est → clairière → pied de l'escalier → château
        ["n1|n2"] = { { 0.20, 0.68 }, { 0.27, 0.66 }, { 0.32, 0.56 }, { 0.31, 0.47 }, { 0.27, 0.40 }, { 0.24, 0.32 } },
        -- pagode → clairière → est → fort
        ["n1|n3"] = { { 0.20, 0.68 }, { 0.27, 0.66 }, { 0.33, 0.59 }, { 0.45, 0.55 }, { 0.58, 0.55 }, { 0.68, 0.53 } },
        -- château → escalier → clairière → piste du nord → hutte
        ["n2|n4"] = { { 0.24, 0.32 }, { 0.27, 0.40 }, { 0.33, 0.47 }, { 0.40, 0.42 }, { 0.45, 0.33 }, { 0.52, 0.27 },
                      { 0.60, 0.29 } },
        -- château → escalier → clairière → fort
        ["n2|n3"] = { { 0.24, 0.32 }, { 0.27, 0.40 }, { 0.33, 0.47 }, { 0.45, 0.55 }, { 0.58, 0.55 }, { 0.68, 0.53 } },
        -- fort → piste de l'est vers le nord → hutte
        ["n3|n4"] = { { 0.79, 0.45 }, { 0.81, 0.38 }, { 0.80, 0.31 }, { 0.75, 0.29 } },
        -- hutte → piste de l'est → fort → sous-bois → forteresse au bord de l'eau
        ["n4|n5"] = { { 0.75, 0.29 }, { 0.80, 0.31 }, { 0.81, 0.38 }, { 0.79, 0.45 }, { 0.72, 0.58 },
                      { 0.68, 0.68 }, { 0.70, 0.75 } },
        -- forteresse → plage → hutte
        ["n5|h1"] = { { 0.68, 0.76 }, { 0.60, 0.72 }, { 0.50, 0.72 }, { 0.44, 0.70 } },
      },
    },
    { id = "souterrain", name = "Le Souterrain", locked = true },
    { id = "caraibes", name = "Les Caraïbes", locked = true },
    { id = "egypte", name = "L'Égypte", locked = true },
    { id = "ocean", name = "Les Profondeurs", locked = true },
    { id = "cite", name = "La Cité grecque", locked = true },
  },
}

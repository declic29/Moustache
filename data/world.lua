-- data/world.lua — Carte du monde (Mission 09, GDD §2 bis, décisions D12 et D26).
-- 3 mondes de 5 temples + 1 temple caché chacun (l'Égypte est le dernier, 23/12/2026). Seul le monde 1 (jungle) est jouable pour l'instant ;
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
        { id = "n1", name = "Le Temple du Poil Sacré",  difficulty = 1, x = 0.135, y = 0.635, links = { "n2", "n3" } },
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
        -- raccourci : la descente du chemin Machu Miaou → Ruines, prise depuis le Griffe Sacrée (17/12/2026)
        ["n3|n5"] = { { 0.72, 0.58 }, { 0.68, 0.68 }, { 0.70, 0.75 } },
        ["n5|jungle_out"] = { { 0.71, 0.82 }, { 0.64, 0.84 }, { 0.57, 0.84 } },
      },
      -- Raccourcis (17/12/2026) : un chemin découvert (via) qui passe tout près d'un autre temple permet
      -- aussi d'y marcher depuis ce temple (le tracé est le même, rien de plus n'est dessiné).
      shortcuts = { { "n3", "n5", via = { "n4", "n5" } } },
      -- Passages vers un autre monde (17/12/2026) : un point de la carte où le chat marche, puis
      -- « Action » le fait changer de carte (to : monde, to_gate : passage d'arrivée). Ouvert quand le
      -- monde visé est débloqué depuis from (sortie du dernier temple). Ici : la barque sur la rivière.
      gates = {
        { id = "jungle_out", name = "Barque vers le Souterrain", x = 0.495, y = 0.850, from = "n5",
          to = "souterrain", to_gate = "souterrain_in" },
      },
    },
    -- Monde 2 (Mission 14, 17/12/2026) : illustration fournie par le développeur (égouts, canal, toiles
    -- d'araignée). Noms des temples donnés par le développeur (17/12/2026). Les temples utilisent
    -- encore le décor de la jungle en attendant les graphismes du Souterrain.
    {
      id = "souterrain", name = "Le Souterrain",
      image = "assets/gfx/world_souterrain.jpg",
      background = "assets/gfx/world_souterrain_bg.jpg",
      -- L'illustration n'a pas de bâtiments : l'entrée de temple du développeur (17/12/2026) est posée sur
      -- chaque temple découvert (pas sur le labyrinthe bonus ni les barques). temple_size : largeur, en
      -- fraction de la largeur de la carte ; temple_anchor : point de l'image posé sur le temple (le seuil).
      temple_image = "assets/gfx/temple_entrance_souterrain.png", temple_size = 0.10, temple_anchor = { 0.5, 0.62 },
      nodes = {
        { id = "s1", name = "Le Sanctuaire du Poisson Doré", difficulty = 2, x = 0.180, y = 0.320, links = { "s2", "s3" } },
        { id = "s2", name = "La Fosse aux Puces Royales", difficulty = 3, x = 0.290, y = 0.580, links = { "s4", "s3" } },
        { id = "s3", name = "Le Tombeau du Chatastrophe", difficulty = 3, x = 0.480, y = 0.300, links = { "s4", "s2" } },
        { id = "s4", name = "La Grotte des Chats-Rognards", difficulty = 4, x = 0.530, y = 0.850, links = { "s5", "s2" } },
        { id = "s5", name = "Le Repaire du Grand Grattouilleur", difficulty = 5, x = 0.750, y = 0.320, links = { "next_world" } },
      },
      hidden = { id = "h2", name = "L'Éboulis oublié", difficulty = 4, x = 0.470, y = 0.630,
                 fragments = 5, links = { "s5" }, bonus = true },
      next_world_at = { x = 0.950, y = 0.670 },
      gates = {
        { id = "souterrain_in", name = "Barque vers la jungle", x = 0.115, y = 0.480, from = "s1",
          to = "jungle", to_gate = "jungle_out" },
        -- 20/12/2026 : sortie vers l'Égypte, au bord droit (où le panneau du monde suivant était posé)
        { id = "souterrain_out", name = "Direction l'Égypte", x = 0.950, y = 0.670, from = "s5",
          to = "egypte", to_gate = "egypte_in" },
      },
      routes = {
        ["souterrain_in|s1"] = { { 0.08, 0.42 }, { 0.06, 0.36 }, { 0.10, 0.32 } },
        -- s2 déplacé le 18/12/2026 sur le quai droit du canal (l'ancien coin bas-gauche n'avait pas de
        -- chemin praticable). Chaque chemin part de son temple dans une direction distincte (le joystick
        -- engage le chemin le mieux aligné, à moins de 60°).
        ["s1|s2"] = { { 0.25, 0.40 }, { 0.28, 0.45 }, { 0.29, 0.49 } },
        ["s1|s3"] = { { 0.26, 0.32 }, { 0.33, 0.33 }, { 0.41, 0.31 } },
        ["s2|s3"] = { { 0.29, 0.49 }, { 0.28, 0.45 }, { 0.30, 0.37 }, { 0.33, 0.33 }, { 0.41, 0.31 } },
        ["s2|s4"] = { { 0.29, 0.66 }, { 0.29, 0.78 }, { 0.33, 0.86 }, { 0.45, 0.87 } },
        ["s3|s4"] = { { 0.41, 0.31 }, { 0.33, 0.33 }, { 0.30, 0.37 }, { 0.28, 0.45 }, { 0.29, 0.49 }, { 0.29, 0.58 },
                      { 0.29, 0.66 }, { 0.29, 0.78 }, { 0.33, 0.86 }, { 0.45, 0.87 } }, -- passe devant s2
        ["s4|s5"] = { { 0.45, 0.87 }, { 0.33, 0.86 }, { 0.29, 0.78 }, { 0.29, 0.66 }, { 0.33, 0.67 }, { 0.55, 0.66 }, { 0.63, 0.60 },
                      { 0.66, 0.48 }, { 0.71, 0.38 } },
        ["s5|h2"] = { { 0.66, 0.48 }, { 0.60, 0.56 }, { 0.53, 0.61 } },
      },
    },
    -- Monde 3 (Mission 15, 20/12/2026) : illustration fournie par le développeur (obélisque, tombeaux,
    -- palais et escaliers dans un cirque de sable). Les temples sont posés sur les bâtiments dessinés ;
    -- noms provisoires (à remplacer par ceux du développeur). Les labyrinthes utilisent encore le décor
    -- et les dangers de la jungle en attendant les graphismes de pyramides et de palais. Depuis le
    -- 20/12/2026, on choisit son temple à la lumière (pas de tracés) : les routes ne servent plus.
    {
      id = "egypte", name = "L'Égypte",
      image = "assets/gfx/world_egypte.jpg",
      background = "assets/gfx/world_egypte_bg.jpg",
      nodes = {
        -- tombeau bleu en haut à gauche, au pied de son escalier
        { id = "e1", name = "La Tombe de Miaoutankhamon", difficulty = 3, x = 0.200, y = 0.300, links = { "e2", "e3" } },
        -- petit temple en haut à droite
        { id = "e2", name = "Le Temple de Bastet", difficulty = 4, x = 0.660, y = 0.390, links = { "e4", "e3" } },
        -- palais en bas à droite
        { id = "e3", name = "Le Palais du Pharaon Ronronès", difficulty = 4, x = 0.760, y = 0.860, links = { "e4", "e2" } },
        -- grand escalier de droite
        { id = "e4", name = "La Pyramide des Mille Griffes", difficulty = 5, x = 0.905, y = 0.640, links = { "e5", "e3" } },
        -- le grand obélisque, au centre
        { id = "e5", name = "Le Grand Obélisque du Sphinx", difficulty = 5, x = 0.450, y = 0.600, links = { "next_world" } },
      },
      -- labyrinthe bonus : le petit escalier au sarcophage, en bas
      hidden = { id = "h3", name = "Le Caveau des sables", difficulty = 4, x = 0.300, y = 0.860,
                 fragments = 5, links = { "e5" }, bonus = true },
      -- niveau final (23/12/2026) : l'intérieur de la pyramide, sur le sable à droite de l'obélisque ;
      -- apparaît quand les 5 temples d'Égypte sont réussis (src/gen/pyramid.lua)
      final = { id = "p1", name = "Le Cœur de la Pyramide", difficulty = 5, x = 0.640, y = 0.700,
                pyramid = true, music = "pyramid" },
      -- 23/12/2026 : l'Égypte est le dernier monde (demande du développeur) : plus de Caraïbes annoncées
      gates = {
        -- arrivée du Souterrain : l'escalier sombre en bas à gauche
        { id = "egypte_in", name = "Escalier vers le Souterrain", x = 0.200, y = 0.740, from = "e1",
          to = "souterrain", to_gate = "souterrain_out" },
      },
      routes = {},
    },
  },
}

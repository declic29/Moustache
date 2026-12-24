-- data/market.lua — Marché de la carte du monde (23/12/2026, demande du développeur).
-- Le chat dépense les pièces ramassées dans les labyrinthes. Un objet s'achète à l'unité et on n'en
-- garde qu'un de chaque à la fois (il sert dans le prochain labyrinthe) ; chaque achat fait monter
-- son prix de « step » pièces.
--
-- Calibrage (mesuré sur 450 labyrinthes générés) : un labyrinthe contient en moyenne 39 pièces en
-- difficulté 1, 43 en 2, 56 en 3, 63 en 4 et 81 en 5 ; un joueur qui fouille bien en ramasse les deux
-- tiers, soit environ 30 à 55 pièces par labyrinthe. Les prix de départ visent donc environ un achat
-- par labyrinthe réussi : la fiole est une petite dépense, la vie et le sablier une dépense moyenne,
-- la boussole et la carte magique une récompense pour qui a bien fouillé (il faut économiser sur
-- deux labyrinthes). Le compte à rebours d'une évasion va de 30 s à environ 1 min 30 : 30 secondes
-- de plus, c'est beaucoup, d'où un sablier un peu plus cher que la vie n'en a l'air. Tout acheter une
-- fois coûte 172 pièces, soit l'or d'environ 4 labyrinthes ; les hausses empêchent de tout racheter à
-- chaque fois en fin de partie, quand l'or s'accumule.
return {
  items = {
    { id = "antidote", name = "Fiole d'antidote", price = 12, step = 6,
      line = "Un antidote de plus dans le prochain labyrinthe." },
    { id = "life", name = "Une vie", price = 35, step = 15,
      line = "Une vie de plus dans ce monde (9 au plus)." },
    { id = "hourglass", name = "Sablier d'or", price = 30, step = 12, seconds = 30,
      line = "30 secondes de plus pour sortir du prochain labyrinthe." },
    { id = "compass", name = "Boussole magique", price = 40, step = 15,
      line = "Montre où est l'artefact du prochain labyrinthe." },
    { id = "map", name = "Carte magique", price = 55, step = 20, duration = 120,
      line = "Le prochain labyrinthe tout éclairé pendant 2 minutes." },
  },
}

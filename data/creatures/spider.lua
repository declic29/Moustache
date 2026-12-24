-- data/creatures/spider.lua — Animations de l'araignée violette, 2e monstre des donjons du Souterrain
-- (planche du développeur, 18/12/2026, convertie par _sources/creatures/make_spider.py).
--   idle : de face (arrêtée, ou elle descend) ; walk_right / walk_left : de profil ; back : de dos (elle
--   monte) ; pounce : elle se ramasse puis bondit (crouch = 2 premières vues, leap = les suivantes).
--   fps = images par seconde.
return {
  image = "assets/gfx/spider_souterrain.png",
  layout = require("data.creatures.spider_layout"),
  fps = { idle = 6, walk = 12, crouch = 10, leap = 16 },
}

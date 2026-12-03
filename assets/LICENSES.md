# Licences des assets

| Asset | Fichiers | Auteur / source | Licence | Remarques |
|---|---|---|---|---|
| Personnage principal (profil : statique, course, saut) | `_sources/hero/idle.gif`, `run.gif`, `jump.png` → `assets/gfx/hero_idle.png`, `hero_run.png`, `hero_jump.png` | **À compléter** (nom du pack, auteur, lien) | CC0 (déclarée par le développeur le 03/12/2026) | Aucune obligation de crédit ; créditer l'auteur reste une bonne pratique. |
| Vues de face et de dos du personnage | `assets/gfx/hero_idle_down.png`, `hero_run_down.png`, `hero_idle_up.png`, `hero_run_up.png` | Dessinées pour le projet d'après le personnage CC0 (`_sources/hero/make_front_back.py`) | Propriété du projet (dérivé d'une œuvre CC0) | Provisoires, à remplacer si de meilleures vues sont disponibles. |
| Chat aventurier (personnage principal) | `_sources/cat/walk_{right,left,down,up}.apng` → `assets/gfx/cat_walk_*.png`, `cat_idle_*.png` | Création personnelle du développeur (déclarée le 03/12/2026) | Propriété du projet | Convertis en pixel art avec un sac à dos ajouté par `_sources/cat/make_cat_sprites.py`. |
| Tuiles, objets, créatures, héros 8 directions provisoires | `assets/gfx/placeholder_jungle_*.png` | Générés par le code du projet (`src/render/placeholder_art.lua`) | Propriété du projet | Graphismes provisoires. |

Tout nouvel asset tiers doit être ajouté ici **avant** son intégration (CLAUDE.md §8).

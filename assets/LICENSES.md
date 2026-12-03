# Licences des assets

| Asset | Fichiers | Auteur / source | Licence | Remarques |
|---|---|---|---|---|
| Personnage principal (profil : statique, course, saut) | `_sources/hero/idle.gif`, `run.gif`, `jump.png` → `assets/gfx/hero_idle.png`, `hero_run.png`, `hero_jump.png` | **À compléter** (nom du pack, auteur, lien) | CC0 (déclarée par le développeur le 03/12/2026) | Aucune obligation de crédit ; créditer l'auteur reste une bonne pratique. |
| Vues de face et de dos du personnage | `assets/gfx/hero_idle_down.png`, `hero_run_down.png`, `hero_idle_up.png`, `hero_run_up.png` | Dessinées pour le projet d'après le personnage CC0 (`_sources/hero/make_front_back.py`) | Propriété du projet (dérivé d'une œuvre CC0) | Provisoires, à remplacer si de meilleures vues sont disponibles. |
| Chat aventurier (personnage principal) | `_sources/cat/walk_{right,left,down,up}.apng` → `assets/gfx/cat_walk_*.png`, `cat_idle_*.png` | Création personnelle du développeur (déclarée le 03/12/2026) | Propriété du projet | Convertis en pixel art avec un sac à dos ajouté par `_sources/cat/make_cat_sprites.py`. |
| Décor d'ossements (tas d'os, tas de crânes) | `_sources/decor/089-pile-of-bones.png`, `090-small-pile-of-skulls.png` → `assets/gfx/decor_bones.png` | Création personnelle du développeur (déclarée le 03/12/2026) | Propriété du projet | Convertis en pixel art par `_sources/decor/make_bone_decor.py`. |
| Herse de pics et dalle de pression | `_sources/traps/057-stone-floor-spike-trap.png`, `058-stone-floor-pressure-plate.png` (modèles) → `assets/gfx/traps_jungle.png` | Modèles : création personnelle du développeur (déclarée le 03/12/2026) ; tuiles redessinées pour le projet d'après ces modèles (`_sources/traps/make_trap_tiles.py`) | Propriété du projet | Les modèles isométriques étaient illisibles une fois réduits à 16 px. |
| Portraits du chat (7 expressions) et cadre | `_sources/portraits/*.png` → `assets/gfx/cat_portraits.png` ; cadre `assets/gfx/portrait_frame.png` | Portraits : création personnelle du développeur (03/12/2026) ; cadre dessiné pour le projet (`_sources/portraits/make_portraits.py`) | Propriété du projet | Convertis en pixel art 48×48. |
| Clé ancienne | `_sources/items/key_2.png` → `assets/gfx/key_ancient.png` (original) et `key_ancient_small.png` (sol) | Création personnelle du développeur (03/12/2026) | Propriété du projet | Version réduite par `_sources/items/make_key.py`. |
| Tuiles, objets, créatures, héros 8 directions provisoires | `assets/gfx/placeholder_jungle_*.png` | Générés par le code du projet (`src/render/placeholder_art.lua`) | Propriété du projet | Graphismes provisoires. |

Tout nouvel asset tiers doit être ajouté ici **avant** son intégration (CLAUDE.md §8).

# GDD — Game Design Document
## MOUSTACHE ET LA PATTE DU DESTIN

*Titre fixé le 14/12/2026 (anciennement « L'AVENTURIER »).*

Version du document : 0.1 (Mission 00 — cadrage)
Statut : proposition, à valider. Les points marqués **[À DÉCIDER]** sont recensés dans `GAME_RULES.md` §12.

---

## 1. Vision

> Explorer un temple oublié sans pression, comprendre ses mécanismes, s'emparer de l'artefact… puis fuir pendant que tout s'écroule.

« Moustache et la patte du destin » est un jeu solo d'exploration de labyrinthes en vue de dessus, en pixel art 16 bits, pensé d'abord pour le smartphone en paysage. Il alterne deux temps contrastés :

1. **Exploration** : calme, curiosité, observation, aucune limite de temps.
2. **Évasion** : tension, compte à rebours, effondrements, choix d'une sortie.

Le joueur progresse sur une carte du monde qui se dévoile au fil des sorties empruntées.

### Piliers

| Pilier | Traduction concrète |
|---|---|
| **Lisible immédiatement** | Un joystick, un bouton d'interaction, trois accessoires. Dangers annoncés. |
| **Exploration récompensée** | Secrets, reliques, sorties alternatives, temples revisitables. |
| **Tension maîtrisée** | Le temps ne presse qu'après l'artefact. Le joueur choisit quand déclencher l'évasion. |
| **Mobile First** | Sessions courtes possibles, reprise après interruption, contrôles tactiles soignés. |
| **Rejouabilité sans boutique** | Rangs, médailles, records, collection de reliques, carte à compléter. |

### Public et sessions

- Joueurs occasionnels à intermédiaires sur smartphone ; joueurs PC appréciant les jeux rétro.
- Durée cible d'un temple : **[À DÉCIDER]** — proposition : 5 à 12 minutes d'exploration, 1 à 3 minutes d'évasion.

## 2. Personnage

- **Depuis le 03/12/2026 : un chat aventurier** — il s'appelle **Moustache** (14/12/2026) — au pelage roux tigré, avec un sac à dos d'aventurier (choix du développeur, d'après ses propres rendus). L'aventurier humain reste disponible en option (`player_character` dans `data/game.lua`). Voir `ART_DIRECTION.md` §6.
- Spécification initiale (conservée pour mémoire) :
- Un aventurier **original** (aucune référence à une licence existante), silhouette reconnaissable : chapeau, sacoche, couleur dominante distinctive (voir `ART_DIRECTION.md`).
- Pas de nom imposé à ce stade **[À DÉCIDER]**.
- Capacités : se déplacer librement (8 directions + analogique), interagir, utiliser trois accessoires. Pas d'attaque, pas de saut **[À CONFIRMER]**.

## 2 bis. Déroulement d'une partie et mondes (décidé le 03/12/2026)

1. **Écran de démarrage illustré** avec le menu (Continuer, Nouvelle partie…).
2. **Carte du monde** couverte de brouillard ; au départ, seul le premier temple est visible.
3. Le joueur choisit le temple : le chat y entre. **Brouillard dans le temple** : les zones jamais vues sont noires, celles déjà visitées restent visibles mais assombries, la zone autour du chat est nette *(hypothèse retenue, à confirmer — D27)*.
4. Dans le temple, la boucle du cahier des charges est conservée (décision du 03/12/2026) : explorer, prendre l'artefact, s'évader avant la fin du compte à rebours. Atteindre une **sortie** ramène sur la carte et **révèle une nouvelle zone**.
5. **Chaque sortie mène à un temple différent** (1 à 3 sorties = embranchements) : le joueur choisit son chemin *(hypothèse retenue, à confirmer — D26)*.

**6 mondes de 5 temples (30 temples)**, dans cet ordre (Égypte avant les Caraïbes depuis le 19/12/2026, choix du développeur) :

| # | Monde | Ambiance | Particularité |
|---|---|---|---|
| 1 | Jungle | Temple en ruines envahi par la végétation (style actuel) | — |
| 2 | Souterrain | Donjon, pierre, torches | — |
| 3 | Égypte | Labyrinthe dans les pyramides | — |
| 4 | Caraïbes | Mer, plage, thème pirate | — |
| 5 | Sous l'eau | Coraux, fonds marins | Le chat porte un **masque et des bouteilles d'oxygène** ; jauge d'oxygène qui baisse doucement, remplie par des poches d'air ou des bouteilles trouvées *(hypothèse retenue, à confirmer — D25)* |
| 6 | Cité grecque | Ville antique abandonnée | — |

La difficulté monte de temple en temple à l'intérieur d'un monde, puis d'un monde à l'autre.

### Mécaniques de rejouabilité (validées le 03/12/2026)

- **Fragments de carte** : chaque temple d'un monde cache un fragment dans un endroit secret (salle secrète). Les 5 fragments d'un monde réunis font apparaître sur la carte un **temple caché**, plus difficile, avec une relique unique. Soit 6 temples cachés (36 temples en tout).
- **Les 9 vies** : le chat dispose de 9 vies par monde, au lieu d'une santé remise à zéro. Finir un monde sans en perdre une seule donne un **badge spécial** pour ce monde. Fonctionnement détaillé à fixer en Mission 07 (D28).
- **Tenues du chat** : gagnées avec les reliques (chapeau d'explorateur, foulard pirate, couronne égyptienne…), choisies dans un menu, **purement esthétiques**, jamais achetées.

## 3. Boucle de jeu

```
Carte du monde ──► Entrée dans un temple
                      │
                      ▼
            ┌── EXPLORATION (sans chrono) ──┐
            │  leviers, portes, secrets,     │
            │  pièges, créatures, or,        │
            │  reliques, sorties découvertes │
            └──────────────┬─────────────────┘
                           │ prise de l'artefact
                           ▼
            ┌── ÉVASION (compte à rebours) ──┐
            │  alarme, effondrements,         │
            │  pièges activés                 │
            └──────────────┬─────────────────┘
                           │ sortie atteinte / échec
                           ▼
              Résultat : rang, médaille, récompenses
                           │
                           ▼
            Carte du monde (destination liée à la sortie)
```

Détail des règles : `GAME_RULES.md`.

## 4. Temples

- Générés procéduralement à partir d'une **seed reproductible**, puis **persistés** : jamais régénérés.
- Composés de salles et couloirs sur une grille de tuiles, avec mécanismes (leviers, portes, plaques), passages secrets, coffres, pièges et créatures.
- Contiennent **une salle du trésor** avec l'artefact principal, **une entrée**, et **une ou plusieurs sorties**, chacune menant à une destination de la carte du monde.
- Certains temples jouent le rôle de **carrefours** (plusieurs sorties vers des destinations différentes).
- Un temple terminé n'est pas forcément entièrement découvert : la revisite permet de trouver sorties alternatives, salles secrètes, coffres, reliques.
- Thèmes visuels (biomes) : **6 mondes** (jungle, souterrain, Égypte, Caraïbes, sous l'eau, cité grecque), voir §2 bis. Le thème influence le tileset, la palette et la répartition des dangers.

## 5. Mécanismes et objets

| Élément | Rôle |
|---|---|
| Levier | Ouvre/ferme une porte ou un passage, désactive un piège. |
| Porte | Bloque un passage ; ouverte par levier, plaque ou clé ancienne. |
| Plaque de pression | Déclenche un mécanisme (porte, piège). |
| Passage secret | Mur discret, révélable par interaction, mécanisme ou torche. |
| Coffre | Contient de l'or ou une relique. |
| Clé ancienne | Objet de progression ramassé automatiquement, utilisé automatiquement sur la porte correspondante. |
| Pièces d'or | Ramassées au contact. Conservées même en cas d'échec. |
| Relique | Objet de collection permanent, unique par emplacement. |
| Artefact principal | Déclenche l'alarme et l'évasion. |

## 6. Accessoires

Trois accessoires maximum, chacun lié à un bouton permanent (mobile) ou une touche (PC).

| # | Accessoire | Effet | Points ouverts |
|---|---|---|---|
| 1 | **Sablier** | Ralentit temporairement le temps du gameplay (créatures, pièges, effondrements). | Charges / recharge ? Ralentit-il aussi le compte à rebours ? |
| 2 | **Torche** | Éclaire les zones sombres, révèle certains dangers et passages. | Durée / consommable ou permanente ? |
| 3 | **Antidote** | Neutralise l'empoisonnement. | Nombre de doses ? Comment en obtenir ? |

Pas d'inventaire, pas de roue de sélection. Le mode d'acquisition des accessoires est **[À DÉCIDER]** (voir `GAME_RULES.md` §7).

## 7. Créatures et dangers

Créatures initiales, comportements simples et lisibles :

| Créature | Comportement proposé | Effet |
|---|---|---|
| Araignée | Patrouille fixe, descend d'un fil / guette depuis un recoin. | Dégâts. |
| Serpent | Dort, s'éveille à proximité, charge en ligne droite. | Poison. |
| Scorpion | Erre dans une zone, plus rapide dans le noir. | Poison ou dégâts. |

Pièges envisagés : piques rétractables, fléchettes murales, dalles qui s'effondrent, boules roulantes (phase d'évasion), jets de flammes. Règle : **tout piège est annoncé** (télégraphie visuelle et/ou sonore) avant de pouvoir blesser.

Pas de combat complexe. La question d'un moyen minimal de repousser une créature est **[À DÉCIDER]** (proposition : aucun).

## 8. Progression et rejouabilité

- **Rangs et médailles** Bronze / Argent / Or par temple (critères : `GAME_RULES.md` §9).
- **Records personnels** par temple et par couple (temple, sortie).
- **Collection permanente de reliques**, consultable depuis un menu.
- **Carte du monde** progressive avec brouillard de découverte.
- **Secrets et trésors cachés** comptabilisés par temple (« 3/5 secrets »).
- **Pas de boutique ni d'amélioration achetable** : l'or est une mesure de performance et de collection, pas une monnaie. **[À DÉCIDER : l'or a-t-il un autre usage ?]**
- **Classements mondiaux** : phase ultérieure, optionnelle, déconnectée de la sauvegarde (voir `ARCHITECTURE.md` §9).

## 9. Commandes (résumé)

| Action | Mobile (paysage) | PC |
|---|---|---|
| Déplacement | Joystick analogique virtuel, bas gauche | ZQSD ou flèches |
| Interagir | Bouton contextuel, bas droite | E |
| Sablier | Bouton accessoire 1 | Espace ou 1 |
| Torche | Bouton accessoire 2 | 2 |
| Antidote | Bouton accessoire 3 | 3 |
| Pause | Bouton pause (haut, dans la zone sûre) | Échap |

Remarque : le cahier des charges associe Espace au sablier **et** 1 aux accessoires ; Espace et 1 activeraient donc tous deux le sablier. À confirmer. Détails : `MOBILE_CONTROLS.md`.

## 10. Écrans

1. Écran titre **illustré** / menu principal (Continuer, Nouvelle partie, Reliques, Réglages).
2. Carte du monde.
3. Temple (HUD : santé, or, indicateur de secrets, accessoires ; compte à rebours en phase d'évasion).
4. Pause (reprendre, réglages, abandonner le temple).
5. Résultat (temps, or, secrets, reliques, santé, rang, médaille, record).
6. Collection de reliques.
7. Réglages (volumes musique/effets, taille/opacité des commandes tactiles, côté du joystick **[À DÉCIDER]**, vibrations **[À DÉCIDER]**, langue **[À DÉCIDER]**).

## 11. Audio (résumé)

Musiques originales composées par le développeur : menu, exploration, tension, évasion, victoire, défaite. Effets sonores pour mécanismes, pièges (télégraphie), créatures, pas, collectes. Détails : `AUDIO_SYSTEM.md`.

## 12. Hors périmètre

Voir `CLAUDE.md` §2. Ces éléments ne doivent pas réapparaître, y compris sous forme « optionnelle ».

## 13. Langue et accessibilité

- Langue de l'interface : français au minimum ; textes externalisés dans des tables pour permettre d'autres langues **[À DÉCIDER : langues au lancement]**.
- Accessibilité envisagée : télégraphie double (visuelle + sonore) des pièges, taille des commandes réglable, pas de dépendance exclusive à la couleur pour les informations critiques, option de réduction des secousses d'écran.

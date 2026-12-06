# ARCHITECTURE — Architecture logicielle proposée
## L'AVENTURIER — LÖVE 11.5 / Lua

Version : 0.1 (Mission 00). Statut : proposition à valider.

---

## 1. Principes

1. **Couches à dépendances descendantes** : une couche n'importe que les couches inférieures.
2. **Logique séparée du rendu** : l'état du jeu est une donnée ; le rendu le lit, ne le modifie pas.
3. **Génération en Lua pur** : testable sans LÖVE, déterministe.
4. **Actions plutôt que périphériques** : le gameplay ne connaît ni le clavier ni l'écran tactile.
5. **Données plutôt que code** : équilibrage (vitesses, budgets, scoring) dans `data/`.
6. **Pas de module vide** : l'arborescence ci-dessous est la cible ; un dossier n'est créé que lorsqu'il reçoit du code.
7. **Aucune dépendance obligatoire** à une bibliothèque tierce au démarrage du projet.

## 2. Couches

```
┌──────────────────────────────────────────────────────────┐
│ scenes/        Écrans : titre, carte du monde, temple,   │
│                pause, résultat, reliques, réglages       │
├───────────────┬───────────────────┬──────────────────────┤
│ ui/           │ render/           │                      │
│ HUD, menus,   │ caméra, tuiles,   │                      │
│ commandes     │ sprites, lumière, │                      │
│ tactiles      │ effets            │                      │
├───────────────┴───────────────────┤                      │
│ game/  logique : run, joueur, collisions, interactions,  │
│        créatures, pièges, évasion, scoring               │
│ world/ carte du monde, nœuds, brouillard                 │
│ progression/ reliques, records, médailles                │
├──────────────────────────────────────────────────────────┤
│ gen/   génération + validation des temples (Lua pur)     │
├──────────┬──────────┬──────────┬──────────┬──────────────┤
│ input/   │ audio/   │ save/    │ platform/│ online/      │
│ actions  │ musique, │ stockage │ cycle de │ (futur,      │
│ clavier, │ effets,  │ A/B,     │ vie,     │ désactivé,   │
│ tactile  │ volumes  │ schéma,  │ écran,   │ isolé)       │
│          │          │ migration│ safe area│              │
├──────────┴──────────┴──────────┴──────────┴──────────────┤
│ core/  boucle, scènes, événements, temps, rng, log, conf │
└──────────────────────────────────────────────────────────┘
```

Règles de dépendance :
- `gen/` ne dépend que de `core/rng.lua` et `core/util` (pas de `love.*`).
- `game/` ne dépend pas de `render/`, `ui/`, `scenes/`. Il n'appelle jamais `love.graphics`.
- `save/` ne dépend pas de `game/` : il reçoit/renvoie des tables de données conformes au schéma. Ce sont `world/` et `progression/` qui savent se sérialiser en tables simples.
- `online/` n'est appelé que par `scenes/` (écran résultat, futur menu classement), jamais par `save/` ni `game/`.
- `audio/` est piloté par événements (`core/events`) ; le gameplay émet `"artifact_taken"`, l'audio réagit.

## 3. Arborescence cible

```
Aventurier/
├── CLAUDE.md
├── 00_DOCUMENTATION/          Documents de conception
├── main.lua                   Point d'entrée LÖVE : délègue à core/app
├── conf.lua                   Configuration LÖVE (identity, fenêtre, modules)
├── src/
│   ├── core/
│   │   ├── app.lua            Boucle (pas fixe), dispatch des callbacks LÖVE
│   │   ├── scene_manager.lua  Pile de scènes (push/pop/replace)
│   │   ├── events.lua         Bus d'événements minimal (publish/subscribe)
│   │   ├── clock.lua          real_dt, game_dt, time_scale (sablier)
│   │   ├── rng.lua            PRNG déterministe Lua pur + hash32
│   │   └── log.lua            Journal (console + tampon consultable)
│   │   (les constantes sont lues directement par require("data.xxx") : pas de module config)
│   ├── platform/
│   │   ├── display.lua        Échelle entière, vue logique, safe area, DPI
│   │   └── lifecycle.lua      focus/visible/lowmemory/quit → pause + sauvegarde
│   ├── input/
│   │   ├── actions.lua        État des actions (move_x/y, interact, item_1..3, pause)
│   │   ├── keyboard.lua       ZQSD/flèches/E/Espace/1-3/Échap → actions
│   │   ├── touch_router.lua   Attribution des identifiants tactiles aux contrôles
│   │   ├── virtual_stick.lua  Joystick analogique (modèle, sans dessin)
│   │   └── touch_button.lua   Bouton tactile (modèle, sans dessin)
│   ├── gen/
│   │   ├── generator.lua      Orchestration du pipeline, GENERATOR_VERSION
│   │   ├── layout.lua         Salles, graphe, boucles
│   │   ├── locks.lua          Verrous/clés, leviers
│   │   ├── chasms.lua         Gouffres et ponts de corde (06/12/2026)
│   │   ├── rivers.lua         Rivières à piranhas (06/12/2026)
│   │   ├── populate.lua       Pièges, créatures, or, coffres, reliques
│   │   ├── rasterize.lua      Graphe → grille de tuiles
│   │   ├── collapse_plan.lua  Plan d'effondrement de l'évasion
│   │   └── validator.lua      Règles V1–V9
│   ├── world/
│   │   ├── world_map.lua      Graphe des nœuds (data/world.lua), brouillard, sorties → temples, temple caché, badge, tenues
│   │   └── fog.lua            Brouillard (carte du monde et mini-carte)
│   ├── game/
│   │   ├── run.lua            État d'un run : phase exploration/évasion, chrono
│   │   ├── temple_state.lua   Structure persistée + état dynamique du run
│   │   ├── player.lua         Mouvement (accélération, normalisation), santé, poison
│   │   ├── collision.lua      AABB contre grille de tuiles + entités solides
│   │   ├── interaction.lua    Recherche de cible, assistance de proximité
│   │   ├── accessories.lua    Sablier, torche, antidote (charges, effets)
│   │   ├── entities/          creatures.lua, traps.lua, mechanisms.lua
│   │   ├── escape.lua         Alarme, effondrements, pièges activés
│   │   └── scoring.lua        Calcul du score, rang, médaille (lit data/scoring.lua)
│   ├── progression/
│   │   └── progression.lua    Reliques, records, médailles, or total
│   ├── render/
│   │   ├── camera.lua         Suivi, bornes, secousse
│   │   ├── tilemap.lua        SpriteBatch par chunk, autotiling
│   │   ├── sprites.lua        Atlas, animations 8 directions
│   │   ├── lighting.lua       Obscurité + lumière de torche (canvas)
│   │   └── fx.lua             Poussière, particules, flash d'alarme
│   ├── ui/
│   │   ├── layout.lua         Placement relatif à la safe area, unités physiques
│   │   ├── hud.lua            Santé, or, chrono, accessoires
│   │   ├── touch_controls.lua Dessin du joystick et des boutons
│   │   ├── widgets.lua        Boutons de menu, listes
│   │   ├── text.lua           Polices (taille en mm), textes externalisés
│   │   └── debug_overlay.lua  FPS, temps CPU, mémoire, appels de dessin
│   ├── audio/
│   │   ├── audio.lua          Volumes, bus musique/effets, pause globale
│   │   ├── music_director.lua États musicaux, fondus enchaînés
│   │   └── sfx.lua            Banque d'effets, limitation de polyphonie
│   ├── save/
│   │   ├── store.lua          Emplacements A/B, séquence, hash, quarantaine
│   │   ├── codec.lua          Sérialisation texte sûre (sans load)
│   │   ├── schema.lua         Validation structurelle
│   │   └── migrations.lua     Chaîne de migrations v(n) → v(n+1)
│   ├── online/                (créé seulement lors d'une mission dédiée)
│   └── scenes/
│       ├── title.lua, world_map.lua, temple.lua, pause.lua,
│       ├── results.lua, relics.lua, settings.lua
│       └── device_test.lua    Écran de test de l'appareil (outil, Mission 01)
├── data/                      Constantes et équilibrage (tables Lua de confiance)
│   ├── player.lua, accessories.lua, creatures.lua, traps.lua
│   ├── difficulty.lua, scoring.lua, relics.lua
│   └── strings_fr.lua
├── assets/
│   ├── gfx/  (tilesets, sprites, ui, fonts)
│   ├── music/ (OGG)
│   └── sfx/   (WAV ou OGG courts)
├── lib/                       Bibliothèques tierces éventuelles, avec licence
├── tests/                     Tests Lua purs (gen, rng, save, migrations, scoring)
└── tools/                     Scripts de build (.love, Android, empreintes de seeds)
```

État au 03/12/2026 (Mission 05) : `save/` (`codec`, `store`, `schema`, `migrations`, `temple_codec`, `backend_love`, `backend_memory` pour les tests) ; `world/world_map.lua` (minimal) ; `progression/` (`profile.lua` : partie et accès à la sauvegarde, `settings.lua`, `session.lua`) ; `scenes/title.lua` (scène de démarrage). La scène d'exploration a un « mode monde » (temple de la partie, sauvegarde) ; elle sera renommée en scène de temple en Mission 08.

État au 03/12/2026 (Mission 04) : `render/` : `placeholder_art.lua` (planches provisoires dessinées par le code), `assets.lua` (chargement des PNG, repli sur les planches provisoires), `tilemap.lua` (blocs SpriteBatch, autotiling, torches), `lighting.lua`, `camera.lua` (secousse), `temple_renderer.lua` (composition, tri en profondeur) ; `data/tilesets/jungle.lua` ; `assets/gfx/placeholder_jungle_*.png`.

État au 03/12/2026 (Mission 03) : `core/rng.lua` ; `gen/` complet (`grid`, `layout` qui regroupe squelette + rôles + salles secrètes, `locks`, `rasterize`, `populate`, `collapse_plan`, `validator`, `generator`) ; `scenes/temple_viewer.lua` (scène de démarrage provisoire) ; `tools/gen_stats.lua` (statistiques : `luajit tools/gen_stats.lua 1000`).

État au 03/12/2026 (Mission 02) : `input/` complet, `game/grid_map.lua`, `game/collision.lua`, `game/player.lua`, `render/camera.lua` (version minimale, étendue en Mission 04), `ui/touch_controls.lua`, `scenes/movement_test.lua` (terrain de test, scène de démarrage provisoire), `data/maps/test_playground.lua`, `tests/` (lanceur maison : `luajit tests/run.lua`).

Les masters audio WAV et sources graphiques (.aseprite, .psd) restent **hors du dossier du jeu packagé** (ex. `_sources/`, exclu du .love).

## 4. Boucle principale

- **Pas fixe de simulation** à 60 Hz avec accumulateur (`core/app.lua`), plafonné (ex. 5 pas max par image) pour éviter la « spirale de la mort » après une interruption.
- Motifs : collisions fiables (pas de tunnel avec des `dt` irréguliers), comportement identique sur écrans 60/90/120 Hz, ralenti du sablier cohérent.
- Rendu à chaque image ; interpolation de position optionnelle si saccades constatées sur écrans > 60 Hz **[à tester]**.
- `love.update(dt)` : `dt` borné (ex. 0,25 s) — un retour de mise en veille ne doit pas faire avancer le jeu de plusieurs secondes.

## 5. Machine à états

### Scènes (pile)
`title` → `world_map` → `temple` (+ `pause` empilée) → `results` → `world_map`.

### Phases d'un run (`game/run.lua`)
```
LOADING → EXPLORATION ──(artefact)──► ESCAPE ──(sortie)──► SUCCESS
              │                          │
              └──(abandon)──► ABORTED    └──(santé 0 / chrono 0)──► FAILED
```
Chaque transition émet un événement (`run_phase_changed`) consommé par l'audio, le HUD et la sauvegarde.

## 6. Données d'un temple

Deux niveaux :
- **`TempleData`** (persisté, produit par `gen/`) : `seed`, `generator_version`, `w`, `h`, `tiles` (tableau d'entiers), `entities` (liste triée par id), `exits`, `secrets`, `relics`, `collapse_plan`.
- **`RunState`** (volatil, sauf suspension) : positions dynamiques, créatures, pièges, chrono, santé, collectes du run.

`temple_state.lua` combine `TempleData` + `TempleProgress` (persisté : découvertes, coffres ouverts…) pour construire le niveau jouable.

## 7. Collisions et déplacements

- Joueur : boîte de collision réduite (≈ 10×8 px aux pieds pour un sprite 16×24) **[à valider en Mission 02]**.
- Résolution axe par axe (X puis Y) contre la grille ; **glissement d'angle** : si le joueur heurte un coin de mur de quelques pixels, il est décalé latéralement (confort indispensable au joystick).
- Entités solides dynamiques (portes, blocs) : petite liste de rectangles testée en plus de la grille.
- Recherche spatiale : grille uniforme (hash par case) pour créatures/pièges ; pas de bibliothèque physique (love.physics/Box2D non nécessaire).
- Mouvement : accélération / décélération progressives, vitesse max, vecteur d'entrée normalisé (diagonales), zone morte gérée par l'entrée (voir `MOBILE_CONTROLS.md`).

## 8. Interaction contextuelle

`game/interaction.lua` sélectionne chaque image **une seule cible** :
- candidates dans un rayon donné devant/autour du joueur ;
- score = distance pondérée + bonus d'alignement avec la direction du regard + priorité de type ;
- **hystérésis** : la cible courante est conservée tant qu'elle reste valide, pour éviter le clignotement entre deux cibles proches ;
- l'icône du bouton contextuel reflète la cible (levier, coffre, mur suspect…).

## 9. Fonctionnalités en ligne futures

- Module `src/online/` créé uniquement lors d'une mission dédiée, désactivé par défaut, activable dans les réglages.
- Interface visée : `online.submit_result(result)` et `online.fetch_leaderboard(temple_key, exit_id)`, **asynchrones** (thread LÖVE), sans effet si indisponible.
- LÖVE 11.5 n'inclut pas de client HTTPS (le module HTTPS arrive avec 12.0) : il faudrait une bibliothèque native (lua-https) compilée par plateforme, risque notable sur iOS (voir `TECHNICAL_RISKS.md` R14). Alternative : attendre la version finale de LÖVE 12.0.
- Clé de classement : `(world_seed?, temple_seed, generator_version, exit_id)` — à concevoir, car deux joueurs n'ont pas les mêmes temples avec des `world_seed` différentes. **Les classements mondiaux supposent des temples communs** : à décider (seeds publiques partagées ?).
- La sauvegarde ne contient aucune donnée en ligne obligatoire. Aucune requête réseau au démarrage.

## 10. Performance (lignes directrices)

- Tuiles en `SpriteBatch` par chunk (ex. 16×16 tuiles), reconstruits uniquement lors d'un changement (effondrement, porte).
- Un seul atlas de texture par biome + un atlas d'interface, pour limiter les changements d'état.
- Éviter la création de tables dans `update`/`draw` (vecteurs temporaires réutilisés).
- Lumière : canvas basse résolution (taille de la vue logique) en mode multiplicatif plutôt qu'un shader complexe ; shader seulement si mesuré utile.
- Collecte de déchets : surveiller `collectgarbage("count")` dans l'overlay de debug ; pas d'appels GC manuels sauf constat.
- Overlay de debug (F3 / appui long à 3 doigts) : FPS, temps update/draw, mémoire Lua, draw calls (`love.graphics.getStats`).

## 11. Tests

- **Lua pur exécutable avec LuaJIT** (sans LÖVE) pour `core/rng`, `gen/*`, `save/codec`, `save/schema`, `save/migrations`, `game/scoring`.
- Petit lanceur de tests maison (`tests/run.lua`) — pas de dépendance (busted possible plus tard).
- Tests d'empreinte de génération : liste de seeds de référence → hash attendu.
- Tests de sauvegarde : corruption simulée (fichier tronqué, hash faux, version future), reprise sur l'emplacement de secours.
- Tests manuels sur appareil : checklist par mission (`ROADMAP.md`).

## 12. Bibliothèques tierces envisagées (aucune requise)

| Besoin | Option | Décision |
|---|---|---|
| Sérialisation | Codec maison (tables simples → texte) ou `rxi/json.lua` (MIT) | Proposé : codec maison, petit et contrôlé. À valider. |
| Tweens d'interface | Code maison minimal | — |
| Collisions | Code maison (grille) ; `bump.lua` (MIT) en repli | Code maison |
| Tests | Lanceur maison ; `busted` plus tard | Lanceur maison |

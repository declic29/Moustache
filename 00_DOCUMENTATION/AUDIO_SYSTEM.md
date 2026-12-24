# AUDIO_SYSTEM — Architecture audio
## L'AVENTURIER

Version : 0.1 (Mission 00). Musiques originales composées par le développeur. Aucune musique commerciale.

---

## 1. Contenus

### 1.1 Musiques
| Identifiant | Usage | Boucle |
|---|---|---|
| `menu` | Écran titre, menus | Oui |
| `world_map` | Carte du monde (peut réutiliser `menu`) **[À DÉCIDER]** | Oui |
| `explore` | Exploration d'un temple (une par biome à terme) | Oui |
| `tension` | Exploration près d'un danger ou de la salle du trésor **[règle de déclenchement À DÉCIDER]** | Oui |
| `escape` | Phase d'évasion | Oui |
| `victory` | Résultat réussi | Non (jingle) puis silence ou `menu` |
| `defeat` | Échec | Non (jingle) |

### 1.2 Effets sonores (familles)
Pas (selon le sol), interactions (levier, porte, coffre, mur secret), collectes (or, relique, clé), artefact + alarme, télégraphie des pièges, créatures, dégâts/poison/antidote, accessoires (sablier, torche), effondrements, interface (validation, retour, erreur douce), compte à rebours (tic dans les 10 dernières secondes).

## 2. Formats

| Usage | Format | Mode de chargement LÖVE |
|---|---|---|
| Musiques en jeu | **OGG Vorbis** | `love.audio.newSource(path, "stream")` — lecture en flux, faible mémoire |
| Effets courts | **WAV** (ou OGG si la taille du paquet l'exige) | `"static"` — décodé en mémoire, latence minimale |
| Masters | WAV 24 bits / 48 kHz | **Hors du paquet** (`_sources/audio/`) |

- Fréquence d'échantillonnage du jeu : 44,1 kHz ou 48 kHz, **uniforme** pour tous les fichiers (évite le rééchantillonnage) **[À DÉCIDER]**.
- Effets en **mono** (permet le panoramique stéréo/positionnel), musiques en stéréo.
- Taille du paquet : de nombreux WAV augmentent fortement la taille de l'APK/IPA ; prévoir de convertir en OGG les effets longs (ambiances, grondements) **[à mesurer]**.
- Normalisation recommandée : musiques autour de −16 LUFS intégré, effets équilibrés à l'oreille par rapport à la musique ; vérification sur haut-parleur de téléphone.

## 3. Architecture

```
            ┌────────────────────────────┐
 events ──► │ music_director.lua         │  états : menu / explore / tension / escape / jingle
 (run_phase │  - choix du morceau        │  fondus enchaînés entre 2 sources « stream »
  changed,  │  - fondus, file d'attente   │
  artifact) └─────────────┬──────────────┘
                          ▼
            ┌────────────────────────────┐
            │ audio.lua                  │  volumes : maître × bus (musique, effets)
            │  - bus et volumes           │  pause/reprise globales (cycle de vie)
            │  - pause globale            │  chargement / déchargement par scène
            └─────────────┬──────────────┘
                          ▲
            ┌─────────────┴──────────────┐
 events ──► │ sfx.lua                    │  banque d'effets, clones de Source,
            │  - lecture, variation       │  limitation de polyphonie, priorité,
            │  - position stéréo          │  légère variation de hauteur
            └────────────────────────────┘
```

- Le gameplay **n'appelle pas** l'audio directement pour la musique : il émet des événements (`run_phase_changed`, `artifact_taken`, `danger_near`) et le directeur musical décide.
- Pour les effets ponctuels, appel direct simple `sfx.play("lever")` autorisé, ou par événement.

## 4. Transitions musicales

- **Fondu enchaîné** : deux sources `stream` actives pendant la transition ; volume de l'une de 1 → 0 et de l'autre de 0 → 1 sur une durée paramétrable (ex. 1,5 s ; 0,3 s pour le passage brutal vers `escape`).
- Courbe de volume à puissance constante (`cos/sin`) pour éviter le creux perçu au milieu du fondu.
- Les volumes sont mis à jour avec `real_dt` (le sablier ne ralentit pas la musique **[PROPOSÉ ; un filtre « ralenti » serait un bonus éventuel]**).
- **Option « couches » (stems)** : `explore` et `tension` composés au même tempo et à la même tonalité, lus en parallèle et synchronisés, on fait varier le volume de la couche tension. Plus riche, mais demande une contrainte de composition et un test de synchronisation des sources en streaming **[À DÉCIDER avec le compositeur ; à tester sur Android]**.
- Points de boucle : LÖVE boucle un fichier entier (`setLooping(true)`). Une intro non bouclée nécessite soit deux fichiers (intro + boucle enchaînés par code, risque de micro-coupure à tester), soit une boucle intégrale. Recommandation : **boucles intégrales** dans un premier temps.
- Jingles `victory`/`defeat` : la musique en cours est coupée par un fondu court, puis le jingle est joué une fois.

## 5. Effets sonores

- Chaque effet est chargé une fois (`static`) ; la lecture simultanée se fait par `Source:clone()` dans un petit **pool** par effet (ex. 4 voix max), recyclé.
- **Polyphonie globale** limitée (ex. 24 voix) avec priorités : alarme et télégraphie des pièges > dégâts > créatures > pas > ambiance.
- **Variation** : hauteur ±5 % et choix parmi 2–4 variantes pour les sons répétitifs (pas, or).
- **Bruits en boucle** (17/12/2026) : `sfx.loop(nom, actif, hauteur)` appelé à chaque image ; la boucle joue tant que `actif` est vrai et se met en pause dès qu'il est faux. `sfx.stop_loops()` coupe tout (pause d'une scène, sortie de scène). Utilisé pour les pas du héros (`footsteps`) : uniquement quand il se déplace vraiment (pas contre un mur, pas à l'arrêt, pas pendant la mort), dans les temples et sur la carte du monde ; hauteur de 0,85 (lent) à 1,15 (vitesse maximale) dans les temples.
- **Spatialisation simple** : volume selon la distance au joueur et panoramique gauche/droite selon la position horizontale à l'écran (`Source:setPosition` avec un auditeur au centre, effets en mono). La télégraphie des pièges doit rester audible même hors écran proche (accessibilité).
- Les effets liés au gameplay (pièges, créatures) suivent `game_dt` pour leur rythme de déclenchement, mais leur lecture audio n'est pas ralentie (pas de changement de hauteur au ralenti, sauf décision contraire).

## 6. Volumes et réglages

- Trois réglages : **Maître**, **Musique**, **Effets** (0–100 %), stockés dans `settings.cfg`.
- Volume effectif = maître × bus × volume propre du son × facteur de fondu.
- `love.audio.setVolume` pour le maître ; volumes des bus appliqués par `audio.lua` sur chaque source.
- Option « couper le son quand le jeu est en arrière-plan » : toujours actif sur mobile.

## 7. Cycle de vie

- `love.focus(false)` / `love.visible(false)` : `love.audio.pause()` (renvoie les sources en cours pour les reprendre). Un correctif de LÖVE 11.5 signale qu'Android ne mettait pas toujours l'audio en pause à la minimisation : la pause explicite est donc obligatoire.
- Retour : reprise des sources mises en pause ; si le jeu reste en pause, musique de pause atténuée **[PROPOSÉ]**.
- Respect du mode silencieux iOS (catégorie de session audio « ambient » vs « playback ») : comportement à vérifier sur appareil **[à tester]**.
- Interruptions (appel téléphonique, autre application audio) : à tester sur Android et iOS.

## 8. Organisation des fichiers

```
assets/music/   menu.ogg, explore_jungle.ogg, tension.ogg, escape.ogg, victory.ogg, defeat.ogg
assets/sfx/     ui_confirm.wav, step_stone_1.wav … step_stone_4.wav, lever_pull.wav, alarm.wav …
data/audio.lua  table : id → fichier, volume relatif, boucle, priorité, voix max, variantes
_sources/audio/ masters WAV (hors paquet)
```

Le jeu fonctionne **sans aucun fichier audio** : un son manquant journalise un avertissement et est ignoré (utile pendant le développement).

## 9. Tests (Mission 10)

- Fondus enchaînés sans clic ni coupure (bureau + Android).
- Streaming de deux musiques simultanées sans saccade sur appareil d'entrée de gamme.
- 20 effets simultanés : pas de chute de FPS, priorités respectées.
- Arrière-plan / retour / appel entrant.
- Équilibre des volumes sur haut-parleur de téléphone et au casque.

# ROADMAP — Découpage des futures missions
## L'AVENTURIER

Version : 0.1 (Mission 00). Chaque mission se termine par une **validation humaine** avant la suivante (`CLAUDE.md` §8).
Principe directeur : **tester sur smartphone dès la Mission 01**, et le faire à chaque mission qui touche aux commandes, au rendu ou aux performances.

---

## Vue d'ensemble

| # | Mission | Résultat jouable / vérifiable | Test smartphone |
|---|---|---|---|
| 00 | Cadrage et documentation | Ce dossier | — |
| 01 | Socle technique et chaîne de test mobile | Application vide robuste qui tourne sur PC et Android | ✅ T01, T02, T05 |
| 02 | Commandes et déplacement | Personnage placeholder qui se déplace sur une carte faite à la main | ✅ T03, T04, T12 |
| 03 | Génération et validation des temples | Générateur déterministe + visualiseur de debug | — (option) |
| 04 | Rendu des temples | Temple généré parcouru avec tilemap, caméra, obscurité | ✅ T07 (préliminaire) |
| 05 | Sauvegarde locale | Persistance du monde et des temples, A/B, secours, suspension | ✅ T05, T06 |
| 06 | Interactions et secrets | Leviers, portes, clé, coffres, passages secrets, sorties | ✅ |
| 07 | Dangers et accessoires | Pièges, créatures, santé (cœurs + 9 vies par monde), poison, sablier/torche/antidote | ✅ |
| 08 | Boucle complète : artefact et évasion | Exploration → évasion → résultat, rang, médaille | ✅ |
| 09 | Carte du monde et progression | Carte en 6 mondes de 5 temples (+ temples cachés), brouillard, embranchements par les sorties, brouillard dans le temple, fragments de carte, reliques et tenues gagnées, badge « 9 vies », records, revisite | ✅ |
| 10 | Audio | Directeur musical, fondus, effets, volumes | ✅ T08 |
| 11 | Interface, réglages, accessibilité | Écran de démarrage illustré, menu des tenues du chat, menus finaux, options, aide au premier temple, textes externalisés | ✅ |
| 12 | Performance et packaging | Builds Windows/Linux/macOS/Android (+ iOS selon matériel) | ✅ T07, T09, T10, T11 |
| 13 | (Futur, optionnel) Étude des classements en ligne | Document d'étude, aucun impact sur la sauvegarde | — |
| 14 | Monde 2 : Souterrain | Tileset donjon, dangers adaptés, 5 temples | ✅ |
| 15 | Monde 3 : Égypte | Tileset pyramides, 5 temples (Égypte avant les Caraïbes depuis le 19/12/2026) | ✅ |
| 16 | Monde 4 : Caraïbes | Tileset plage et pirates, 5 temples | ✅ |
| 17 | Monde 5 : Sous l'eau | Tileset coraux, chat avec masque et bouteilles, jauge d'oxygène, 5 temples | ✅ |
| 18 | Monde 6 : Cité grecque | Tileset ville antique, 5 temples | ✅ |

**Structure du jeu (décidée le 03/12/2026, voir `GDD.md` §2 bis)** : écran illustré → carte du monde avec brouillard → temple avec brouillard → sortie = retour à la carte et nouvelle zone ; 6 mondes de 5 temples. Les Missions 01 à 12 construisent le jeu complet sur le monde 1 (jungle) ; chaque monde suivant ajoute surtout des graphismes et des variantes de dangers, avec le même moteur. Le moteur prévoit dès la Mission 09 plusieurs mondes (biome par nœud).

La production artistique et musicale avance en parallèle (développeur) ; le code utilise des placeholders jusqu'à leur intégration.

---

## Mission 01 — Socle technique et chaîne de test mobile
**Objectif** : une base saine et testée sur appareil, avant tout gameplay.
- `main.lua`, `conf.lua`, `src/core/` (app à pas fixe, scene_manager, events, clock, log, config).
- `src/platform/display.lua` : échelle entière, vue logique variable, safe area, DPI ; écran de test affichant mesures et zones.
- `src/platform/lifecycle.lua` : pause sur perte de focus, `dt` borné, bouton retour.
- Overlay de debug (FPS, mémoire, temps update/draw).
- `tools/` : script de création du `.love` (+ variante `adb push`).
- Documentation de la procédure de test Android (LÖVE Loader) : `MOBILE_TEST_PROCEDURE.md`.
**Critères d'acceptation** : lancement sur PC et sur au moins un Android réel en paysage ; mesures de safe area/DPI relevées et consignées ; retour d'arrière-plan sans bug.
**Prérequis humains** : smartphone Android disponible ; validation des valeurs proposées (identity, résolution logique, tuile 16 px).

## Mission 02 — Commandes et déplacement
- `src/input/` complet : actions, clavier (scancodes), routeur tactile multitouch, joystick dynamique, boutons.
- `src/ui/touch_controls.lua` : dessin placeholder des commandes.
- `game/player.lua` + `game/collision.lua` : accélération, normalisation, collisions grille, glissement d'angle, 8 directions.
- Carte de test faite à la main (couloirs de 1 et 2 cases, angles, pièces).
**Acceptation** : checklist `MOBILE_CONTROLS.md` §10 validée sur appareil.

## Mission 03 — Génération et validation des temples
- `core/rng.lua` (PRNG + hash32) avec tests.
- `src/gen/` : squelette, rôles, verrous, peuplement (marqueurs), rasterisation, plan d'effondrement, validateur V1–V9.
- Visualiseur de debug (scène qui affiche la grille, les rôles, les chemins) et saisie de seed.
- Tests : déterminisme (empreintes), 10 000 seeds → taux de validation, temps de génération.
**Acceptation** : 100 % des temples livrés valides ; génération < 200 ms sur mobile pour la taille max **[cible à confirmer]**.
**Décisions requises avant** : D04 (taille), règles de sorties (§5 de GAME_RULES).

## Mission 04 — Rendu des temples
- `render/` : caméra, tilemap en SpriteBatch par chunk, autotiling, sprites et animations 8 directions (placeholders), tri en Y, calque d'obscurité.
- Premier tileset placeholder dans la palette d'un biome.
**Acceptation** : 60 FPS sur appareil cible avec le plus grand temple et l'obscurité active.

## Mission 05 — Sauvegarde locale
- `save/` : codec, schéma, store A/B, secours, quarantaine, migrations (cadre + test v1→v2 fictif), suspension.
- `world/world_map.lua` minimal (dérivation des seeds, nœuds) pour avoir des données réelles à persister.
**Acceptation** : tests `SAVE_SYSTEM.md` §11 au vert ; application tuée en plein run sur Android → reprise.

## Mission 06 — Interactions et secrets
Leviers, portes, plaques, clé ancienne automatique, coffres, or, passages secrets, découverte des sorties, assistance de proximité et bouton contextuel, mini-carte avec brouillard.
**Décisions requises** : D05, D15.

## Mission 07 — Dangers et accessoires
Pièges télégraphiés, araignées/serpents/scorpions (IA simple, données dans `data/`), santé, poison, sablier (time_scale), torche (lumière + révélation), antidote.
**Décisions requises** : D01, D02, D14.

## Mission 08 — Boucle complète : artefact et évasion
Prise de l'artefact, alarme, compte à rebours, effondrements planifiés, pièges activés, sorties accessibles, victoire/échec, écran de résultat, score, rang, médaille, records.
**Décisions requises** : D03, D06, D07, D08, D09, D13, D17, D21.

## Mission 09 — Carte du monde et progression
Scène carte du monde, brouillard, nœuds connus/accessibles, voyage, carrefours, revisite, collection de reliques, statistiques.
**Décisions requises** : D10, D11, D12.

## Mission 10 — Audio
`audio/` complet selon `AUDIO_SYSTEM.md`, intégration des musiques du développeur.

## Mission 11 — Interface, réglages, accessibilité
Menus définitifs, réglages (volumes, commandes, secousses), aide contextuelle du premier temple, textes externalisés, police bitmap.
**Décisions requises** : D19, inversion gaucher, vibrations.

## Mission 12 — Performance et packaging
Profilage sur appareils variés, optimisations ; builds fusionnés Windows, AppImage Linux, app macOS ; APK/AAB Android avec vérification de l'alignement 16 Ko ; iOS si Mac et iPhone disponibles ; icônes, métadonnées.
**Note** : si l'on vise Google Play, la vérification de l'alignement 16 Ko (R01) gagnerait à être anticipée dès que possible (un essai de build `love-android` dès la Mission 04–05).

## Mission 13 — (Optionnelle, future) Étude des classements en ligne
Document d'étude uniquement : temples communs (seeds partagées), confidentialité/RGPD, HTTPS dans LÖVE 11.5 (bibliothèque native) vs 12.0 (module intégré), anti-triche, hébergement. Aucune modification de la sauvegarde.

---

## Décisions validées (1er décembre 2026)
| Sujet | Décision |
|---|---|
| Version du moteur | **LÖVE 11.5** sur PC et Android (confirmé le 02/12/2026 ; préversion 12.0 envisagée puis écartée) |
| Taille de tuile | 16×16 px |
| Hauteur logique cible | 240 px (échelle entière, vue variable) |
| Dossier de sauvegarde | `laventurier` |
| Appareils de test | Smartphone Android + PC Windows ; iMac disponible (builds macOS, Xcode / simulateur iOS) ; pas d'iPhone |
| Google Play | Pas une cible immédiate ; à réévaluer si le jeu aboutit (R01 suivi, non bloquant) |
| Versionnage | Git, un commit par mission validée |

## État d'avancement
| Mission | État |
|---|---|
| 00 | Livrée |
| 01 | **Validée (03/12/2026).** PC Windows 11.5 : 60 FPS, netteté, pause sur perte de focus. Android 11.5 (02/12/2026, Adreno 618, 2340×1080) : 61 FPS, échelle x4, vue 585×270, 10 doigts simultanés, zone sûre suivie lors d'une rotation de 180°, écran verrouillé en paysage, arrière-plan détecté (`focus` -1/+2, pause affichée, boucle bloquée 57,8 s sans calcul), boutons de 11 mm mesurés à 11 mm. Bouton retour Android → pause confirmé avec la checklist M02. |
| 02 | **Validée (03/12/2026)** sur PC et Android : joystick dynamique, multitouch, boutons, clavier, déplacement, collisions, glissement d'angle, pause (dont bouton retour). 21 tests automatiques au vert. Réglages de départ conservés (`data/player.lua`, `data/input.lua`). |
| 03 | **Validée (03/12/2026)** sur PC et Android. Générateur déterministe (xoshiro128**, vérifié contre une implémentation Python), pipeline complet, validateur V1–V9, 100 % de temples valides sur 5 000 seeds, 1 à 13 ms par temple sur PC, 32 tests automatiques. Visualiseur + exploration du temple. |
| 04 | **Validée (03/12/2026).** Vue 3/4 confirmée, biome jungle, style « jungle en ruines » (grands arbres, lisières à troncs et murets, herbe, piliers à torche, halos doux). Personnage principal du développeur intégré (CC0) : profil statique/course/saut + vues de face et de dos dessinées dans son style ; saut de joie prêt (branché aux clés/artefacts en Missions 06 et 08). Tuiles en blocs de 16×16 (SpriteBatch) avec autotiling 4 bits, variantes, ombres portées, torches animées, objets et créatures, héros 8 directions, tri en profondeur, caméra avec secousse, éclairage (normal / sombre / désactivé). Dessin ≈ 3 ms par image sur PC sans carte graphique (rendu logiciel). |
| 05 | **Validée (03/12/2026)** sur PC et Android (fermeture forcée et reprise confirmées par le développeur). Codec sûr, stockage A/B + SHA-256, secours, quarantaine, migrations, profil (monde minimal, temples persistés compressés, cases explorées), reprise à usage unique, réglages séparés, écran titre. 54 tests automatiques. Ordre conservé : Mission 06 (interactions) ensuite. Personnage principal remplacé par le **chat aventurier avec sac à dos** (03/12/2026, création personnelle du développeur) ; l'aventurier humain reste disponible. |
| 06 | **Validée (03/12/2026).** Or, clés anciennes (ramassage automatique, saut de joie, porte ouverte au contact), leviers, portes, coffres et relique, passages secrets (fouille), découverte des sorties à vue, assistance de proximité (flèche + libellé du bouton), mini-carte avec brouillard (agrandissable), messages, or et clés à l'écran. Persistance selon D15 (permanent : or, coffres, secrets, sorties, reliques ; par visite : clés, leviers, portes, gardés lors d'une reprise). Ajout (03/12/2026) : herses de pics (sans dégâts) baissées par une dalle de pression, dalles qui ouvrent un passage secret, pièges qui se referment derrière le joueur ; générateur version 2 ; décor d'ossements. 64 tests automatiques, dont 300 temples terminables avec les vraies mécaniques (pièges refermés). |
| 07 | **Validée (04/12/2026).** 3 cœurs + 9 vies par monde (D28, badge), poison, pics, flammes, fléchettes, sol fragile (tous annoncés), araignée, serpent, scorpion, sablier (ralenti ×0,4), torche (lumière + révélation des secrets), antidote ; cœurs, vies et charges à l'écran et sur les boutons ; écran « une vie perdue » ; reprise avec cœurs, poison et charges. Ajouts : portraits du chat liés aux 9 vies ; nouvelle image de la clé ancienne ; fléchettes retirées (générateur version 3). |
| 08 | **Validée (06/12/2026).** Prise de l'artefact (bouton « Prendre », aide à l'approche, saut de joie, alarme), compte à rebours (ralenti par le sablier), éboulements annoncés puis gravats, pièges accélérés, victoire par une sortie ou l'entrée, échec (mort ou chrono) avec perte d'une vie et des reliques de la visite, écran de résultat (score sur 1000, médaille, records), revisite avec statue fantôme et « Rejouer l'évasion », reprise d'une évasion interrompue. Ajouts du 04/12/2026 : ambiance d'urgence (secousses, flashs rouges, bord rouge), fragment de carte dans un coffre (sort du coffre, « Ramasser »), 9 cœurs de vies avec fondu, santé en pattes de chat ; salles au trésor (2–3 par temple, ouvertes par une dalle, pièces qui disparaissent après 12 s), compteur d'or du temple, « Trésor complet » (générateur version 4) ; décor (25 objets, lanternes éclairées), cascade animée, compteur d'or encadré, clé dans un coffre ; serpent animé, 2 à 3 serpents par temple (générateur version 5) ; nouveau coffre au trésor animé ; pièges à loup à la place des flammes et du sol fragile (générateur version 6) ; gouffres franchis par un pont de corde qui tangue (générateur version 7) ; rivières à piranhas, traversées à gué, avec la cascade à leur source (générateur version 8) ; éboulements animés (tas de rochers et nuage de poussière) et chutes de pierres autour du chat pendant l'évasion ; piranhas plus mordants ; créatures écartées des pièges (générateur version 9) ; joystick à course plus longue (vitesse dosée) ; évasion chargée en poussière et chutes de pierres ; compteur d'or placé contre le portrait du chat ; brouillard (labyrinthe presque noir, zones vues qui restent éclairées, mini-carte qui se dessine), clé de l'idole toujours dans un coffre, gouffres jamais devant un mur secret (générateur version 10), chrono dans un cadre décoratif ; portes de sortie ouvertes par la clé des sorties, cachée dans un coffre (générateur version 11) ; plus aucune autre porte que celles de l'idole et des sorties (générateur version 12) ; entrée bouchée par un rocher dès la prise de l'idole (générateur version 13) ; une vie perdue ne fait plus rien perdre (pièces, clés, reliques ; pendant l'évasion le chat se relève sur place avec l'idole). 93 tests automatiques. |
| 09 | **Validée (06/12/2026).** Carte du monde (jungle) : brouillard qui s'ouvre sur les temples découverts, 5 temples en embranchements (chaque sortie révèle un temple différent, chemins tracés), voyage libre (le chat, en entier, marche sur les chemins balisés ; action pour entrer), fiche du temple (difficulté, record, médaille, sorties, fragment, relique), temple caché à 5 fragments, monde 2 annoncé « à venir », badge « 9 vies », tenues gagnées (dessins à venir), retour sur la carte après chaque temple, écran titre branché. Illustration de la jungle du développeur, temples placés sur ses bâtiments, chemins le long de ses pistes de sable (virages et fourches). 102 tests automatiques. |
| 14 | **En cours (17/12/2026, lancée par le développeur avec l'illustration du Souterrain).** Fait : carte du Souterrain (illustration du développeur), 5 temples (noms du développeur : Le Sanctuaire du Poisson Doré, La Fosse aux Puces Royales, Le Tombeau du Chatastrophe, La Grotte des Chats-Rognards, Le Repaire du Grand Grattouilleur) et temple bonus « L'Éboulis oublié » placés sur ses couloirs, chemins ; passage entre les mondes par une barque (jungle : sur la rivière, ouverte à la sortie des Ruines de Chat-Pultec ; Souterrain : barque du retour) ; parties où le Souterrain était annoncé « à venir » : barque ouverte au chargement ; 9 vies et fragments comptés par monde ; Égypte annoncée « à venir » depuis le Repaire du Grand Grattouilleur (les Caraïbes viennent ensuite, 19/12/2026). Entrée de temple du développeur posée sur chaque temple découvert de la carte (17/12/2026). Donjons (17/12/2026) : tuiles de pierre, décor de la planche du développeur, ni rivière, ni serpent, ni scorpion ; 1 500 donjons et 100 labyrinthes bonus générés sans échec. Squelette, monstre des donjons (17/12/2026) : erre, poursuit, frappe, reste étourdi. Reste : autres monstres éventuels. |
| 15 | **En cours (20/12/2026, lancée par le développeur avec l'illustration de l'Égypte).** Fait : carte de l'Égypte (illustration du développeur, agrandie ×2, fond flouté), 5 temples posés sur les bâtiments dessinés (noms provisoires : la Tombe de Miaoutankhamon, le Temple de Bastet, le Palais du Pharaon Ronronès, la Pyramide des Mille Griffes, le Grand Obélisque du Sphinx), labyrinthe bonus « le Caveau des sables », escalier Souterrain ↔ Égypte (ouvert quand les 5 temples du Souterrain sont réussis), Caraïbes annoncées « à venir » depuis l'obélisque. Décor des temples (21/12/2026) : tuiles de grès (dalles de la planche du développeur, murs à frise bleue et or), 33 décors des deux planches du développeur (colonnes, statues de pharaon, de sphinx et d'Anubis, sarcophage, braseros et torches qui éclairent, vases, ruines, fresques et niches murales, bannières, papyrus, dalles gravées), 1 à 3 par salle pour ne pas charger ; ni rivière ni piranha ; temples d'Égypte pas terminés refaits avec ces règles. Monstres et pièges (21/12/2026, demande du développeur) : scorpion et momie (planche du développeur : erre, court vers le chat, frappe, reste étourdie), plus de serpent ; ni pièges à loup, ni pics du sol, ni dalles qui lèvent des pics ; bouches à flammes gardées ; herses de pics des verrous gardées. 1er équipement (21/12/2026) : robe égyptienne dorée et bleue (planche du développeur), dans un coffre du 1er temple visité, portée tout de suite, protège des flammes. 2e équipement (21/12/2026) : némès de pharaon (planche du développeur), 2e temple visité, 30 secondes de plus au compte à rebours de l'évasion (les éboulements gardent leurs instants, seul l'effondrement final recule). Artefacts (21/12/2026, planches du développeur) : coussin royal du pharaon (1er temple visité), poisson de cristal (2e), chat égyptien de cristal (3e), souris mécanique de cristal (4e), gamelle de cristal (5e). Musiques des 5 temples, dans l'ordre de visite (21/12/2026, Suno, fournies par le développeur). Niveau final (23/12/2026, D42) : le Cœur de la Pyramide (leviers, coffre, sceptre patte de chat, mur qui s'écroule, porte à patte), puis tableaux des scores et image de fin « Bravo vous avez gagné » → logo, sur la musique titre. Marché sur chaque carte (23/12/2026, D43) : antidote, vie, sablier d'or, boussole magique, carte magique, prix qui montent. Reste : personnage du marchand, équipements 3 à 5, entrées de temple. |

## Recommandations pour la Mission 01 (préparation) — traitées
1. Valider ou ajuster les décisions techniques proposées : LÖVE 11.5, tuile 16 px, hauteur logique cible 240 px, identité de sauvegarde `laventurier`.
2. Préparer un smartphone Android avec LÖVE for Android 11.5 installé.
3. Indiquer si un Mac et un iPhone sont disponibles (stratégie iOS).
4. Indiquer si le projet sera versionné avec Git (recommandé avant la Mission 01).

# TECHNICAL_RISKS — Risques techniques, incertitudes et points à tester
## L'AVENTURIER

Version : 0.1 (Mission 00). Probabilité (P) et impact (I) : Faible / Moyen / Élevé.

---

## 1. Registre des risques

| ID | Risque | P | I | Atténuation | Vérification |
|---|---|---|---|---|---|
| **R01** | **Google Play / pages mémoire de 16 Ko** (Google Play n'est pas une cible immédiate : risque suivi, non bloquant) : les binaires natifs de LÖVE 11.5 (2023) pourraient ne pas être alignés 16 Ko. Exigence imposée aux nouvelles applications et mises à jour ciblant Android 15+ depuis le 1er novembre 2025. | Moyenne | Élevé (publication Play bloquée) | Vérifier l'APK avec l'APK Analyzer ; recompiler `love-android` avec NDK r27+ et alignement 16 Ko si nécessaire ; suivre l'état de la branche `love-android`. | T09, à anticiper dès la Mission 04–05 si Google Play est visé |
| **R02** | **iOS** : iMac disponible mais **pas d'iPhone** ; compte Apple payant requis pour publier ; pipeline Xcode fragile ; version de Xcode limitée par l'âge de l'iMac. | Élevée | Élevé pour iOS, faible pour le reste | Architecture neutre, tests mobiles sur Android ; essai de compilation Xcode + simulateur sur l'iMac ; vérifier la version de macOS de l'iMac. | T10 |
| **R03** | **LÖVE 12.0** non publiée ; OpenGL déprécié par Apple. Une migration future pourrait casser des API (ex. `highdpi`, tactile, `love.data.hash`). Une préversion 12.0 a été testée sur Android le 01/12/2026 : le socle fonctionnait. | Moyenne | Moyen | Cibler 11.5 ; isoler les appels sensibles (`platform/display.lua`, `render/`) ; avertissement intégré si la version n'est pas 11.5. | Revue à la sortie de 12.0 |
| **R04** | **Performances mobiles** : JIT indisponible sur iOS (interpréteur), situation du JIT à vérifier sur Android ; GPU d'entrée de gamme ; lumière par canvas. | Moyenne | Élevé (objectif 60 FPS) | SpriteBatch par chunk, pas d'allocation par image, lumière à résolution logique, profilage dès la Mission 04 sur un appareil modeste. | T07 |
| **R05** | **Déterminisme de génération** : `pairs()`, flottants, `math.random` ou changement de LÖVE peuvent rendre une seed non reproductible. | Moyenne | Moyen (atténué par le stockage des structures) | PRNG maison, règles `CLAUDE.md` §4, tests d'empreintes, `GENERATOR_VERSION`. | Mission 03 |
| **R06** | **Arithmétique 32 bits en LuaJIT** : `bit.*` renvoie des entiers signés ; les nombres Lua sont des doubles (précision entière jusqu'à 2^53). Erreurs subtiles dans le hash/PRNG. | Moyenne | Moyen | Normaliser les sorties (`% 2^32`), tests de vecteurs connus, même résultat bureau/Android. | Mission 03 |
| **R07** | **Qualité des temples** : temples valides mais ennuyeux, injustes ou trop longs. | Élevée | Élevé (cœur du jeu) | Validateur + métriques (longueur des chemins, boucles, densité de dangers) ; visualiseur ; itérations de game design ; gabarits de salles faits main mêlés au procédural. | Missions 03, 08 |
| **R08** | **Gestes système en bord d'écran** (retour Android gestuel, indicateur iOS) en conflit avec le joystick et les boutons. | Moyenne | Moyen | Marges dans la zone sûre, joystick dynamique décalé du bord ; tests sur appareils gestuels. | T03 |
| **R09** | **Événements tactiles perdus** (relâchement manquant lors d'une interruption) → contrôle « collé ». | Faible | Moyen | Libération de toutes les captures sur perte de focus ; réconciliation avec `love.touch.getTouches()`. | T03, T05 |
| **R10** | **Orientation** : `conf.lua` seul ne garantit pas le paysage ; configuration native requise (manifest, Info.plist). | Moyenne | Moyen | Configurer `screenOrientation` / `UISupportedInterfaceOrientations` au packaging ; vérifier avec l'APK de test. | T01 |
| **R11** | **Densité d'écran** : `getDPIScale` ne donne pas toujours une densité physique fiable selon la plateforme → commandes trop petites ou trop grandes. | Moyenne | Moyen | Mesures sur plusieurs appareils ; table de correction ; réglage utilisateur de taille des commandes. | T02 |
| **R12** | **Audio** : synchronisation de couches musicales en streaming, micro-coupures en boucle, pause en arrière-plan (correctif Android 11.5). | Moyenne | Faible à moyen | Boucles intégrales d'abord, fondus enchaînés simples ; pause explicite. | T08 |
| **R13** | **Pauses du ramasse-miettes** (GC) → à-coups. | Moyenne | Moyen | Réutilisation des tables, mesure `collectgarbage("count")`, réglage `setpause`/`setstepmul` si nécessaire. | Mission 04, 12 |
| **R14** | **Classements futurs** : temples différents par joueur (seeds), champ de vision variable, sauvegarde locale modifiable (triche), absence de HTTPS natif dans 11.5 (bibliothèque native à lier statiquement sur iOS, ou migration vers 12.0), RGPD. | Élevée | Moyen (fonction future) | Étude dédiée (Mission 13) ; aucune dépendance de la sauvegarde ; module isolé. | Mission 13 |
| **R15** | **Dérive de périmètre** : réintroduction d'éléments exclus, sur-architecture. | Moyenne | Moyen | `CLAUDE.md` §2 et §4 ; validation à chaque mission. | Continue |
| **R16** | **Application tuée en arrière-plan** → perte de progression. Vérifié le 02/12/2026 (Android, LÖVE 11.5) : `focus(false)` est reçu avant la mise en arrière-plan. | Élevée sur mobile | Élevé | Sauvegarde de suspension sur `focus/visible` **et** périodique pendant le run ; détection de repli par saut de temps (pause au retour) ; ne pas compter sur `love.quit`. | T05 |
| **R17** | **Taille du paquet** (effets WAV, musiques). | Moyenne | Faible | OGG pour les sons longs ; masters hors paquet ; mesure à chaque intégration. | Missions 10, 12 |
| **R18** | **Police et accents** : police bitmap sans glyphes français. | Faible | Faible | Choisir/créer une police avec jeu Latin-1 étendu ; écran de test des glyphes. | Mission 11 |
| **R19** | **Chauffe / batterie** (rendu à 60 FPS continu). | Moyenne | Moyen | VSync, éviter les canvas inutiles, limiter le framerate en menu/pause ; test de 20 minutes. | Mission 12 |
| **R20** | **Écriture de sauvegarde** : pas de renommage dans `love.filesystem`, `os.rename` non portable. | — | Élevé si mal géré | Stratégie A/B sans renommage (`SAVE_SYSTEM.md` §3). | Mission 05, T06 |
| **R21** | **Écrans à haute fréquence** (90/120 Hz) : vitesse ou animations incorrectes si la logique dépend de la fréquence. | Faible | Moyen | Pas fixe de simulation ; vérification sur un appareil 120 Hz. | Mission 02 |
| **R22** | **Équilibre du sablier / compte à rebours** : règles non décidées pouvant casser l'équilibre de l'évasion. | Moyenne | Moyen | Paramètres en données, tests de jeu. | Mission 08 |

## 2. Incertitudes documentaires

- L'état exact de la prise en charge des pages de 16 Ko par la branche actuelle de `love-android` n'a pas été confirmé pendant cette mission.
- L'activation du JIT sur Android dans les builds officiels n'a pas été vérifiée.
- Le comportement exact du bouton retour Android (touche `escape`) et de `getDPIScale` sur Android doit être confirmé sur appareil.
- La date limite de février 2027 mentionnée par la documentation Android pour les mises à jour coexiste avec l'annonce du 1er novembre 2025 : le calendrier précis applicable sera vérifié au moment de la publication.
- Les exigences de l'App Store concernant les applications LÖVE n'ont pas été étudiées en détail (hors périmètre tant que le matériel iOS n'est pas confirmé).

## 3. Points à tester en priorité (ordre recommandé)

1. T01/T02 — Lancement Android, paysage, safe area, DPI (Mission 01).
2. T05 — Arrière-plan / retour (Mission 01).
3. T03/T04 — Multitouch et ressenti du joystick (Mission 02).
4. Taux de validation et temps de génération sur mobile (Mission 03).
5. T07 — 60 FPS avec temple max + obscurité sur appareil modeste (Mission 04).
6. T06 — Robustesse de la sauvegarde avec application tuée (Mission 05).
7. T09 — Build AAB et alignement 16 Ko (dès que Google Play est confirmé comme cible).
8. T10 — Compilation iOS (dès que le matériel est disponible).

# PLATFORM_SPECIFICATION — Faisabilité et contraintes des plateformes
## L'AVENTURIER

Version : 0.1 (Mission 00). Recherche effectuée le 1er décembre 2026.

Légende du statut :
- ✅ **Documenté** : pris en charge officiellement par LÖVE, d'après la documentation ou les notes de version.
- ⚠️ **À vérifier** : faisable selon la documentation, mais pas encore testé pour ce projet ou soumis à des conditions.
- ❌ **Bloquant possible** : contrainte externe susceptible d'empêcher la publication.

**Rien dans ce document n'a encore été testé sur appareil pour ce projet.** Toute affirmation de compatibilité reste à confirmer par les tests listés au §8.

---

## 1. Version de LÖVE retenue

| Élément | Constat | Décision proposée |
|---|---|---|
| Dernière version stable | LÖVE **11.5** (« Mysterious Mysteries »), publiée le 3 décembre 2023, avec des correctifs Android/Windows/macOS le 29 décembre 2023. | **Cibler LÖVE 11.5** sur toutes les plateformes. |
| LÖVE 12.0 | Toujours **non publiée** officiellement (builds de développement seulement). Apports annoncés : backend Metal (macOS 10.15+ / iOS 13+), module HTTPS, haute densité sous Windows, nouvelles API tactiles. | Envisagée le 01/12/2026 puis **écartée le 02/12/2026** : PC et Android restent en 11.5. Migration possible après sa sortie officielle (R03). |

### 1.1 Historique de la décision
- 01/12/2026 : l'application Android du téléphone de test s'est révélée être une préversion 12.0 ; le socle y a fonctionné (2340×1080, densité 2,75, x4, vue 585×270, 61 FPS). Passage à 12.0 décidé puis annulé.
- 02/12/2026 : APK officielle LÖVE 11.5 installée sur le téléphone ; PC déjà en 11.5. **Cible : 11.5.**
- 02/12/2026, rapport sous 11.5 (Adreno 618, 2340×1080) : mêmes dimensions qu'en 12.0 (850×392 unités, densité 2,75, x4, vue 585×270, 61 FPS), mais **zone sûre différente** : 11.5 signale une découpe à gauche (x=26 unités ≈ 72 px, soit 18 px logiques), alors que la préversion 12.0 renvoyait l'écran entier.
- 02/12/2026, suite des tests 11.5 : 10 doigts simultanés suivis ; en paysage inversé la zone sûre suit la caméra (après correctif : relecture sur `love.displayrotated` + vérification toutes les 0,5 s) ; l'écran ne passe jamais en portrait ; pause affichée au retour d'arrière-plan ; bouton prévu à 11 mm mesuré à 11 mm → estimation de densité Android (160 dpi × getDPIScale) validée sur cet appareil.
| Moteur Lua | LuaJIT 2.1 est inclus dans les builds macOS, Windows, iOS, Android et AppImage Linux depuis 11.4. | Écrire du Lua compatible 5.1 / LuaJIT. Utiliser `bit` pour le PRNG. |

## 2. Synthèse par plateforme

| Plateforme | Statut | Format de distribution | Outillage requis | Principales contraintes |
|---|---|---|---|---|
| Windows | ✅ | Exécutable « fusionné » (love.exe + .love) + DLL, zip ou installeur | Aucun outil spécial | Avertissement SmartScreen sans signature de code |
| Linux | ✅ / ⚠️ | AppImage (recommandé) ; .love pour les utilisateurs ayant LÖVE | appimagetool | Diversité des distributions ; tester au moins une distribution récente |
| macOS | ✅ / ⚠️ | love.app renommé + .love dans `Contents/Resources` | Un Mac pour signer ; compte Apple Developer pour la notarisation | Gatekeeper bloque les apps non notarisées ; arm64 natif depuis 11.4 |
| Android | ✅ / ⚠️ | APK (test) / AAB (Google Play) via le projet `love-android` | Android SDK + NDK, Gradle, JDK | Exigence Google Play des pages mémoire de 16 Ko (§5.3) ; niveau d'API cible |
| iOS | ⚠️ / ❌ | App compilée depuis les sources LÖVE (projet Xcode) | **Mac + Xcode obligatoires**, compte Apple Developer (payant), iPhone de test | Pas de JIT LuaJIT ; signature ; validation App Store ; OpenGL ES déprécié par Apple |

## 3. Bureau

### 3.1 Windows ✅
- Distribution : concaténer `love.exe` et `game.love` (« fused »), joindre les DLL et la licence LÖVE.
- Dossier de sauvegarde : `%APPDATA%\<identity>\` en mode fusionné.
- Points à tester : Windows 10 et 11, écrans à haute densité (mise à l'échelle 125/150 %), plein écran fenêtré.
- Signature de code : facultative ; sans elle, l'écran SmartScreen s'affiche au premier lancement. **Décision humaine** sur l'achat d'un certificat.

### 3.2 Linux ✅ / ⚠️
- AppImage officielle LÖVE 11.5 comme base.
- Dossier de sauvegarde : `$XDG_DATA_HOME/love/` ou `~/.local/share/love/` (ou `<identity>` en mode fusionné).
- Points à tester : une distribution récente (ex. Ubuntu LTS) ; Wayland et X11 ; pilotes graphiques libres.

### 3.3 macOS ✅ / ⚠️
- Prise en charge native d'Apple Silicon depuis LÖVE 11.4.
- Dossier de sauvegarde : `~/Library/Application Support/LOVE/` (ou `<identity>`).
- **Distribution publique** : sans notarisation Apple, Gatekeeper bloque l'ouverture. Il faut un Mac, un compte Apple Developer et une procédure de signature et de notarisation. ⚠️ Rendu OpenGL déprécié par Apple, mais toujours fonctionnel à ce jour.

## 4. Mobile — contraintes communes

| Sujet | Spécification |
|---|---|
| Orientation | Paysage uniquement. Android : `screenOrientation` dans `AndroidManifest.xml` (`sensorLandscape` proposé). iOS : `UISupportedInterfaceOrientations` dans `Info.plist`. Ne pas se fier uniquement aux dimensions de `conf.lua`. ⚠️ |
| Haute densité | `t.window.highdpi = true` (iOS : indispensable pour la pleine résolution). Gérer `love.window.getDPIScale()`. ⚠️ |
| Encoches / zones sûres | `love.window.getSafeArea()` (depuis 11.3) renvoie la zone non obstruée en unités adaptées au DPI. Depuis 11.3, la zone d'encoche est dessinable : c'est au jeu de respecter la zone sûre. |
| Cycle de vie | `love.focus`, `love.visible`, `love.lowmemory`, `love.quit` (non garanti sur mobile). Voir `MOBILE_CONTROLS.md` §8. |
| Bouton retour Android | Remonte comme la touche `escape` dans LÖVE ⚠️ (à confirmer sur appareil). Il doit ouvrir la pause, et non quitter le jeu. |
| Stockage | `love.filesystem` écrit dans le dossier privé de l'application. Pas de permission de stockage nécessaire. |
| Audio | Mise en pause à la mise en arrière-plan : un correctif de 11.5 indique qu'Android ne coupait pas toujours le son à la minimisation → gérer explicitement la pause audio dans `love.focus`/`love.visible`. |
| Performances | GPU mobiles variés ; JIT LuaJIT désactivé sur iOS (interpréteur seul) ⚠️ ; situation du JIT sur Android à vérifier. Prévoir un budget CPU sans compter sur le JIT. |

## 5. Android ✅ / ⚠️

### 5.1 Itération rapide sur un vrai smartphone (prototype)
1. Installer l'APK officielle « LÖVE for Android » 11.5 (GitHub releases, tag 11.5).
2. Construire `game.love` (zip du dossier du jeu, `main.lua` à la racine).
3. Le copier sur le téléphone (câble/MTP ou `adb push`) puis l'ouvrir avec LÖVE (lanceur « LÖVE Loader », apparu en 11.5).
4. Script prévu en Mission 01 : `tools/build_love` (+ variante `adb`).

Avantage : aucun SDK Android requis pour tester. Ce cycle est la base du « test rapide sur smartphone ».

**Constat** : vérifier la version affichée dans le rapport de l'écran de test (un avertissement apparaît si ce n'est pas 11.5). Historique : §1.1.

### 5.2 Paquet autonome
- Dépôt `love2d/love-android` : placer le jeu dans `app/src/embed/assets/` (ou le .love), puis `gradlew assembleEmbedNoRecordRelease` (APK) ou `gradlew bundleEmbedNoRecordRelease` (AAB pour Google Play).
- Variante « NoRecord » : pas de permission micro (le jeu n'en a pas besoin).
- Personnalisation : nom de paquet, nom de l'application, icônes, orientation, version.
- Outillage : Android SDK, NDK, JDK compatibles avec la branche `love-android` utilisée ⚠️.
- L'APK officielle ne contient que des binaires ARMv7 et ARM64 : les émulateurs Android x86 standard ne la font pas tourner. Il faut un appareil réel.

### 5.3 Exigence Google Play des pages mémoire de 16 Ko ❌ (à vérifier)
- Depuis le 1er novembre 2025, les nouvelles applications et les mises à jour soumises à Google Play qui ciblent Android 15+ (API 35) doivent prendre en charge les pages mémoire de 16 Ko sur les appareils 64 bits.
- La documentation Android mentionne aussi une date limite au 1er février 2027 pour les mises à jour d'applications. Le calendrier exact applicable sera vérifié au moment de la publication.
- LÖVE contient des bibliothèques natives (`.so`). Les binaires 11.5 datent de décembre 2023 : leur alignement 16 Ko **n'est pas garanti**.
- Action : vérifier avec l'APK Analyzer d'Android Studio ; si nécessaire, recompiler `love-android` avec un NDK r27+ et l'option d'alignement 16 Ko. **Risque R01.**
- Hors Google Play (APK installée à la main, autres boutiques), la contrainte de la boutique ne s'applique pas, mais l'exécution sur un appareil configuré en 16 Ko reste à vérifier.

### 5.4 Points à tester
Plusieurs tailles d'écran et ratios (16:9 à 20:9 et plus), encoche/perforation, navigation gestuelle vs boutons, appareil d'entrée de gamme (2–3 Go de RAM), retour depuis l'arrière-plan, rotation verrouillée.

## 6. iOS ⚠️ / ❌

### 6.1 Faisabilité technique
- LÖVE prend officiellement en charge iOS : le jeu se compile depuis les sources (`platform/xcode`) avec Xcode, en intégrant le `.love` au projet. C'est donc **techniquement possible**.
- Il n'existe **pas d'application LÖVE officielle sur l'App Store** permettant de lancer des .love : pas de boucle de test « sans compilation » comme sur Android.
- Exigences : **un Mac**, Xcode, un compte Apple Developer (payant, annuel) pour installer durablement sur un appareil et publier.
- Retours de la communauté : la compilation du projet Xcode peut casser avec une nouvelle version de Xcode, et certains développeurs ont rencontré des erreurs lors de l'envoi vers App Store Connect. Le pipeline est jugé fragile.
- iOS n'autorise pas le chargement de bibliothèques dynamiques tierces : toute extension native (ex. HTTPS pour les classements) doit être liée statiquement dans le projet Xcode.

### 6.2 Contraintes spécifiques
- JIT LuaJIT indisponible (interpréteur uniquement) : performances Lua à mesurer.
- Rendu OpenGL ES déprécié par Apple (LÖVE 12 ajoute Metal) : fonctionne aujourd'hui, risque à moyen terme (R03).
- Zones sûres : encoche / Dynamic Island + indicateur d'accueil en paysage → `getSafeArea()` indispensable.
- Geste système en bord d'écran : risque de conflit avec le joystick en bas à gauche (R08).
- Exigences App Store (confidentialité, captures, classification) : à étudier au moment de la publication.

### 6.3 Conclusion iOS
Faisable techniquement, **non vérifié** pour ce projet.

Situation matérielle (confirmée le 1er décembre 2026) : **un iMac est disponible, pas d'iPhone.**
- L'iMac permet : build et signature macOS, compilation du projet Xcode iOS, essais dans le **simulateur iOS**.
- Limites : le simulateur ne remplace pas un appareil (performances, tactile réel, zones sûres exactes) ; la version de Xcode installable dépend de la version de macOS que supporte l'iMac (à vérifier) ; publication App Store impossible sans compte Apple Developer.
- iOS ne bloque pas le développement : l'architecture reste neutre et les tests mobiles se font sur Android.

## 7. Configuration `conf.lua` envisagée (Mission 01) — voir `conf.lua` pour la configuration effective

```lua
function love.conf(t)
  t.identity = "laventurier"        -- dossier de sauvegarde (à valider)
  t.version = "11.5"
  t.window.title = "L'Aventurier"
  t.window.width, t.window.height = 1280, 720  -- bureau ; paysage
  t.window.resizable = true          -- bureau : tester toutes les tailles
  t.window.highdpi = true
  t.window.vsync = 1
  t.modules.physics = false          -- pas de Box2D
  t.modules.joystick = true          -- manette éventuelle (non prioritaire)
  t.modules.video = false
end
```
Configuration effective : voir `conf.lua` (Mission 01), qui ajoute le plein écran et la fenêtre non redimensionnable sur mobile, et désactive l'accéléromètre exposé comme manette.

## 8. Tests réels indispensables (plan)

| # | Test | Plateforme | Mission |
|---|---|---|---|
| T01 | Lancement du .love via LÖVE Loader, orientation paysage | Android | 01 |
| T02 | Valeurs `getSafeArea`, `getDPIScale`, résolution, sur 2+ appareils | Android (+ iOS si possible) | 01 |
| T03 | Multitouch : joystick + 2 boutons simultanés, 4 doigts | Android | 02 |
| T04 | Latence ressentie du joystick, zone morte | Android | 02 |
| T05 | Mise en arrière-plan / retour : pause, audio, sauvegarde | Android | 01 / 05 |
| T06 | Écriture/lecture de sauvegarde, interruption forcée pendant l'écriture | Toutes | 05 |
| T07 | 60 FPS sur appareil d'entrée de gamme, temple de taille max, lumière active | Android | 04 / 12 |
| T08 | Streaming OGG + fondus, effets simultanés | Android | 10 |
| T09 | Paquet AAB, vérification de l'alignement 16 Ko | Android | 12 |
| T10 | Compilation Xcode, exécution sur iPhone | iOS | 12 (ou dès que le matériel est disponible) |
| T11 | Exécutables fusionnés Windows / AppImage / app macOS | Bureau | 12 |
| T12 | Bouton retour Android → pause | Android | 02 |

## 9. Dépendances identifiées

| Dépendance | Nécessité | Moment |
|---|---|---|
| LÖVE 11.5 (bureau) | Obligatoire | Mission 01 |
| LÖVE for Android 11.5 (APK) | Obligatoire pour tester sur smartphone | Mission 01 |
| Android SDK/NDK/JDK + `love-android` | Paquet autonome et Google Play | Mission 12 (plus tôt si l'APK d'essai ne suffit pas) |
| Mac + Xcode + compte Apple | iOS et notarisation macOS | Mission 12, selon matériel |
| LuaJIT autonome (sans LÖVE) | Exécuter les tests Lua purs | Mission 03 (facultatif : les tests peuvent tourner dans LÖVE) |
| Aseprite ou équivalent | Production pixel art (choix du développeur) | Production artistique |

Aucune dépendance n'a été installée pendant la Mission 00.

## Sources

- LÖVE 11.5, dernière version (notes de version) : https://github.com/love2d/love/releases/latest
- Wiki LÖVE 12.0 (statut non publié, nouveautés) : https://www.love2d.org/wiki/12.0
- Wiki LÖVE 11.5 : https://www.love2d.org/wiki/11.5
- `love.window.getSafeArea` : https://love2d.org/wiki/love.window.getSafeArea
- `love.filesystem` (dossiers de sauvegarde) : https://love2d.org/wiki/love.filesystem
- Projet love-android : https://github.com/love2d/love-android
- APKTool / ABI de l'APK : https://www.love2d.org/wiki/Game_Distribution/APKTool
- Pages mémoire 16 Ko (Android) : https://developer.android.com/guide/practices/page-sizes
- Annonce Google Play 16 Ko (mai 2025) : https://android-developers.googleblog.com/2025/05/prepare-play-apps-for-devices-with-16kb-page-size.html
- Readme iOS de LÖVE 11.5 : https://sources.debian.org/src/love/11.5-3/readme-iOS.rtf
- Forum LÖVE, envoi vers App Store Connect : https://love2d.org/forums/viewtopic.php?p=250107
- Forum LÖVE, liaison lua-https sur iOS : https://www.love2d.org/forums/viewtopic.php?p=261933

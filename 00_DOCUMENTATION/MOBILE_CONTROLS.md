# MOBILE_CONTROLS — Commandes tactiles et ergonomie
## L'AVENTURIER

Version : 0.1 (Mission 00). La jouabilité mobile est une priorité, pas une adaptation.
Les valeurs numériques sont des **points de départ à régler sur appareil réel**.

---

## 1. Disposition (paysage)

```
┌──────────────────────────────────────────────────────────────┐
│ [♥♥♥]  [◆ 120]            [⏱ 01:24]               [❚❚]      │  ← HUD haut, dans la zone sûre
│                                                              │
│                                                              │
│                        ZONE DE JEU                           │
│                                                              │
│                                                   (2)  (3)   │
│    ╭───────╮                                   (1)           │
│    │   ●   │  joystick                              [ E ]    │  ← bouton contextuel, le plus gros
│    ╰───────╯                                                 │
└──────────────────────────────────────────────────────────────┘
   bas gauche : déplacement             bas droite : accessoires 1-3 + interaction
```

- Le **bouton contextuel** est le plus grand et le plus proche du pouce droit au repos.
- Les trois **boutons d'accessoires** sont disposés en arc autour de lui, permanents et grisés quand ils sont indisponibles (charge épuisée, recharge), avec un compteur de charges.
  **20/12/2026 (après un test sur téléphone, demande du développeur)** : sur l'écran tactile, il ne reste que **l'antidote**, en diagonale au-dessus du bouton contextuel (`data/input.lua`, `touch_items`). Le sablier et la torche restent au clavier et à la manette ; le compteur du sablier n'est plus affiché sur l'écran tactile.
- Le **bouton pause** est en haut à droite, dans la zone sûre, assez petit pour ne pas être touché par accident. (20/12/2026 : dans le coin, la mini-carte juste en dessous ; sur la carte du monde, il remplace le bouton « Titre » (devenu « Accueil », bouton de pierre orange comme au menu principal, le 22/12/2026), qui n'est plus affiché sur l'écran tactile.) (21/12/2026 : le rond est remplacé par un bouton « PAUSE » en gélule, image du développeur `assets/gfx/pause_button.png`, moins haut que l'ancien rond (`pause_mm` = 6,5 mm, réduit à la demande du développeur ; le rond faisait 9 mm) et 2,2 fois plus large (`pause_aspect`), translucide, plus opaque et un peu enfoncé quand on appuie ; toute la gélule répond au doigt, la mini-carte reste juste en dessous.)
- **Affichage tête haute réduit sur les petits écrans (20/12/2026)** : portrait, vies, pattes, or, clés, chrono, mini-carte, bulles, bandeau et fiche de la carte du monde sont réduits d'après la hauteur physique de l'écran (`display.ui_scale()` : 1 à partir de 115 mm de haut, jusqu'à 0,55 sur un téléphone en paysage). Les commandes tactiles gardent leur taille en mm (doigt).
- **Manette en chrome bleuté, sans cercle de fond (20/12/2026, remplace la patte ci-dessous)** : le joystick n'est plus dessiné que par sa manette, un bouton chrome bleuté (image du développeur, `assets/gfx/stick_chrome.png`, `_sources/ui/make_dpad.py`) qui suit le pouce ; le grand cercle qui marquait la course n'est plus affiché (la course est la même).
- **Pleine vitesse dès qu'on bouge (20/12/2026)** : le joystick ne dose plus la vitesse ; hors de la zone morte (15 % du rayon), le héros va à pleine vitesse dans la direction poussée (`data/input.lua`, `full_speed`). La patte suit le doigt. Héros à 96 px/s (6 cases/s) avec un démarrage quasi immédiat (accélération 1800 px/s²).
- **Manette « patte de chat » (20/12/2026, remplace la croix ci-dessous)** : le joystick est un cercle de fond translucide (18 % au repos, 35 % sous le doigt) avec, comme manette qui suit le pouce, un bouton rond à patte de chat (`assets/gfx/stick_knob.png`, `_sources/ui/make_dpad.py`), à 60 % au repos et 92 % sous le doigt. La croix reste en repli si l'image manque.
- **Croix directionnelle rétro (20/12/2026)** : le joystick est dessiné comme une croix en plastique fumé (image du développeur, `assets/gfx/dpad.png`, `_sources/ui/make_dpad.py`), translucide au repos (42 %), plus nette sous le doigt (72 %), légèrement enfoncée vers la direction poussée, avec un reflet doré sur la flèche. Le fonctionnement ne change pas (joystick flottant, zone morte, aimantation des axes).
- **Bouton d'antidote au flacon vert (20/12/2026)** : médaillon fumé au flacon vert (image du développeur, `assets/gfx/antidote_button.png`, `_sources/ui/make_dpad.py`), 9,5 mm de diamètre (le bouton d'action : 14 mm), 60 % au repos, plein et un peu enfoncé sous le doigt, très pâle (28 %) sans charge ; la pastille du nombre de charges reste.
- **Bouton d'action à empreinte de chat (20/12/2026)** : bouton en plastique fumé à empreinte dorée (image du développeur, `assets/gfx/action_button.png`, même script `_sources/ui/make_dpad.py`), translucide au repos (60 %), plein et un peu enfoncé sous le doigt avec un reflet doré.
- **Bulles de BD : infos principales seulement, en haut (20/12/2026, remplace le placement en bas ci-dessous)** : sur l'écran tactile, le héros ne dit que les messages marqués importants (`hud:message(texte, true)` : effondrement, entrée bouchée, idole conservée, temps écoulé, avertissement de l'artefact, poison, porte sans clé, clé et sorties, passages secrets, salle au trésor, fragments, équipements, temple déjà réussi) ; les autres (pièges, monstres, leviers, clés ramassées, pièces…) ne s'affichent plus. La bulle est en haut, à l'endroit (queue vers le bas), par-dessus le compteur de pièces. Portrait, cadres et mini-carte prennent une échelle libre sur petit écran (le minimum ×2 les gardait trop grands sur téléphone).
- **Bulles de BD en bas au centre (20/12/2026)** : sur l'écran tactile, les paroles du héros ne sont plus au-dessus de lui (elles cachaient le labyrinthe) mais en bas au centre, entre le joystick et les boutons, retournées (queue vers le haut, vers le héros toujours au centre de l'écran), un peu plus petites (police × 0,78), apparition et disparition en fondu. Au clavier, la bulle reste au-dessus du héros.
- **Écran de score sur téléphone (20/12/2026)** : le cadre du tableau prend la plus grande taille qui tient (il tombait à ×0,5 sur un écran de ~390 unités de haut), titre et « Par la sortie » plus petits pour lui laisser la place, marges des cases proportionnelles à la case (en mm, elles écrasaient le texte) : texte environ deux fois plus grand.
- **Infos de développement** (FPS, mémoire, panneau « Entrée / Vitesse / Doigts captés », bouton « Débogage » du menu pause, geste à 3 doigts) : coupées pour le jeu (`data/game.lua`, `dev_tools = false`), même si un ancien réglage les avait mémorisées. F3 au clavier les affiche encore.
- Option de réglage : inverser les côtés (gaucher) **[À DÉCIDER]**, taille et opacité des commandes.

## 2. Unités et tailles

- Toutes les tailles d'interface sont exprimées en **unités physiques** (mm), converties en pixels via la densité de l'écran : `px = mm × dpi / 25,4`.
- Densité : à partir de `love.window.getDPIScale()` (facteur relatif à ~160 dpi sur Android, à confirmer sur appareil) ; une **table de correction** sera établie en Mission 01 à partir des mesures (test T02).
- Tailles de départ :

| Élément | Taille proposée |
|---|---|
| Zone d'activation du joystick | Quart inférieur gauche de l'écran (zone sûre) |
| Rayon du joystick (déplacement max du pouce) | 16 mm depuis le 06/12/2026 (11 mm avant) : plus de course pour doser la vitesse |
| Bouton contextuel | Ø 14 mm |
| Boutons d'accessoires | Ø 11 mm (≥ 9 mm, minimum recommandé pour une cible tactile) |
| Espacement entre boutons | ≥ 2 mm |
| Marge par rapport au bord de la zone sûre | 4 mm |

- L'interface est **dessinée en pixel art**, mais à son **propre facteur d'échelle entier**, indépendant de celui du monde (voir `ART_DIRECTION.md` §4).

## 3. Joystick analogique virtuel

### 3.1 Type : joystick dynamique (flottant) [PROPOSÉ]
- Le centre du joystick apparaît **là où le pouce se pose** dans la zone d'activation (quart inférieur gauche).
- Au repos : affichage discret de la position par défaut (affordance).
- Avantage : tolère les mains de tailles différentes et les poses imprécises.
- Option alternative : joystick fixe (réglage) **[À DÉCIDER]**.

### 3.2 Calcul de l'entrée
```
d      = position_doigt - centre
dist   = |d|
si dist < zone_morte (8 % du rayon depuis le 06/12/2026) → entrée = (0, 0)
sinon :
  amplitude = clamp((dist - zone_morte) / (rayon - zone_morte), 0, 1)   -- zone morte radiale remise à l'échelle
  direction = d / dist
  entrée    = direction × amplitude                                    -- norme ≤ 1, donc diagonales normalisées
```
- **Suivi du centre** : si le doigt dépasse le rayon de plus de X %, le centre glisse pour suivre le doigt (le joueur ne « perd » jamais le joystick).
- Courbe de réponse : **linéaire** (vitesse proportionnelle à la poussée, de la marche lente au bord du joystick à la vitesse maximale). Réglage `curve` dans `data/input.lua` (1 = linéaire ; 1,5 = plus de finesse pour la marche lente).
- **Accrochage aux 8 directions** : non par défaut (déplacement libre), mais un léger « magnétisme » vers les axes (±6°) peut aider dans les couloirs de largeur 1. À tester.

### 3.3 Du joystick au mouvement
Le joystick produit `move_x, move_y ∈ [-1, 1]` avec une norme ≤ 1. Le joueur (`game/player.lua`) applique :
- vitesse cible = entrée × vitesse max ;
- accélération / décélération progressives vers la vitesse cible (valeurs dans `data/player.lua`) ;
- direction du regard / de l'animation = l'une des **8 directions** déduite de l'angle de l'entrée (secteurs de 45°), avec hystérésis pour éviter le scintillement à la frontière.

Le clavier produit le même vecteur : `(droite - gauche, bas - haut)`, normalisé.

## 4. Multitouch

### 4.1 Règle fondamentale
Chaque contrôle tactile **capture un identifiant tactile** (`id` de `love.touchpressed`) et ne réagit qu'à lui jusqu'à `love.touchreleased` de ce même identifiant.

### 4.2 Routeur tactile (`input/touch_router.lua`)
```
touchpressed(id, x, y):
  pour chaque contrôle par ordre de priorité (boutons, puis joystick, puis zone de jeu) :
    si contrôle.libre et contrôle.contient(x, y) :
      contrôle.capturer(id) ; propriétaire[id] = contrôle ; stop
touchmoved(id, x, y):     propriétaire[id]:déplacer(x, y)  (si existe)
touchreleased(id, x, y):  propriétaire[id]:relâcher() ; propriétaire[id] = nil
```
- Les identifiants sont des valeurs opaques (userdata légères) : servent uniquement de clés de table.
- Un doigt qui glisse hors d'un bouton : le bouton reste capturé, mais n'est « pressé » que si le doigt est dans son rayon élargi (+25 %).
- Un doigt qui commence hors de toute zone est ignoré (pas de « vol » de contrôle).
- **Robustesse** : lors d'une perte de focus, toutes les captures sont libérées (sur certains systèmes, un `touchreleased` peut manquer). Vérification de sécurité : chaque image, croiser avec `love.touch.getTouches()` et libérer les identifiants disparus.

### 4.3 Souris et tactile
- Sur mobile, LÖVE émet aussi des événements souris émulés : les ignorer quand `istouch == true`.
- Sur bureau, un **mode « souris = tactile »** (debug) permet de tester le joystick et les boutons à la souris (un seul point).

### 4.4 Boutons tactiles
- Déclenchement : à l'appui pour les accessoires et l'interaction (réactivité), pas au relâchement.
- Rétroaction : enfoncement visuel immédiat (le même jour d'image), son discret ; vibration courte facultative (`love.system.vibrate`) **[À DÉCIDER, à tester : prise en charge par plateforme]**.
- Les actions sont exposées comme `pressed` (front montant), `down` et `released` dans `input/actions.lua`.

## 5. Bouton contextuel et assistance de proximité

- Une seule action « interagir ». L'icône du bouton change selon la cible : main (levier), clé, coffre, loupe (mur suspect), artefact.
- Sans cible : bouton grisé, appui sans effet (pas de son d'erreur agressif).
- **Assistance de proximité** (`game/interaction.lua`) :
  - rayon de détection ≈ 1,25 tuile autour du joueur ;
  - priorité à la cible dans la direction du regard ;
  - hystérésis : la cible courante reste sélectionnée tant qu'elle est dans un rayon légèrement plus grand ;
  - surbrillance de la cible dans le monde (contour clignotant doux) ;
  - éventuel « aimant » : un appui alors que la cible est à portée lance l'interaction sans déplacement précis.
- **Mise en garde** : l'interaction ne doit jamais déclencher la prise de l'artefact par accident. La cible artefact nécessite d'être dans la salle et face au piédestal (voir `GAME_RULES.md` D13).

## 6. Résolutions, densités, zones sûres

- Rendu du monde : facteur d'échelle entier et vue logique variable (`ART_DIRECTION.md` §4).
- Interface : placée **relativement aux bords de la zone sûre** (`love.window.getSafeArea()`), recalculée sur `love.resize`.
- En paysage sur iPhone, la zone sûre exclut l'encoche (côté gauche ou droit) et l'indicateur d'accueil (bas) : le joystick et les boutons doivent rester au-dessus de l'indicateur.
- Sur Android avec navigation gestuelle, les bords gauche/droite servent au geste « retour » : laisser une marge horizontale de quelques millimètres pour le joystick et vérifier qu'un glissement depuis le bord ne déclenche pas le retour système en pleine partie (R08).
- Tablettes : mêmes tailles physiques (les commandes ne grossissent pas proportionnellement à l'écran).

## 7. Clavier (bureau)

| Action | Touches |
|---|---|
| Déplacement | Z Q S D, flèches (et W A S D en option : clavier QWERTY) |
| Interagir | O (E jusqu'au 24/12/2026) |
| Sablier | Espace, 1 |
| Torche | 2 |
| Antidote | P (3 jusqu'au 24/12/2026 ; 3 du pavé numérique gardé) |
| Pause | Échap |

- Utiliser les **scancodes** (`love.keypressed(key, scancode)`) pour les déplacements : ZQSD sur AZERTY correspond aux mêmes touches physiques que WASD sur QWERTY. Ainsi, un seul jeu de touches physiques fonctionne pour les deux dispositions ; les flèches restent disponibles dans tous les cas.
- Manette : non requise ; l'architecture `actions` le permet plus tard.

## 8. Cycle de vie de l'application mobile

| Événement LÖVE | Réaction |
|---|---|
| `love.focus(false)` / `love.visible(false)` | Pause automatique du run, pause audio, libération des captures tactiles, **sauvegarde de suspension** (`SAVE_SYSTEM.md` §6). |
| `love.focus(true)` / `love.visible(true)` | Rester en pause (le joueur reprend volontairement), reprise audio de l'ambiance de pause. |
| `love.lowmemory()` | Libérer les caches non essentiels (chunks hors écran, sons non utilisés) ; `collectgarbage()`. |
| `love.quit()` | Sauvegarde si possible ; **ne pas compter dessus** sur mobile (le système peut tuer l'application sans prévenir). |
| Bouton retour Android (`escape`) | En jeu : ouvre la pause. Dans la pause : reprend. Au menu principal : demande confirmation pour quitter. |
| Retour après longue absence | `dt` borné, aucune avancée du chrono pendant l'absence. |
| Saut de temps entre deux images > 1 s | **Repli de sécurité** (Mission 01) : si aucune reprise n'a été signalée par `focus`/`visible`, interruption déduite, pause ouverte, captures tactiles libérées. Vérifié le 02/12/2026 sur Android 11.5 : `focus(false)` arrive au départ, la boucle est bloquée pendant l'absence, `focus(true)` arrive au retour. |

Le chrono d'évasion est **figé** pendant la pause et l'arrière-plan.

## 9. Performances mobiles (lignes directrices)

- Objectif 60 FPS ; budget indicatif : update ≤ 4 ms, draw ≤ 6 ms sur appareil d'entrée de gamme **[à mesurer]**.
- VSync activée ; les écrans 90/120 Hz restent gérés par le pas fixe.
- Limiter les canvas plein écran (lumière à la résolution logique, pas à la résolution native).
- Mesurer la batterie et la chauffe sur une session de 20 minutes (test en Mission 12).

## 10. Tests sur appareil (checklist Mission 02)

- [ ] Joystick + interaction + accessoire simultanés (3 doigts) sans perte de contrôle.
- [ ] Relâcher le joystick hors de sa zone arrête bien le personnage.
- [ ] Aucun déclenchement involontaire en tenant le téléphone (paumes sur les bords).
- [ ] Glissement de bord système vs joystick (Android gestuel, iPhone).
- [ ] Lisibilité des icônes à bout de bras sur un écran de 6 pouces.
- [ ] Ressenti de l'accélération (ni « savonnette », ni rigide) et des virages.
- [ ] Coins de murs : le glissement d'angle évite les blocages.
- [ ] Retour Android → pause.
- [ ] Mise en arrière-plan pendant un appui maintenu → aucune touche « collée » au retour.

## 11. Manette (16/12/2026)

Toute manette reconnue par le système (USB sur PC, Bluetooth sur PC, Android et iPhone) : LÖVE la présente comme « gamepad » avec des noms de boutons standard. Code : `src/input/gamepad.lua` (actions), `src/ui/menu_nav.lua` (menus), `src/scenes/pad_options.lua` (écran d'options).

| Commande | Par défaut | Réglable |
|---|---|---|
| Déplacement | stick gauche (zone morte 25 %) ou croix | non |
| Action (prendre, ouvrir, entrer dans un temple) | A | oui |
| Sablier / Torche / Antidote | X / Y / B | oui |
| Pause | Start | oui |

- **Options manette** (écran titre) : choisir une action, puis appuyer sur le bouton voulu ; si le bouton servait déjà, les deux actions échangent leurs boutons. Les gâchettes LT/RT comptent comme des boutons. La croix n'est pas attribuable. « Par défaut » remet les boutons d'origine. Enregistré dans les réglages (`pad_bindings`).
- **Menus** (titre, pause, résultats, options) : croix ou stick pour choisir (le bouton choisi est encadré de lumière), A pour valider, B ou Select pour revenir (dans la pause, B et Start la referment). Au clavier : flèches, Entrée ou Espace, Retour arrière.
- Les commandes tactiles restent affichées ; manette, clavier et tactile s'additionnent.

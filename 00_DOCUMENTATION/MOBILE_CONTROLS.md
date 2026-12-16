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
- Le **bouton pause** est en haut à droite, dans la zone sûre, assez petit pour ne pas être touché par accident.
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
| Interagir | E |
| Sablier | Espace, 1 |
| Torche | 2 |
| Antidote | 3 |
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

# ART_DIRECTION — Direction artistique
## L'AVENTURIER

Version : 0.1 (Mission 00). Statut : proposition ; les valeurs techniques (taille de tuile, résolution logique) sont à valider avant la Mission 04.

---

## 1. Intention

Pixel art rétro **16 bits**, détaillé et chaleureux, **vue de dessus permanente**. Ambiance d'aventure archéologique : pierre ancienne mangée par la mousse, lumière vacillante des torches, poussière en suspension, éclats d'or dans la pénombre. L'évasion fait basculer la palette vers des teintes plus chaudes et plus contrastées (alarme, poussière, éboulis).

Interdits : rendu 3D, style réaliste, pixels de tailles mélangées, filtrage lissé, grandes illustrations fixes servant de niveaux.

**Décision du 03/12/2026 : vue de dessus en 3/4** (dessus + face avant des murs, à la manière des jeux d'aventure 16 bits). La vue isométrique a été envisagée puis écartée : elle masque une partie du labyrinthe derrière les murs et met les couloirs en diagonale à l'écran, ce qui nuit à la lisibilité et à la précision au pouce.

**Biome de départ : jungle** (décision D18).

**Style « jungle en ruines » (orientation validée le 03/12/2026, d'après des images de référence fournies par le développeur — tuiles originales, aucune reprise des images de référence)** :
- les « murs » du labyrinthe sont une **jungle impénétrable** vue de dessus : grands arbres ronds en quinconce (canopée olive, reflets jaune-vert en haut à gauche, ombres vert très sombre), sous-bois sombre entre eux ;
- la **lisière** (face avant, côté sud) montre les troncs et les racines dans l'ombre de la canopée ; par tronçons, elle laisse place à des **murets de ruine** en pierre grise ;
- le **sol** est de l'herbe sombre avec de rares taches de mousse, quelques dalles anciennes usées qui affleurent, des fleurs (dont des fleurs luminescentes) ;
- les **torches** sont posées sur des piliers de pierre grise ; la lumière forme des **halos doux à paliers tramés**, chauds et légèrement verdâtres.

Règle de lisibilité (constatée en Mission 04) : la masse de la jungle doit contraster avec le sol praticable ; les détails du sol restent discrets et peu contrastés pour ne pas être confondus avec des objets ou des dangers.

## 2. Spécifications techniques

| Paramètre | Proposition | Justification |
|---|---|---|
| Taille de tuile | **16×16 px** | Standard 16 bits, bon compromis entre détail et lisibilité sur smartphone. |
| Personnage | Sprite **16×24 px** environ (dépasse d'une demi-tuile vers le haut) | Silhouette lisible ; boîte de collision réduite aux pieds. |
| Créatures | 16×16 (araignée, scorpion) ; serpent 16×16 à 32×16 | Lisibles à distance. |
| Filtrage | `nearest` partout | Pixels nets. |
| Échelle | **Entière uniquement** pour le monde | Pas de pixels de tailles irrégulières. |
| Sous-pixels | Positions des sprites arrondies au pixel logique au rendu ; caméra arrondie | Évite le scintillement (« jitter »). |
| Format des sources | PNG indexé ou RVBA ; sources éditables (.aseprite) hors du paquet | — |
| Atlas | Un atlas par biome + un atlas « commun » (personnage, objets, interface) | Limite les changements de texture. |

## 3. Palette

- Palette maîtrisée par biome (ex. 32 à 48 couleurs), avec une **rampe commune** pour le personnage, l'or et l'interface afin que ces éléments restent reconnaissables partout.
- Contraste fort entre :
  - **sol praticable** (valeurs moyennes, texture discrète) ;
  - **murs** (plus sombres, arête supérieure claire pour la lecture du relief en vue de dessus) ;
  - **dangers** (accents saturés : rouge/orangé pour les pièges, violet/vert acide pour le poison).
- Les informations critiques ne reposent jamais uniquement sur la couleur (forme, animation, son).
- Biomes proposés **[À DÉCIDER : nombre au lancement, D18]** :

| Biome | Dominantes | Éléments propres |
|---|---|---|
| Temple de jungle | Verts mousse, pierre ocre, lumière dorée | Racines, lianes, eau stagnante, fleurs |
| Tombeau | Gris-bleu, sable, bleu nuit | Sarcophages, hiéroglyphes inventés, sable qui coule |
| Cité perdue | Terre cuite, turquoise, or | Statues érodées, canaux, mosaïques |

Les motifs décoratifs sont **inventés** : pas de copie de symboles culturels sacrés identifiables, pas de reprise d'éléments d'œuvres existantes.

## 4. Résolution logique et mise à l'échelle

### 4.1 Méthode proposée : « échelle entière, vue variable »
```
échelle        = max(1, floor(hauteur_écran_px / 240))
vue_logique_h  = hauteur_écran_px / échelle      -- entre 240 et ~300 px selon l'appareil
vue_logique_w  = largeur_écran_px / échelle
```
Exemples :

| Écran (paysage) | Échelle | Vue logique | Tuiles visibles (≈) |
|---|---|---|---|
| 1280×720 | 3 | 427×240 | 26,7 × 15 |
| 1920×1080 | 4 | 480×270 | 30 × 16,9 |
| 2400×1080 (20:9) | 4 | 600×270 | 37,5 × 16,9 |
| 2532×1170 (iPhone) | 4 | 633×292 | 39,6 × 18,3 |
| 2560×1440 | 6 | 427×240 | 26,7 × 15 |

- Avantages : pixels parfaitement nets, aucune bande noire, utilisation de tout l'écran (y compris les ratios très allongés).
- Inconvénient : le champ de vision varie légèrement d'un appareil à l'autre. Acceptable pour un jeu solo, mais à prendre en compte si des classements mondiaux voient le jour (R14). Une **limite de champ de vision** (largeur logique max, ex. 640 px) peut borner l'avantage des écrans très larges.
- Le monde est dessiné dans un canvas à la taille de la vue logique, puis agrandi d'un facteur entier ; l'interface est dessinée **par-dessus, à la résolution native**, avec son propre facteur entier calculé à partir des tailles physiques (`MOBILE_CONTROLS.md` §2).

### 4.2 Lisibilité smartphone
- Le personnage doit occuper au moins ~4 mm à l'écran sur un téléphone de 6 pouces : avec une tuile de 16 px et une échelle de 4 sur un écran à ~400 dpi, 16 × 4 = 64 px ≈ 4 mm. Seuil à vérifier sur appareil (T02).
- Si la lisibilité est insuffisante : réduire la hauteur logique cible (ex. 216 px) plutôt que d'agrandir les sprites.

## 5. Tilesets modulaires

- Tuiles de **sol**, **mur** (vue de dessus avec face avant visible sur une demi-tuile, style 16 bits), **transitions** (sol/eau, sol/mousse, sol/sable).
- **Autotiling** à 4 bits (voisins orthogonaux) pour les murs au départ ; 8 bits (« blob », 47 tuiles) si nécessaire pour les angles. La règle est calculée au rendu (`render/tilemap.lua`) à partir de la grille logique.
- **Variantes** aléatoires déterministes (fissures, mousse, débris) choisies par hachage de la position de la case : elles ne coûtent rien en sauvegarde.
- Couches : sol → décor bas → entités (triées en Y) → décor haut (arches, feuillage au-dessus du joueur) → lumière → interface.
- Les objets interactifs (leviers, coffres, portes, plaques) sont des sprites séparés, jamais intégrés dans le tileset du sol.

## 5 bis. Décor d'ossements (03/12/2026)

Illustrations fournies par le développeur (tas d'os, tas de crânes), converties en pixel art 16 bits (26×19 et 22×18 px, palette fixe os/roche/feuillage, traits sombres gardés, contour) par `_sources/decor/make_bone_decor.py`. Posées au sol sans collision dans environ 40 % des salles et 80 % des salles secrètes (jamais dans l'entrée, la salle du trésor, ni sur un objet), selon la seed du temple : même place à chaque visite. Réglages : `bones` dans `data/tilesets/jungle.lua`.

## 5 ter. Herse de pics et dalle de pression (03/12/2026)

Modèles du développeur en perspective isométrique (057-…, 058-…), illisibles une fois réduits dans une case de 16 px : tuiles **redessinées** en vue 3/4 par `_sources/traps/make_trap_tiles.py`, avec leurs couleurs et leurs détails (pierre cuivrée en blocs, rivets, pics coniques, dalle dorée gravée). Planche `assets/gfx/traps_jungle.png`, 5 images de 16×24 px : pics levés (5 pics en quinconce qui dépassent de la case), à moitié (transition 0,12 s), rentrés, dalle relevée, dalle enfoncée.

## 5 quater. Portraits du chat (03/12/2026)

7 rendus du développeur (tire la langue, rit, neutre, surpris, fâché, implore, se cache le visage) convertis en pixel art 48×48 par `_sources/portraits/make_portraits.py`, en gardant les traits fins (contours, pupilles, yeux fermés, langue, nez). Affichés en haut à gauche dans un cadre de pierre cuivrée à coins dorés (agrandi par multiple entier, environ 14 mm). Correspondance vies → expression et réactions : `portraits` dans `data/dangers.lua`.

## 5 quinquies. Artefacts (03/12/2026)

Premier artefact : **statue d'ange dorée** (pixel art du développeur, 42×65), pour le monde de la jungle. Affichée à sa taille d'origine au centre de la salle du trésor (environ deux fois la hauteur du chat), avec un halo doré qui pulse et des éclats de lumière. Une réduction à 40 px a été essayée : l'ange n'était plus reconnaissable. À terme, un artefact par monde (`artifact` dans le fichier du tileset). Ramassage et évasion : Mission 08.

**07/12/2026 : l'artefact de la jungle devient une paire de chaussettes en or massif** (planche du développeur, 20 vues ; on garde la vue de trois-quarts, la plus lisible, réduite à 36×33 px (la taille du chat) par `_sources/artifacts/make_artifacts.py`). Elles flottent doucement au-dessus de leur ombre (`float = true` dans `artifact`), avec le même halo et les mêmes éclats. Elles apparaissent aussi sur l'écran de résultat. La statue d'ange reste dans le projet.

**16/12/2026 : un artefact par temple** (`data/artifacts.lua`), dans l'ordre de visite : chaussettes en or massif (1er labyrinthe visité), **short en or massif** (2e ; planche du développeur, 2e vue de la 1re rangée réduite ×0,2 → 44×32 px, flotte comme les chaussettes). Au-delà de la liste, on repart du début.

## 5 sexies. Coffre animé (04/12/2026)

Coffre en bois de 16 px fourni par le développeur (`assets/gfx/chest_wooden.png`, 10 colonnes × 2 rangées), utilisé tel quel : reflet qui passe toutes les 3,5 s sur le coffre fermé, couvercle qui se soulève en 4 images (12 images/s) à l'ouverture, puis coffre ouvert. Réglages : `chest_anim` dans `data/tilesets/jungle.lua`.

## 5 septies. Éléments de décor (04/12/2026)

Planche de 25 objets du développeur (5×5) découpée et convertie en pixel art 16 bits par `_sources/props/make_props.py` : hauteur visée par objet (12 à 28 px), traits sombres gardés, palette commune de 28 tons (+ feuillage et tissus), feuillage prioritaire dans la réduction, contour sombre. Planche `assets/gfx/props_jungle.png` ; positions générées dans `data/props_layout.lua`.

Placement (`data/props.lua`) : 1 à 3 objets par salle (selon la taille), choisis d'après la seed du temple et le numéro de salle, donc identiques à chaque visite. Au sol, sur le bord de la salle, jamais devant une ouverture ni collés entre eux ; les objets « mur » (foyer, portes, fenêtre condamnée) contre le mur du haut. Aucune collision. Les lanternes, foyers et lampadaires éclairent leur entourage avec un léger vacillement. Rien dans les salles au trésor.

## 5 octies. Cascade animée (04/12/2026)

Scène du développeur vue de côté (404×640, 5 images, 0,21 s par image). On garde le cœur de l'image (bouche de grotte, cascade, écume), réduit à 48×81 px avec une palette commune de 20 tons pour les 5 images, voûte arrondie et contour sombre (`_sources/waterfall/make_waterfall.py`). Une cascade par temple quand une salle s'y prête (environ un temple sur deux : salle d'au moins 6 cases de large, mur du haut plein sur 5 cases), choisie d'après la seed : elle semble jaillir de la jungle, l'écume au pied du mur. Accord avec la forêt (04/12/2026) : les roches bleu nuit de la grotte prennent les tons de pierre moussue du décor, et un encadrement de rochers moussus entoure la voûte et le bassin (image finale 66×96). Reflet bleuté qui ondule. Décor sans collision. Réglages : `waterfall` dans `data/tilesets/jungle.lua`.

## 5 nonies. Compteur d'or (04/12/2026)

Pile de pièces du développeur convertie en pixel art 34×29 (palette dorée, traits sombres, contour) par `_sources/items/make_gold_icon.py`, dans un cadre de pierre cuivrée à coins dorés identique à celui du portrait (même agrandissement). En haut à gauche, contre le bloc du chat (portrait, vies, pattes) depuis le 06/12/2026 ; le haut-centre reste au chrono : cadre, compteur « trouvées / total » en grands chiffres (vert quand le trésor est complet), clés anciennes à droite.

## 5 decies. Serpent animé (06/12/2026)

Planche du développeur (6 rangées : repos, deux ondulations, demi-tour, enroulement, morsure, sommeil) découpée et convertie en pixel art à une échelle commune (×0,165 : ~22 px enroulé, ~38 px en mouvement) par `_sources/creatures/make_snake.py` : contours sombres et blanc des yeux gardés, palette de 12 tons, contour. Planche `assets/gfx/snake_jungle.png` (cases 43×29, une rangée par animation), positions dans `data/creatures/snake_layout.lua`. Animation par état dans `data/creatures/snake.lua` : sommeil (2 i/s), éveil = morsure (8 i/s, une fois), charge = ondulation (16 i/s), repos = enroulement (5 i/s, une fois). Retourné quand il regarde à gauche ; petits « z » bleus dessinés par le jeu.

## 5 undecies. Coffre au trésor (06/12/2026)

Remplace le coffre en bois. Planche du développeur (4×4 : ouverture, ouvert, fermeture, fermé) convertie en pixel art à une échelle commune (~22×19 px, palette de 10 tons, traits sombres, contour) par `_sources/items/make_chest.py`, en une rangée de 16 images, pied aligné en bas. Fermé : reflets toutes les 3,5 s (images 13 à 16) ; ouverture : images 1 à 6 à 14 i/s, puis ouvert (image 6). Posé au pied de sa case, centré (il dépasse un peu la case). Réglages : `chest_anim` dans `data/tilesets/jungle.lua`.

## 5 duodecies. Piège à loup (06/12/2026)

Planche du développeur (3×4 : ouvert et fermeture, claquement et fermé, réouverture) convertie en pixel art à une échelle commune (~21×16 px, palette de 9 tons, traits sombres, contour ; traits d'impact gris retirés car illisibles à cette taille) par `_sources/traps/make_bear_trap.py`, 12 images en une rangée. Images : 1 ouvert, 2–5 claquement, 6–8 fermé, 9–12 réouverture. Posé au pied de sa case, centré, trié en profondeur.

## 5 terdecies. Gouffre et pont de corde (06/12/2026)

Pont : planche du développeur (3×4 : repos, le pont tangue, il se stabilise) convertie en pixel art à une échelle commune (×0,19 : planches ≈ 32 px, soit 2 cases de passage ; images de 67×54 px, palette de 14 tons, traits sombres, contour) par `_sources/bridge/make_bridge.py`. Fond gris de la planche retiré ; traits de mouvement et d'impact retirés (illisibles à cette taille). Cadrage fixe autour du bois : les images ne sautent pas. Images : 1 repos, 2–8 tangue (en boucle, 10 i/s, le chat s'enfonce d'1 px sur 3 images), 9–12 se stabilise, puis repos. Le pont tangue aussi quand une créature passe dessus.
Vide : tuiles de 16 px dessinées par code (`_sources/bridge/make_chasm.py`) : rangée du haut = paroi rocheuse du bord opposé (herbe qui retombe, strates, racines) qui plonge dans le noir ; rangée du bas = vide avec le rebord de terre côté joueur. Réglages : `chasm` et `bridge` dans `data/tilesets/jungle.lua`.

## 5 quaterdecies. Rivière et piranha (06/12/2026)

Planche du développeur (rangée 1 : rivière animée ; rangée 2 : piranha qui nage puis bondit hors d'une gerbe d'eau ; rangée 3 : gerbe qui retombe en ronds) convertie par `_sources/river/make_river.py`.
- Rivière : 7 images ramenées à 64×176 px (la 8e, coupée par le bord de la planche, n'est pas utilisée), palette de 18 tons plus 3 tons d'écume ajoutés (la palette médiane les confondait avec le vert). Les berges de l'image 1 sont reprises dans toutes les images : seule l'eau ondule (6 i/s). Dessinée au sol, recadrée à la hauteur de la salle, l'eau centrée sur ses 2 cases.
- Piranha et gerbes : ×0,15 (piranha ≈ 24 px), palette de 14 tons, contour ; traits de mouvement retirés. Hauteurs d'origine du bond conservées. Remous d'annonce = images 15–16 (petits ronds), bond = images 3–8, retombée = images 9–16. Ombre du piranha qui nage sous l'eau = image 1, foncée et translucide.
- Si la rivière part d'un mur plein, la cascade du temple (§ cascade) est placée à sa source.

## 5 quindecies. Éboulement de l'évasion (06/12/2026)

Planche du développeur (3×6 : tas de rochers, fissure, chute des rochers, nuage de poussière, dissipation) convertie en pixel art à une échelle commune (×0,12 : images de 33×41 px) par `_sources/collapse/make_collapse.py` : réduction par blocs pondérée par l'opacité, poussière gardée semi-transparente (2 niveaux d'opacité), palette de 14 tons plus 3 verts de feuillage ajoutés, contour sombre autour des parties pleines. Quand le plafond cède : le tas de rochers (image 1) apparaît sur la case et y reste (c'est lui qui bouche le passage), et les images 6 à 18 (chute, poussière, dissipation) jouent par-dessus à 13 i/s, en plus des secousses et des particules. Trié en profondeur avec le chat. Réglages : `collapse` dans `data/tilesets/jungle.lua`.

## 5 sexdecies. Carte du monde (Mission 09)

Fond : illustration fournie par le développeur (06/12/2026, carrée 740×740, agrandie ×2 : `assets/gfx/world_jungle.png`), affichée **entière** et centrée (proportions gardées) ; les bords de l'écran montrent la même image floutée et assombrie (`world_jungle_bg.png`). Sur l'illustration, le jeu ne dessine pas d'icône de temple : un anneau doré au sol devant chaque bâtiment (violet pour le temple caché), un fanion rouge quand le temple est réussi. Licence de l'image : à vérifier (voir LICENSES.md). Positions des temples en fraction de l'image (`data/world.lua`). Fond provisoire dessiné par le jeu en attendant (jungle vue de haut, rivière).
Icônes provisoires 24×24 dessinées par code (`_sources/worldmap/make_map_icons.py` → `assets/gfx/map_icons.png`) : temple à découvrir, temple réussi (sommet doré, fanion rouge), temple caché (pierre violette), panneau « monde suivant » ; agrandies d'un facteur entier. Brouillard (voile sombre d'opacité 0,62 depuis le 06/12/2026 : on devine les autres chemins dessous) ouvert par des halos doux sur les temples découverts et les chemins (pointillés dorés) ; le chat entier (même planche et mêmes animations que dans les temples, `src/render/character_sprite.lua`), agrandi comme les icônes, marche sur les chemins ; arrêté, il se tient à côté de l'entrée du temple. Panneaux dans le cadre décoratif du HUD.

## 5 septdecies. Branches au-dessus des allées (07/12/2026)

Planche du développeur (2 branches moussues avec lianes) convertie en pixel art (×0,062 : 104×41 et 121×70 px, palette de 12 tons plus 3 tons de mousse, contour) par `_sources/branches/make_branches.py`. Dans les temples de jungle : jusqu'à 5 branches (environ 3 par temple), placées de façon déterministe par le rendu (aucun effet sur le jeu ni sur la génération), au-dessus du sol des salles, parfois retournées. Effet de hauteur : ombre aplatie au sol, la branche flotte 10 px au-dessus et se décale légèrement avec la caméra (parallaxe 6 %). Dessinées au-dessus du chat (il passe dessous) et des créatures, avant l'éclairage (cachées par le brouillard). Quand le chat est dessous, la branche devient transparente (40 %). Jamais au-dessus d'un piège, d'une créature (et de ses cases voisines), d'un coffre, d'une dalle, d'une clé, d'une porte, de l'idole, de l'entrée ou d'une sortie. Réglages : `branches` dans `data/tilesets/jungle.lua`.

## 5 octodecies. Herbes, souches, racines et parois de gouffre (07/12/2026)

Planche « tileset_grass_platform » du développeur, pensée pour une vue de côté, adaptée à la vue 3/4 par `_sources/grass/make_grass.py` (seuls les éléments qui s'y prêtent sont utilisés) :
- **Parois de terre** (blocs de terre et de pierres, ×0,118 → 32×32 px, sans contour) : paroi du bord opposé des gouffres, sur toute la hauteur de la bande de vide (bout gauche, milieux en moitiés de 16 px, parfois le bloc à l'arête de poisson, bout droit), avec le rebord de terre côté joueur.
- **Touffes et buttes d'herbe** (×0,06) : au sol, triées en profondeur ; une dans environ 4 salles sur 10 (buttes dans les salles moyennes, grande butte dans les grandes).
- **Herbes retombantes** : accrochées en haut du mur du fond (par-dessus la face du mur, à l'écart des torches) dans environ 1 salle sur 2.
- **Souche moussue et racines épineuses** : au pied du mur du fond, au plus 2 souches et 1 racine par temple (décor, sans danger).
Palette de 12 tons plus des verts, fleurs et bruns de racine ajoutés à la main. Jamais sur un piège, une créature, un coffre, une dalle, une clé, une porte, une pièce ou l'idole. Décor seul (aucun effet sur la génération). Non utilisés : plateformes longues, planche, bloc moussu, bloc percé. Réglages : `grass` et `chasm.dirt` dans `data/tilesets/jungle.lua`.

## 5 novodecies. Vêtements du chat (07/12/2026)

Un vêtement par labyrinthe, trouvé dans un coffre (`data/garments.lua`, règle D31). Pour chacun, la planche du développeur donne :
- **l'objet** qui sort du coffre et flotte (une vue réduite à environ 20 px de large) ;
- **le vêtement porté** : le chat ne fait que 34 px de haut, un dessin collé par-dessus ne suivrait pas la marche. Un script « teint » donc la bonne zone du chat, image par image, dans les couleurs du vêtement, et produit un calque par planche (`assets/gfx/cat_<animation>__<vêtement>.png`), dessiné par-dessus le chat (`CharacterSprite:set_garments`). Les calques se superposent dans l'ordre de `data/garments.lua`.

Premier vêtement : **short d'aventurier** (`_sources/garments/make_short.py`) : hanches kaki sur 4 à 5 rangées au-dessus des jambes, ombrées d'après le pelage, ceinture brun foncé et boucle dorée sur la vue de face ; de dos, il dépasse sous le sac.

Deuxième : **bottes de randonnée** (`_sources/garments/make_boots.py`) : les 4 dernières rangées des pattes en cuir brun (revers sombre en haut), élargies d'un pixel de chaque côté et entourées d'un contour sombre, pour qu'elles se lisent malgré la petite taille ; une rangée de pelage reste visible entre le short et les bottes.

Troisième : **veste d'aventurier ouverte, sans manches** (`_sources/garments/make_vest.py`) : le torse, de sous la tête jusqu'à la ceinture, en cuir brun-roux ; de profil, seule la bande du torse (les bras restent nus) ; de face, le torse visible entre les bretelles du sac reste en pelage, bordé de sombre (veste ouverte), et les pans couvrent les côtés ; de dos, le sac la cache presque entièrement. Les fonds gris semi-transparents de la planche sont ignorés.

## 5 vicies. Bulles de BD (07/12/2026)

Planche de bulles animées du développeur (sur un faux damier gris, retiré par `_sources/ui/make_bubbles.py`), réduite ×0,25 → `assets/gfx/speech_bubbles.png` : bulles 1-3 apparition, 5-6 bulle calme, 7-8 bulle avec « ! » (textes qui contiennent « ! »), 10-12 disparition (`src/ui/speech_bubble.lua`).
- La bulle part de la tête du chat (queue sur lui) ; près du bord droit, elle est retournée (queue à droite) ; si le chat est tout en haut de l'écran, elle passe à côté de lui.
- Elle s'étire autour du texte : seules une colonne et une rangée au milieu du corps sont allongées, le contour, la queue et les « ! » gardent leurs pixels (agrandis d'un facteur entier).
- Texte façon lettrage de BD : police **Bangers** (licence OFL, `assets/fonts/`), grande (environ 5,5 mm), encre brun-noir, centrée, sur 3 lignes au plus en général ; espace insécable devant « ! ? : ; ».
- Durée : selon la longueur du texte (au moins 2,2 s) ; si d'autres bulles attendent, la bulle en cours est écourtée (au moins 1,2 s).

## 5 unvicies. Menu pause (07/12/2026)

Illustration du développeur (stèle de pierre dans la jungle, chapeau, torche, boussole), réduite ×0,25 en pixel art (`_sources/ui/make_pause_panel.py` → `assets/gfx/pause_panel.png`) et affichée centrée, agrandie d'un facteur entier, sur un voile sombre. Pas de titre « PAUSE ». Les 6 cases orange sont les boutons (`data/pause_panel_layout.lua`), libellés en lettrage BD (Bangers) brun foncé avec un léger reflet clair, la case s'éclaire à l'appui. S'il y a plus de 6 fonctions (visualiseur de développement), « Débogage » est retiré du panneau (il reste au clavier).

## 5 duovicies. Compteur de sabliers (07/12/2026)

À la suite du compteur d'or, dans le même cadre doré (même échelle) : icône de sablier en pixel art (22×30, `_sources/ui/make_hourglass_icon.py`, provisoire en attendant une illustration du développeur) et « ×N » en grands chiffres dorés. Sans charge : grisé. Pendant l'effet : lueur bleue qui pulse autour du cadre et secondes restantes en bleu.

Puis l'**antidote**, même présentation (fiole verte à bouchon de liège, 22×30, `_sources/ui/make_antidote_icon.py`, provisoire) : quand le chat est empoisonné et qu'il reste un antidote, lueur verte qui pulse et chiffre vert.

## 5 tervicies. Écran titre (14/12/2026)

Logo du titre (illustration du développeur, 15/12/2026, `_sources/ui/make_title_logo.py` → `assets/gfx/title_logo.png`, trous transparents bouchés) en haut à gauche, sur les éboulis du fond, à 37 % de la largeur de l'écran, avec une ombre portée douce et un très léger balancement (il laisse le chat entier visible). Avant le logo : titre en lettrage BD. Fond : illustration du développeur (Moustache fuit le temple qui s'effondre, idole dorée à droite), qui couvre tout l'écran (recadrée au besoin), avec un voile sombre en dégradé en haut à gauche sous le titre et un cartouche sombre sous le texte d'état. Boutons à droite, au même dessin que les cases du menu pause (« pierre orange » détourée de l'illustration du panneau, `assets/gfx/stone_button.png`, `src/ui/stone_button.lua`) : bouts biseautés fixes, milieu étiré à la largeur du plus long libellé, lettrage BD brun gravé, la pierre s'éclaire à l'appui.

## 5 quatervicies. Noms des temples sur la carte (15/12/2026)

Chaque nom de temple est écrit sur un **parchemin** en pixel art (`_sources/ui/make_parchment.py` → `assets/gfx/parchment.png`, 48×20 : rouleau à chaque bout, papier au milieu étiré à la longueur du nom), agrandi d'un facteur entier, avec une ombre portée sur la carte, en lettrage BD **Bangers** (comme l'écran titre) à l'encre brun foncé. Deux parchemins ne se chevauchent jamais (le suivant descend sous l'autre). Même lettrage pour le nom du temple dans le panneau d'informations ; le panneau du monde suivant (« à venir ») est sur le même parchemin.

## 5 quatervicies bis. Carte du monde plein écran (16/12/2026)

L'illustration de la carte (carrée) occupe toute la largeur de l'écran ; plus haute que lui, elle défile verticalement en suivant le chat (il reste vers le milieu de l'écran, jamais de vide en haut ni en bas). On ne voit qu'une partie de la carte à la fois : les temples du haut et du bas se découvrent en s'y rendant. Plus de bandes floutées sur les côtés.

## 5 quatervicies ter. Jets de flammes (16/12/2026)

Planche `assets/gfx/flame_jet.png` (`_sources/traps/make_flames.py`, dessinée pixel par pixel en attendant une planche du développeur) : 6 cases de 16 × 32 : bouche à flammes froide (dalle de pierre ronde et grille de fer), bouche qui rougeoie (avertissement, avec fumée), puis 4 images de flamme (contour rouge sombre, orange, jaune, cœur presque blanc, étincelles), 12 images/s. La flamme est triée en profondeur (le chat passe devant ou derrière) et éclaire d'une lueur orangée qui vacille. Bouches éteintes (avant le 3e labyrinthe) : invisibles.

## 5 quatervicies quater. Scorpion animé (16/12/2026)

Planche du développeur (6 rangées : repos, marche, course, attaque, blessé, mort ; 40 images), convertie à la même échelle (×0,19 → cases de 35 × 26 px, pattes en bas au centre) par `_sources/creatures/make_scorpion.py` → `assets/gfx/scorpion_jungle.png`, `data/creatures/scorpion_layout.lua`. En jeu (`data/creatures/scorpion.lua`) : marche (10 images/s) quand il erre, attaque (une fois, 0,5 s, avec l'éclair blanc du coup de pince) quand il pince le chat ; retourné quand il va à droite (les images regardent à gauche) ; petite ombre au sol. Repos, course, blessé et mort sont prêts pour plus tard.

## 5 quinvicies. Écran des résultats (16/12/2026)

Après une évasion réussie : illustration du développeur (ruines au coucher du soleil, statue, cascade, coffre au trésor) en fond, qui couvre l'écran, légèrement assombrie ; titre « Évasion réussie ! » avec ombre ; artefact et médaille dans un cartouche sombre translucide à gauche, détail du score dans un autre à droite (cartouches à la taille de leur contenu, liseré doré) ; bouton « Continuer » en pierre orange comme l'écran titre.

## 6. Personnage principal

**Chat aventurier (personnage par défaut depuis le 03/12/2026).** Sources : rendus 3D d'un chat roux fournis par le développeur (`_sources/cat/walk_*.apng`, 4 directions × 8 images, 12 images/s). Ils ont été **convertis en pixel art 16 bits** par `_sources/cat/make_cat_sprites.py` : réduction par blocs à environ 32 px de haut (images de 37×34 px) en gardant les yeux et les rayures, palette de 6 tons de pelage, contour sombre, et **sac à dos d'aventurier en cuir** dessiné par-dessus (rabat, boucle, rabat rouge) : de dos, de profil (sur le flanc), et bretelles visibles de face.
- 4 directions dessinées sans miroir : droite, gauche, face (vers le bas), dos (vers le haut). Réglages : `data/characters/cat.lua`.
- Course : 8 images qui avancent avec la distance parcourue (1 image tous les 6 px). Repos : une image fixe par direction.
- Pas d'image de saut : le saut de joie utilise l'image de repos avec le bond et l'ombre au sol.
- Pour revenir à l'aventurier humain : `player_character = "hero"` dans `data/game.lua`.

**Aventurier humain (alternative conservée) :**

**Personnage intégré le 03/12/2026** — sprites de profil fournis par le développeur (**licence CC0**, voir `assets/LICENSES.md`) : statique (12 images de 19×34 px), course (8 images de 21×33 px), saut (1 image de 17×34 px), tous tournés vers la droite. Réglages : `data/characters/hero.lua`.
- **Profil** (directions est, sud-est, nord-est, et ouest, sud-ouest, nord-ouest par **miroir**).
- **Vues de face (vers le bas) et de dos (vers le haut)** dessinées pour le projet dans le même style et la même palette (`_sources/hero/make_front_back.py`) : statique (4 images) et course (4 images). Qualité un cran en dessous de l'original : à remplacer si de meilleures vues sont disponibles.
- La course avance avec la distance parcourue (pas de pieds qui glissent) ; le statique boucle à 10 images/s (profil) ou 4 images/s (face/dos).
- **Saut de joie** : quand le héros récupère une clé ou l'artefact, il fait un petit bond (≈ 0,45 s, 10 px), l'ombre restant au sol ; le déplacement est suspendu pendant le saut (`data/player.lua`). Branchement aux vraies clés/artefacts en Missions 06 et 08.
- Taille : environ 2 cases de haut pour des tuiles de 16 px ; la boîte de collision reste de 10×8 px aux pieds.
- Le héros provisoire 8 directions (`placeholder_jungle_hero.png`) reste utilisé automatiquement si les planches du héros sont absentes.

Spécification initiale :

- **Original** et reconnaissable en silhouette : chapeau à large bord, sacoche en bandoulière, couleur signature (ex. foulard rouge) qui ressort sur tous les biomes.
- Aucune ressemblance volontaire avec un personnage de licence existante.
- Animations **8 directions** :

| Animation | Images (proposition) | Remarques |
|---|---|---|
| Repos | 2–4 | Respiration légère |
| Marche | 6 | Vitesse d'animation proportionnelle à la vitesse réelle |
| Course (si vitesse max distincte) | 6 | **[À DÉCIDER]** marche/course selon l'amplitude du joystick |
| Interaction | 3–4 | Tirer un levier, ouvrir un coffre |
| Dégâts | 2 | Clignotement d'invulnérabilité |
| Empoisonné | Teinte + bulles | Superposition, pas de jeu d'animation complet |
| Victoire / défaite | 4–6 | Une seule direction (face caméra) |

- Économie de production : dessiner 5 directions (S, SE, E, NE, N) et obtenir SO, O, NO par **miroir horizontal**, si le design du personnage est symétrique (la sacoche peut changer de côté : décision artistique).

## 7. Lisibilité des dangers

| Danger | Télégraphie visuelle | Télégraphie sonore |
|---|---|---|
| Piques | Trous visibles au sol ; tremblement 0,5 s avant de sortir | Cliquetis |
| Fléchettes | Orifices dans le mur ; lueur avant le tir | Déclic |
| Dalle fragile | Fissures ; poussière quand on marche dessus | Craquement |
| Effondrement (évasion) | Ombre au sol + poussière qui tombe ≥ 1,5 s avant | Grondement croissant |
| Flammes | Buse noircie ; étincelles avant le jet | Souffle |
| Serpent | Enroulé, yeux visibles ; se dresse avant de charger | Sifflement |
| Araignée | Fil visible, ombre au sol | Grattement |
| Scorpion | Queue relevée avant le coup | Cliquetis de pinces |

## 8. Éclairage

**Brouillard (06/12/2026, GAME_RULES §19)** : le canevas de lumière est noir, les lumières y sont ajoutées puis masquées par l'image des cases découvertes (1 pixel par case, filtrage linéaire : bords adoucis), puis la lumière ambiante est ajoutée (presque noire partout, 0,55 dans les zones découvertes). Les nuages de poussière sont dessinés avant l'éclairage (cachés dans le noir).

**Chrono de l'évasion (06/12/2026)** : en haut au centre, dans le cadre du compteur d'or étiré (découpe en 9 : coins, bords, fond), même agrandissement que le portrait ; le cadre rougit en pulsant sous 10 s.

- Zones sombres : calque d'obscurité multiplicatif ; « trous » de lumière autour des torches murales, de la torche du joueur et de certains objets (or, reliques qui scintillent).
- Lumière **pixelisée** (dégradés par paliers, éventuellement tramés) plutôt que des dégradés lisses, pour rester cohérente avec le pixel art.
- La torche révèle des **indices** (inscriptions, fissures de passages secrets, pièges cachés) dessinés sur une couche visible seulement sous la lumière.

## 9. Interface

- Police **bitmap** pixel art, lisible et dotée des accents français (é, è, ê, à, ç, œ…). Licence libre (ex. OFL) ou création maison. **[À DÉCIDER]**.
- Cadres et icônes en pixel art, à facteur entier, contour sombre pour se détacher de tout fond.
- Commandes tactiles semi-transparentes (opacité réglable), avec icônes très simples.
- Compte à rebours d'évasion : grand, centré en haut, pulsation et changement de couleur sous 10 s.
- Mini-carte / carte du temple : vue simplifiée des cases explorées (brouillard), sorties et secrets découverts.

## 10. Effets

Poussière en suspension (exploration), éboulis et secousse d'écran (évasion, réglable / désactivable), éclats d'or, gouttes d'eau, feuilles. Les particules utilisent des pixels logiques (carrés de 1×1 ou 2×2 px logiques), jamais des particules lissées.

## 11. Production et placeholders

### 11.1 Planches provisoires de la Mission 04 (à redessiner)
Les graphismes actuels sont **dessinés par le code** (`src/render/placeholder_art.lua`) et exportés en PNG. Pour les remplacer, redessiner ces fichiers **en gardant la disposition** décrite dans `data/tilesets/jungle.lua` (positions en cases de 16 px) :

| Fichier | Taille | Contenu |
|---|---|---|
| `assets/gfx/placeholder_jungle_tiles.png` | 256×112 | Rangée 0 : 8 sols (3 herbe, 2 mousse sombre, 2 dalle ancienne, 1 terre). Rangée 1 : 16 lisières de jungle indexées par le masque des voisins murs (N=1, E=2, S=4, O=8 ; troncs et racines dessinés si le voisin sud n'est pas un mur ; masque 15 = sous-bois sombre). Rangée 2 : fissure de mur secret, 2 lianes, pilier à torche (2 images), 3 ombres portées (haut, gauche, coin), porte fermée/ouverte, sortie, entrée, éboulis, 2 murets de ruine. Rangée 3 : décor (herbe, racines, cailloux, fleurs, fleurs luminescentes). À partir de y = 64 : 2 grands arbres de 48×48. |
| `assets/gfx/placeholder_jungle_objects.png` | 256×48 | Pièce (4 images), coffre fermé/ouvert, levier haut/bas, clé, piédestal, artefact ; piques rentrées/sorties, trou à fléchettes, dalle fragile, bouche à flammes + flamme (2 images) ; araignée, serpent, scorpion (2 images chacun). |
| `assets/gfx/placeholder_jungle_hero.png` | 64×120 | Héros 16×24 : 4 images de marche × 5 directions (S, SE, E, NE, N) ; SO, O, NO par miroir horizontal. |

Si un PNG est supprimé, le jeu régénère la planche provisoire au démarrage (avertissement dans le journal). Un fichier redessiné peut prendre un nom définitif : il suffit de mettre à jour le chemin dans `data/tilesets/jungle.lua`.


- Pendant le développement : placeholders nommés `placeholder_*.png`, formes simples aux couleurs de la palette.
- **Aucun asset définitif** n'est téléchargé ni intégré sans validation. Tout asset tiers doit avoir une licence compatible, documentée dans `assets/LICENSES.md`.
- Nommage : `biome_element_variant.png` (ex. `jungle_wall_a.png`), animations en planches horizontales : `hero_walk_se.png` ou atlas + fichier de description.

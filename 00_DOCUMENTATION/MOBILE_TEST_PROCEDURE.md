# MOBILE_TEST_PROCEDURE — Procédure de test PC et Android
## L'AVENTURIER — Mission 01

Objectif : vérifier le socle sur un vrai appareil (tests T01, T02, T05, T12 de `PLATFORM_SPECIFICATION.md`) et relever les mesures de l'écran.

---

## 1. Test sur PC Windows

1. Double-cliquer sur `tools\run_desktop.bat`.
   - Si LÖVE n'est pas installé dans `C:\Program Files\LOVE`, définir la variable `LOVE_DIR` (voir le script).
   - Alternative : glisser le dossier `C:\Aventurier` sur `love.exe`.
2. Vérifier :
   - [ ] L'écran de test s'affiche (damier, personnage qui tourne, panneau de mesures, boutons).
   - [ ] Le motif de pixels en bas à gauche est un damier fin parfaitement régulier.
   - [ ] Le personnage tourne sans saccade.
   - [ ] Redimensionner la fenêtre : l'image reste nette, l'échelle et la vue logique changent dans le rapport.
   - [ ] Clic sur « Pause », puis « Reprendre » ; Échap ouvre et ferme la pause.
   - [ ] Cliquer dans une autre fenêtre (perte de focus) : la pause s'ouvre seule.
   - [ ] F3 masque/affiche l'overlay de débogage (en haut à droite).
   - [ ] Bouton « Copier le rapport » (ou touche C) puis coller le texte dans le chat.

## 2. Test sur Android

### 2.0 Version de LÖVE (cible : 11.5)
- Utiliser l'APK officielle **LÖVE 11.5** (https://github.com/love2d/love/releases/tag/11.5). Installée le 02/12/2026.
- Le rapport doit afficher « LOVE 11.5.0 (Mysterious Mysteries) ». Un avertissement s'affiche sinon.

### 2.1 Construire l'archive
1. Double-cliquer sur `tools\build_love.bat` → crée `build\laventurier.love`.
   (Ne pas utiliser « Envoyer vers > Dossier compressé » de Windows : la structure doit avoir `main.lua` à la racine et des chemins compatibles Android, ce que le script garantit.)

### 2.2 Copier sur le téléphone
2. Brancher le téléphone en USB (mode « Transfert de fichiers »).
3. Copier `build\laventurier.love` dans le dossier `Download` du téléphone.
   Alternatives : s'envoyer le fichier (Drive, e-mail…) puis le télécharger sur le téléphone.

### 2.3 Lancer
4. Sur le téléphone, ouvrir le gestionnaire de fichiers, toucher `laventurier.love` et choisir **LÖVE** (ou le lanceur « LÖVE Loader » ajouté dans LÖVE 11.5).
   - Le parcours exact dépend du gestionnaire de fichiers : **à confirmer lors de ce premier test**, la procédure sera ajustée ensuite.
   - Si un écran LÖVE « No game » apparaît, le fichier n'a pas été transmis : réessayer via le lanceur LÖVE Loader.

### 2.4 Checklist
**T01 — Lancement et orientation**
- [ ] Le jeu démarre en paysage.
- [ ] En tournant le téléphone en portrait, l'affichage reste en paysage (ou noter le comportement).
- [ ] Plein écran : noter si les barres système (état, navigation) sont visibles.

**T02 — Écran et tactile**
- [ ] Damier net, motif de pixels régulier (aucune bande ni moiré).
- [ ] Le cadre vert (zone sûre) évite l'encoche/la caméra et les coins arrondis.
- [ ] Tourner le téléphone de 180° (caméra de l'autre côté) : en moins d'une seconde, le cadre vert passe du côté de la caméra ; le rapport affiche « landscapeflipped » et « Rotations : 1 ».
- [ ] Poser 1, puis 2, 3, 4, 5 doigts : un cercle jaune numéroté sous **chaque** doigt, qui suit le doigt et disparaît au relâchement. Noter si un cercle est décalé par rapport au doigt.
- [ ] Les boutons font environ 1,1 cm de haut : noter s'ils paraissent trop petits ou trop grands.
- [ ] Appui simultané à 3 doigts : l'overlay de débogage apparaît/disparaît.
- [ ] FPS affiché ≈ 60.

**T05 — Cycle de vie**
- [ ] Bouton Accueil, attendre 10 s, revenir : la pause est affichée, « Suspensions » a augmenté de 1 (visible après « Reprendre »), la durée affichée est cohérente.
- [ ] Verrouiller l'écran 30 s puis déverrouiller : même résultat, pas de saut du personnage.
- [ ] Laisser un doigt posé et appuyer sur Accueil avec l'autre main, revenir : aucun cercle « fantôme » ne reste affiché.

**T12 — Bouton/geste retour**
- [ ] Retour pendant l'écran de test : la pause s'ouvre.
- [ ] Retour dans la pause : le jeu reprend.

### 2.5 Transmettre les résultats
5. Toucher « Copier le rapport » puis coller le texte dans le chat (par exemple via une application de notes ou de messagerie, puis copier-coller sur le PC). Une capture d'écran convient aussi.
6. Indiquer les cases non cochées et vos remarques (taille des boutons, lisibilité, fluidité).

## 3. Où trouver le fichier `device_report.txt`
Le bouton « Copier le rapport » écrit aussi `device_report.txt` dans le dossier de sauvegarde :
- Windows (non fusionné) : `%APPDATA%\LOVE\laventurier\`
- Android : dossier privé de l'application (non accessible sans outils) → utiliser le presse-papiers.

## 4. Mission 02 — Commandes et déplacement

Le jeu démarre maintenant sur le **terrain de déplacement**. L'écran de test de la Mission 01 reste accessible depuis la pause (« Test appareil »). *16/12/2026 : retiré des écrans ; sur PC, touche F10 sur l'écran titre (F9 : outil des temples).*

### 4.1 PC
- [ ] ZQSD et les flèches déplacent le personnage ; les diagonales ne sont pas plus rapides (panneau : vitesse 96 (72 avant le 20/12/2026) px/s).
- [ ] O, Espace, 1, 2, P (E et 3 avant le 24/12/2026) : « Dernière action » affiche Interaction / Sablier / Sablier / Torche / Antidote, **une seule fois par appui**.
- [ ] Échap : pause ; Échap à nouveau : reprise.
- [ ] F4 : affiche les commandes tactiles, utilisables à la souris (un seul « doigt »).

### 4.2 Téléphone (checklist de `MOBILE_CONTROLS.md` §10)
- [ ] Le joystick apparaît **sous le pouce** n'importe où dans la partie gauche-basse ; relâché, il revient en bas à gauche.
- [ ] Joystick + bouton d'interaction + un accessoire **en même temps** (3 doigts) : aucun contrôle ne se « perd ».
- [ ] Relâcher le joystick en dehors de sa zone arrête bien le personnage.
- [ ] Glisser le pouce loin du joystick : le centre suit, on ne perd pas le contrôle.
- [ ] En tenant le téléphone normalement, aucun déclenchement involontaire (paumes sur les bords).
- [ ] Le geste « retour » depuis le bord gauche ne se déclenche pas en utilisant le joystick.
- [ ] Icônes et boutons lisibles et faciles à atteindre ; taille et position confortables.
- [ ] Ressenti : accélération et arrêt (ni « savonnette », ni rigide), virages, marche lente en poussant peu.
- [ ] Couloirs de 1 case : on y entre sans se bloquer sur les coins (glissement d'angle).
- [ ] Bouton **retour** Android → pause ; retour à nouveau → reprise.
- [ ] Bouton pause à l'écran (en haut à droite) → pause.
- [ ] Accueil pendant que le joystick est tenu, puis retour : le personnage ne continue pas seul.

Indiquer pour chaque point : OK / problème (+ description). Une capture d'écran aide pour les problèmes de position.

## 5. Mission 03 — Génération des temples

Le jeu démarre sur le **visualiseur de temples**. Pause (Échap / bouton retour / bouton « Pause ») : accès au terrain de déplacement et à l'écran de test.

### 5.1 Reproductibilité PC ↔ téléphone (le test le plus important)
Le temple affiché au démarrage est la seed **12345**, difficulté **3**. Sur PC **et** sur le téléphone, l'empreinte affichée doit être exactement :

**Empreinte 3733050118**

Vérifier aussi (bouton « Seed + » puis « Difficulté + » ×2) : seed 12346, difficulté 5 → **Empreinte 369680423**.
Si une empreinte diffère entre les deux appareils, la génération n'est pas reproductible : le signaler immédiatement.

### 5.2 Checklist
- [ ] Les boutons Seed −/+, Aléatoire, Difficulté −/+ changent le plan instantanément.
- [ ] « Généré en … ms » sur le téléphone : noter la valeur pour la difficulté 5 (objectif < 200 ms).
- [ ] Explorer : on démarre à l'entrée (bleu) ; on peut parcourir le temple ; les portes (marron) et murs secrets (fissure) bloquent pour l'instant (ouverture en Mission 06).
- [ ] Taille ressentie d'un temple de difficulté 1, 3 et 5 en l'explorant (trop grand ? trop petit ?).
- [ ] Pause → « Retour aux temples » ramène au visualiseur.

## 6. Mission 04 — Rendu des temples

Depuis le visualiseur : choisir la **difficulté 5** (le plus grand temple), puis **Explorer**.

### 6.1 Checklist
- [ ] Lisibilité : on distingue immédiatement sol, murs, couloirs, portes, sortie (lumineuse) et entrée (bleutée).
- [ ] Pixels nets, aucun scintillement du décor ni du personnage en marchant (en particulier en diagonale).
- [ ] Le personnage s'oriente dans les 8 directions et s'anime en marchant ; il passe correctement devant/derrière les objets.
- [ ] Pause → bouton « Lumière : … » : essayer **normale**, **sombre** et **désactivée** ; noter l'ambiance préférée.
- [ ] Personnage : de face en descendant, de dos en montant, de profil sinon (gauche = miroir) ; à l'arrêt, il reste tourné du bon côté.
- [ ] Bouton d'interaction (ou E) : **saut de joie** (test, en attendant les vraies clés/artefacts).
- [ ] Bouton sablier (ou Espace / 1) : courte **secousse d'écran** (test) ; noter si elle est désagréable.
- [ ] **Performances** (overlay en haut à droite, sinon Pause → Débogage) en difficulté 5, lumière **sombre**, en marchant : noter le FPS (objectif 60) et les valeurs « update » et « draw ».
- [ ] Le jeu ne chauffe pas anormalement après 5 minutes.
- [ ] Impressions générales sur le style (couleurs, végétation, torches), en gardant à l'esprit que ce sont des graphismes provisoires.

## 7. Mission 05 — Sauvegarde locale

Le jeu démarre sur l'**écran titre**.

### 7.1 PC
- [ ] Nouvelle partie → on arrive dans le premier temple ; le panneau indique « Exploré : … cases — sauvegarde : … ».
- [ ] Se déplacer, ouvrir la pause (Échap), puis fermer la fenêtre. Relancer : l'écran titre indique « Un temple en cours peut être repris » ; **Continuer** replace le personnage au même endroit ; le nombre de cases explorées est conservé.
- [ ] Pause → « Retour au titre » puis Continuer : même temple (il n'est jamais régénéré).
- [ ] Changer la lumière dans la pause, relancer : le réglage est conservé.
- [ ] Nouvelle partie alors qu'une partie existe : une confirmation est demandée.

### 7.2 Téléphone (test le plus important : fermeture forcée)
- [ ] Nouvelle partie, se déplacer une dizaine de secondes.
- [ ] Bouton des applications récentes → **balayer LÖVE pour le fermer de force** (sans passer par la pause).
- [ ] Relancer le jeu : **Continuer** doit reprendre au même endroit (à quelques secondes près au plus).
- [ ] Recommencer en verrouillant l'écran au lieu de fermer l'application.

Dossier de sauvegarde sur PC (non fusionné) : `%APPDATA%\LOVE\laventurier\save\`.



## 8. Mission 06 — Interactions et secrets

Sur PC : **E** = action, **M** ou **Tab** = agrandir la carte. Sur mobile : gros bouton rond = action, appui sur la mini-carte = agrandir.
- [ ] Les pièces disparaissent au passage et le compteur d'or (en haut) augmente.
- [ ] Une flèche jaune apparaît au-dessus d'un levier ou d'un coffre proche, et le libellé (« Tirer », « Ouvrir ») s'affiche au-dessus du bouton d'action.
- [ ] Levier : la porte liée s'ouvre (message « Un mécanisme s'ouvre au loin… », légère secousse).
- [ ] Clé ancienne : le chat saute de joie, une icône de clé apparaît en haut ; la porte s'ouvre quand on la touche.
- [ ] Près d'une porte fermée : « Verrouillée » ou « Mécanisme » ; un appui donne un indice.
- [ ] Coffre : il s'ouvre (5 pièces, ou une relique dans la salle secrète avec saut de joie).
- [ ] Mur fissuré : appuyer sur Action collé au mur ouvre le passage secret (« Passage secret ! »).
- [ ] Une sortie apparaît en vert sur la carte quand on la voit (« Sortie découverte ! »).
- [ ] La mini-carte ne montre que les zones visitées ; elle s'agrandit et se réduit.
- [ ] Pics qui bloquent un couloir (« Pics » de près) : marcher sur la dalle dorée de la zone accessible les baisse (« Clic ! Des pics se baissent… »).
- [ ] Dalle à l'entrée d'une salle : des pics se lèvent dans le couloir derrière le chat ; un autre chemin existe toujours.
- [ ] Dalle près d'un mur fissuré : elle ouvre le passage secret.
- [ ] Ces nouveautés n'apparaissent que dans une **nouvelle partie** (ton temple déjà sauvegardé reste identique).
- [ ] Fermer l'appli de force puis **Continuer** : portes ouvertes, pics baissés ou levés, coffres, secrets et or sont conservés.
- [ ] Pause → **Retour au titre**, puis **Continuer** : on reprend la même visite (tout est conservé). La remise à zéro des clés et leviers (règle D15) ne se verra qu'à partir de la Mission 08, quand on pourra quitter le temple par une sortie.


## 9. Mission 07 — Dangers et accessoires

Sur PC : **1** ou **Espace** = sablier, **2** = torche, **3** = antidote. Sur mobile : les 3 petits boutons autour du bouton d'action (le chiffre = charges restantes).
- [ ] En haut : 3 cœurs, une tête de chat « ×9 » (vies), l'or.
- [ ] Pics : on les voit sortir à moitié avant qu'ils blessent ; un coup fait clignoter le chat et retire un cœur.
- [ ] Flammes (fumée avant le jet), sol fragile (fissures puis trou, le chat remonte). Plus aucune fléchette.
- [ ] La clé ancienne (nouvelle image) flotte et scintille au sol ; une fois prise, elle apparaît en haut de l'écran.
- [ ] Araignée et scorpion se déplacent dans leur salle ; le serpent dort (« z »), affiche « ! » puis charge ; sa morsure empoisonne (chat vert).
- [ ] Antidote : soigne le poison ; sablier : voile bleu, les dangers ralentissent, pas le chat ; torche : grande lumière et étincelles près d'un mur secret.
- [ ] Perdre ses 3 cœurs : « Une vie perdue… », retour à l'entrée avec ×8 ; la carte et les secrets sont conservés.
- [ ] Fermer l'appli de force puis **Continuer** : cœurs, poison et charges sont repris.


## 10. Mission 08 — Artefact et évasion

- [ ] En approchant de la statue d'ange : message d'aide, puis « Prendre » sur le bouton d'action (« O : Prendre » au clavier).
- [ ] Prise : saut de joie, écran qui pulse en rouge, « Le temple s'effondre ! », chrono en gros sous l'or.
- [ ] Avant chaque éboulement : grondement, secousse, poussière sur les cases ; ensuite, des gravats bloquent le passage.
- [ ] Le chrono devient rouge et clignote sous 10 s ; le sablier le ralentit.
- [ ] Atteindre une sortie (ou l'entrée si elle n'est pas bouchée) : écran « Évasion réussie ! » avec score, médaille, records ; « Continuer » ramène au titre.
- [ ] Laisser le chrono s'écouler : « Le temple s'est effondré ! », une vie perdue, retour à l'entrée, la statue est de nouveau là.
- [ ] Fermer l'appli de force pendant l'évasion puis **Continuer** : l'évasion reprend au même temps restant.
- [ ] Revenir dans un temple réussi : statue translucide, « Rejouer l'évasion » ; une sortie prise sans rejouer ramène au titre sans résultat.

- [ ] En haut à gauche : 9 cœurs (vies) et 3 pattes (santé). Perdre ses 3 pattes : un cœur s'efface en fondu (en haut et en grand sur l'écran « Une vie perdue »).
- [ ] Un des coffres contient une carte : à l'ouverture, elle sort du coffre et flotte ; « Ramasser » (E) : saut de joie, « Fragment de carte ! (1/5) ».
- [ ] **Nouvelle partie** : 2 ou 3 petites salles murées pleines de pièces ; une dalle dans la salle voisine ouvre le mur ; « Pièces : 12 s » ; les pièces clignotent puis s'envolent si on ne les prend pas à temps.
- [ ] L'or en haut affiche « trouvées / total » pour le temple ; tout ramasser donne « Trésor complet ! ».

## 11. Mission 09 — Carte du monde
- [ ] Nouvelle partie : la carte s'ouvre, seul le Temple du Poil Sacré est visible (le reste sous le brouillard), le chat est dessus.
- [ ] Le chat apparaît en entier à côté du temple ; le bouton d'action (en bas à droite) entre dans le temple. Joystick : le chat suit les chemins balisés, s'arrête sur le temple suivant (fiche du temple en haut à gauche, invite « Action : entrer… » en bas).
- [ ] Pause → « Retour à la carte » : on revient sur la carte, rien de nouveau n'apparaît.
- [ ] Évasion réussie par une sortie : écran de résultat → « Continuer » → carte : le brouillard s'ouvre sur un nouveau temple, le chemin se trace, message « Nouveau temple découvert ».
- [ ] Revenir dans le premier temple et sortir par une autre sortie : l'autre branche apparaît.
- [ ] Le temple réussi a un sommet doré et un fanion ; sa fiche montre le record et la médaille.
- [ ] Après les 5 fragments : le Sanctuaire perdu (temple violet) apparaît.
- [ ] Sortie des Ruines de Chat-Pultec : panneau « Le Souterrain (à venir) ».
- [ ] Au clavier (PC) : flèches pour marcher sur les chemins, E ou Entrée pour entrer, Échap pour le titre.
- [ ] Fermer l'application dans un temple puis relancer : « Reprendre le temple » reprend au même endroit ; ensuite le retour mène bien à la carte.


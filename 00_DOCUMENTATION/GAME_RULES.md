# GAME_RULES — Règles détaillées du jeu
## L'AVENTURIER

Version : 0.1 (Mission 00). Statut : proposition.

Convention :
- **[FERME]** : règle imposée par le cahier des charges.
- **[PROPOSÉ]** : proposition technique ou de design, à valider.
- **[À DÉCIDER]** : décision humaine requise, recensée au §12. Le code utilisera une valeur provisoire configurable.

---

## 1. Vocabulaire

| Terme | Définition |
|---|---|
| **Monde** | Ensemble de la partie d'un profil : carte du monde, temples, progression. Possède une `world_seed`. |
| **Nœud** | Emplacement de la carte du monde. Un nœud contient un temple (ou, à décider, un autre type de lieu). |
| **Temple** | Labyrinthe généré à partir de `temple_seed`, persisté après sa première génération. |
| **Run** | Une visite d'un temple, de l'entrée jusqu'à la sortie, l'échec ou l'abandon. |
| **Sortie** | Point de fin d'un temple, lié à une destination (nœud) sur la carte du monde. |
| **Secret** | Élément caché comptabilisé (salle secrète, passage dissimulé, coffre caché). |
| **Relique** | Objet de collection unique, permanent, rattaché à un emplacement précis d'un temple. |

## 2. Génération des temples

### 2.1 Principe [FERME]
Les temples sont générés procéduralement à partir de seeds reproductibles. Un temple déjà découvert n'est jamais régénéré.

### 2.2 Dérivation des seeds [PROPOSÉ]
- À la création d'une partie : `world_seed` = entier 32 bits tiré d'une source d'entropie (horloge + `love.math.random`).
- Pour chaque nœud : `temple_seed = hash32(world_seed, node_id, "temple")`.
- Conséquence : le monde complet est déterminé par `world_seed`, mais chaque temple n'est **généré qu'à sa première découverte**, puis stocké.
- Possibilité de saisir une seed manuellement (mode debug seulement au départ) **[À DÉCIDER : exposer la seed au joueur ?]**.

### 2.3 Pipeline de génération [PROPOSÉ]
Exécuté par `src/gen/` (Lua pur, sans `love.*`) :

1. **Paramètres** : taille de grille, biome, difficulté, nombre de sorties visé — dérivés du nœud.
2. **Squelette** : placement de salles (rectangles) puis connexion par un arbre couvrant, ajout de boucles contrôlées (le labyrinthe ne doit pas être un simple arbre : boucles = choix de chemin à l'évasion).
3. **Rôles des salles** : entrée, salle du trésor (loin de l'entrée en distance de graphe), sorties (réparties, au moins une proche de chemins alternatifs), salles secrètes (feuilles du graphe, accès dissimulé).
4. **Verrous et clés** : portes à levier / clé ancienne placées de façon à ce que la clé ou le levier soit toujours atteignable avant la porte (algorithme « lock & key » sur le graphe).
5. **Peuplement** : pièges, créatures, or, coffres, reliques, zones sombres selon budgets de difficulté.
6. **Rasterisation** : conversion du graphe en grille de tuiles (murs, sols, décor), autotiling laissé au rendu.
7. **Validation** (§4). En cas d'échec : nouvel essai avec `attempt + 1` (sous-seed `hash32(temple_seed, attempt)`), maximum N essais **[PROPOSÉ : N = 16]**, puis repli sur un gabarit sûr.

### 2.4 Taille [DÉCIDÉ le 03/12/2026, valeurs à calibrer]
Objectif : **moins de 10 minutes d'exploration**. Grilles carrées de 40×40 (difficulté 1) à 72×72 (difficulté 5), 7 à 17 salles (`data/temple_gen.lua`). Durées réelles à chronométrer en Mission 08.

## 3. Reproductibilité des seeds

### 3.1 Garantie visée [PROPOSÉ]
> Même `temple_seed` + même `GENERATOR_VERSION` + mêmes paramètres ⇒ temple identique octet par octet, sur toutes les plateformes.

### 3.2 Règles d'implémentation (reprises dans `CLAUDE.md`)
- PRNG maison en Lua pur (proposition : xorshift32 ou PCG32 réduit, via la bibliothèque `bit` de LuaJIT), indépendant de LÖVE. Motif : l'algorithme de `love.math.RandomGenerator` pourrait changer entre versions de LÖVE ; un PRNG interne le met sous notre contrôle.
- Aucune utilisation de `math.random`, `love.math.random`, `os.time` dans `src/gen/`.
- Aucun parcours `pairs()` influençant le résultat (l'ordre n'est pas garanti).
- Uniquement des entiers dans les décisions de génération.
- Un PRNG distinct par sous-système (squelette, peuplement…) dérivé de la seed, pour qu'un changement local ne décale pas tout.

### 3.3 Versionnage du générateur
- Constante `GENERATOR_VERSION`, stockée avec chaque temple.
- Comme la **structure générée est persistée** (§6), un changement de générateur n'affecte jamais les temples déjà découverts. Il n'affecte que les temples encore non visités.
- Tests automatiques : « empreinte » (hash) de temples de référence pour un jeu de seeds ; toute variation non intentionnelle fait échouer le test.

## 4. Validation des labyrinthes

Un temple généré est accepté seulement si **toutes** les conditions suivantes sont vraies [PROPOSÉ] :

| # | Condition |
|---|---|
| V1 | La salle du trésor est atteignable depuis l'entrée (en tenant compte des portes et de l'ordre clé → porte). |
| V2 | Au moins **une sortie** est atteignable depuis la salle du trésor sans passer par un secret obligatoire. |
| V3 | Toute porte verrouillée a sa clé/son levier atteignable avant elle (pas de blocage logiciel). |
| V4 | Aucune zone obligatoire n'exige un accessoire que le joueur pourrait ne pas posséder **[dépend de §7]**. |
| V5 | Les pièges et créatures ne bloquent pas un passage obligatoire sans moyen d'évitement (largeur ≥ 2 tuiles ou timing praticable). |
| V6 | Chaque relique et chaque secret est atteignable (éventuellement via un passage secret). |
| V7 | Le temps minimal théorique d'évasion (plus court chemin trésor → sortie la plus proche, vitesse de base) est inférieur au compte à rebours avec une marge **[PROPOSÉ : ≥ 40 %]**. |
| V8 | Après tous les éboulements programmés (entrée comprise), **chaque case accessible** rejoint encore une sortie ouverte. Seuls des couloirs non indispensables (leur retrait laisse toutes les salles reliées) peuvent s'effondrer. |
| V9 | Le temple respecte les budgets (nombre de pièges, créatures, or) de sa difficulté. |

Outils : recherche de chemin (BFS) sur grille et sur graphe d'états (position × clés possédées).

## 5. Sorties multiples

- Chaque temple a **1 à 3 sorties** **[DÉCIDÉ le 03/12/2026]**, en plus de l'entrée.
- Les sorties sont placées loin de l'entrée **et** du trésor (au moins un tiers de la largeur du temple quand c'est possible), pour que l'évasion soit un vrai trajet.
- Chaque sortie est liée à un **nœud destination** de la carte du monde, fixé à la génération.
- Les sorties peuvent être : visibles, verrouillées (mécanisme), cachées (secret).
- Une sortie est **découverte** quand le joueur l'a **vue** (entrée dans son champ de vision) **[DÉCIDÉ le 03/12/2026]**.
- Une sortie est **accessible** si elle est découverte et non bloquée au moment de l'évasion.
- Temple **carrefour** : temple qui possède au moins 3 sorties vers des destinations distinctes. Proportion **[À DÉCIDER]**.
- **L'entrée est une sortie valide pendant l'évasion, mais un éboulement peut la boucher** **[DÉCIDÉ le 03/12/2026]**. Le plan d'effondrement bouche l'entrée une fois sur deux (`entrance_collapse_permille`), et garantit alors qu'au moins une autre sortie reste atteignable (V8). Destination et rang d'une évasion par l'entrée : **[À DÉCIDER en Mission 08–09]** (proposition : retour au nœud d'origine).

## 6. Persistance des temples

### 6.1 Principe [FERME]
Chaque temple conserve sa seed, sa structure et son état d'une visite à l'autre.

### 6.2 Données persistées par temple [PROPOSÉ]
| Donnée | Contenu |
|---|---|
| Identité | `node_id`, `temple_seed`, `generator_version`, biome, difficulté. |
| Structure | Grille de tuiles + liste des entités statiques (portes, leviers, coffres, sorties, reliques, secrets), compressée. Stockée pour ne pas dépendre de la stabilité du générateur. |
| Découverte | Masque des cases explorées (brouillard de la mini-carte), sorties découvertes, secrets trouvés. |
| État | Coffres ouverts, reliques prises, artefact pris (oui/non), portes ouvertes de façon permanente **[À DÉCIDER : quels mécanismes restent ouverts entre deux visites ?]**. |
| Résultats | Meilleur rang, médailles, records par sortie. |

### 6.3 Revisite
- À la revisite, le temple est chargé tel qu'il a été persisté.
- Créatures et pièges sont réinitialisés à leur état initial **[PROPOSÉ]**.
- Or déjà ramassé : réapparaît-il ? **[À DÉCIDER]** — proposition : non (sinon farming d'or).
- Artefact déjà pris : voir §8.4.

## 7. Accessoires

### 7.1 Liste [FERME]
Sablier, Torche, Antidote. Trois maximum. Clé ancienne = progression automatique.

### 7.2 Acquisition [À DÉCIDER]
Options :
- A. Les trois sont disponibles dès le départ avec des charges qui se rechargent au début de chaque run.
- B. Débloqués progressivement sur la carte du monde (premier temple sans sablier, etc.).
- C. Charges trouvées dans les temples (consommables).
Proposition : **A pour le prototype** (le plus simple à équilibrer et à tester), réévaluation ensuite. Attention à V4 si B ou C.

### 7.3 Paramètres provisoires [PROPOSÉ, configurables]
| Accessoire | Paramètre provisoire |
|---|---|
| Sablier | Facteur de temps 0,4 pendant 5 s ; 2 charges par run. Ralentissement du compte à rebours : **[À DÉCIDER]** (proposition : le compte à rebours ralentit aussi, sinon l'objet perd de l'intérêt en évasion ; mais cela réduit la tension — à tester). |
| Torche | Rayon de lumière accru pendant 30 s ; 3 utilisations par run, ou permanente avec durée totale. |
| Antidote | 2 doses par run ; soigne l'empoisonnement en cours. |

### 7.4 Temps de jeu et sablier [PROPOSÉ]
Le moteur distingue :
- `real_dt` : temps réel (interface, musique, animations d'interface).
- `game_dt = real_dt × time_scale` : créatures, pièges, effondrements, projectiles.
- Joueur : vitesse non ralentie (le joueur « échappe » au ralenti).
- Compte à rebours : utilise `real_dt` ou `game_dt` selon la décision §7.3.

## 8. Phases d'un run

### 8.1 Exploration [FERME]
Aucun compte à rebours. Le joueur peut quitter le temple par l'entrée (abandon sans pénalité, l'or ramassé est conservé — **[À DÉCIDER]**).

### 8.2 Déclenchement de l'évasion [FERME]
La récupération de l'artefact principal déclenche immédiatement :
1. L'alarme ancienne (son + secousse d'écran + effet lumineux).
2. Le compte à rebours.
3. Le passage de la musique en mode évasion.
4. Le plan d'effondrement et l'activation de pièges supplémentaires.

**Retour visuel [DÉCIDÉ le 03/12/2026]** : à la récupération de l'artefact (et de la clé ancienne), le héros fait un **saut de joie** (≈ 0,45 s, déplacement suspendu), juste avant l'alarme.

Une confirmation avant la prise de l'artefact ? **[À DÉCIDER]** — proposition : non, mais l'artefact est présenté sur un piédestal clairement identifiable, et un message d'aide l'annonce au premier temple.

### 8.3 Évasion [PROPOSÉ]
- Durée du compte à rebours : calculée à partir du plus court chemin trésor → sorties accessibles connues × marge, bornée par difficulté **[À DÉCIDER : valeurs]**.
- **Effondrements** : planifiés à la génération (liste ordonnée de zones et d'instants), télégraphiés (poussière, grondement, fissures) au moins 1,5 s avant. Une zone effondrée devient infranchissable ou dangereuse.
- **Contrainte V8** : à tout instant, au moins une sortie accessible reste atteignable depuis toute case praticable du joueur, si le joueur a découvert au moins une sortie. **[À DÉCIDER]** : que se passe-t-il si le joueur prend l'artefact sans avoir découvert de sortie ? Proposition : les sorties non découvertes restent découvrables pendant l'évasion ; la garantie porte sur l'existence d'un chemin vers au moins une sortie, découverte ou non.
- Pièges activés : certains pièges dormants s'activent (toujours télégraphiés).

### 8.4 Artefact déjà pris (revisite) [À DÉCIDER]
Options :
- A. Le temple revisité est en **exploration libre** : pas d'artefact, pas d'évasion, toutes les sorties découvertes peuvent être empruntées sans chrono ; pas de rang.
- B. L'artefact « se reforme » : nouvelle évasion possible, rang et records améliorables.
- C. Mixte : exploration libre par défaut, « rejouer l'évasion » proposé pour améliorer le rang.
Proposition : **C**, qui sert à la fois la revisite et les records. Impact direct sur les classements futurs.

## 9. Victoire, échec, résultats

### 9.1 Victoire [FERME + PROPOSÉ]
Le joueur atteint une sortie accessible pendant l'évasion. La sortie fixe la destination suivante sur la carte du monde.

### 9.2 Échec [PROPOSÉ]
- Santé à zéro (dégâts de pièges/créatures, poison non soigné).
- Compte à rebours écoulé.
- Système de santé : **[À DÉCIDER]** — proposition : 3 à 5 cœurs, poison = perte progressive jusqu'à antidote ou limite.

### 9.3 Conséquences d'un échec
| Élément | Conséquence |
|---|---|
| Or ramassé pendant le run | **Conservé** [FERME] |
| Reliques ramassées pendant le run | **[À DÉCIDER]** — proposition : conservées seulement si l'évasion réussit ; perdues sinon (elles restent dans le temple). |
| Secrets découverts, sorties découvertes, carte explorée | **[PROPOSÉ]** conservés (la connaissance du temple reste acquise). |
| Artefact | Reste dans le temple ; le joueur pourra réessayer. |
| Position sur la carte du monde | Retour au nœud d'origine du temple. |

### 9.4 Rangs et médailles [PROPOSÉ, valeurs À DÉCIDER]
Score composite calculé à la sortie :

| Critère | Mesure |
|---|---|
| Temps d'évasion | Temps entre la prise de l'artefact et la sortie (plus c'est court, mieux c'est). |
| Or collecté | Proportion de l'or total du temple. |
| Secrets découverts | Nombre / total. |
| Reliques trouvées | Nombre / total. |
| Santé conservée | Santé restante / santé max. |

- Médaille : Bronze (temple réussi), Argent (score ≥ seuil A), Or (score ≥ seuil B) **[seuils À DÉCIDER]**.
- Alternative possible : médailles par objectif (ex. Or = tous les secrets + évasion < X s). À trancher après prototype.
- La formule et les seuils vivent dans un fichier de données versionné (`data/scoring.lua`), pas dans le code de gameplay.

### 9.5 Records personnels
Par temple et par couple (temple, sortie) : meilleur temps d'évasion, meilleur score, plus d'or en un run, meilleure médaille.

## 10. Secrets et reliques

- **Secret** : élément caché comptabilisé. Types : salle secrète, passage dissimulé, coffre caché, sortie cachée.
- Révélation : interaction sur un mur suspect (indice visuel subtil), mécanisme, ou lumière de la torche.
- Chaque temple affiche « secrets trouvés / total » après la première réussite **[À DÉCIDER : afficher le total avant ?]**.
- **Relique** : objet unique, rattaché à un emplacement d'un temple, ajouté à la collection permanente. Une relique prise ne réapparaît pas.
- Catalogue de reliques : fini (liste éditoriale, ex. 30–60 reliques) ou procédural ? **[À DÉCIDER]** — proposition : catalogue fini écrit à la main (nom, description courte, sprite), distribué de façon déterministe par la `world_seed`.

## 11. Carte du monde [IMPLÉMENTÉ en Mission 09, valeurs dans `data/world.lua`]

- **3 mondes de 5 temples + 1 temple caché** chacun (GDD §2 bis ; 6 prévus au départ, réduits à 3 le 23/12/2026 : la jungle, le Souterrain, l'Égypte, qui finit le jeu avec le Cœur de la Pyramide). Seul le monde 1 (jungle) est jouable ; les autres sont annoncés « à venir » tant que leurs graphismes n'existent pas (décision du 06/12/2026).
- **Brouillard** : au départ, seul le premier temple est visible. Le brouillard s'ouvre (animation) sur chaque temple découvert et le long des chemins tracés.
- **Embranchements (D26, décidé)** : chaque sortie d'un temple mène à un temple différent (`links` : sortie 1 → 1er, sortie 2 → 2e…). Sortir par une sortie révèle son temple et trace le chemin ; on peut revenir dans un temple et prendre une autre sortie pour découvrir l'autre branche. **Un temple réussi montre toutes ses branches (20/12/2026)** : à la sortie d'un temple réussi, tous les temples où mènent ses sorties apparaissent, avec leurs chemins (les parties en cours sont mises à jour au chargement) ; une branche ne reste plus cachée faute d'avoir pris l'autre sortie. Jungle : Racines → (Serpent | Lianes) → Cascade → Jaguar → monde suivant. **Les 5 temples sont obligatoires (19/12/2026)** : le passage vers le monde suivant ne s'ouvre que quand les 5 temples du monde sont réussis (en revenant faire la branche sautée, après le dernier temple si besoin) ; sinon, en sortant du dernier temple, le chat dit lesquels il reste.
- **États d'un temple** : caché (sous le brouillard), découvert (on peut y entrer), réussi (idole rapportée : sommet doré et fanion).
- **Voyage libre (D12, décidé)** : le chat, dessiné en entier comme dans les temples (même planche, mêmes animations), **marche sur les chemins balisés** avec le joystick ou les flèches (06/12/2026) : arrêté sur un temple, pousser vers un chemin l'y engage ; sur un chemin, on avance ou recule. Arrêté sur un temple, le bouton d'action (E, Entrée, bouton tactile) y entre. Le temple caché est relié par un chemin dès qu'il apparaît.
- **Temple caché (D29)** : il apparaît quand les 5 fragments de carte du monde sont réunis (« Sanctuaire perdu », difficulté 3), relié au Temple du Jaguar. Le réussir donne la tenue du monde.
- **Badge « 9 vies »** : gagné quand les 5 temples du monde sont réussis sans avoir perdu une seule vie dans ce monde.
- **Tenues (D30, décidé)** : gagnées et listées (`data/outfits.lua`) ; elles s'afficheront sur le chat quand les dessins seront fournis (menu de choix : Mission 11). Jungle : temple caché réussi, 3 reliques, 6 reliques, badge « 9 vies ».
- **Retour d'un temple** : par une sortie (évasion réussie ou départ libre d'un temple déjà réussi), par « Retour à la carte » (pause), ou après la perte de la dernière vie. Messages à l'arrivée : temple découvert, temple caché, monde suivant, badge, tenues.
- **Écran titre** : « Continuer » ouvre la carte (ou « Reprendre le temple » si une partie a été interrompue dans un temple) ; « Nouvelle partie » ouvre la carte.
- **Fond** : l'illustration du développeur (`assets/gfx/world_jungle.png`, 06/12/2026), entière à l'écran. Temples placés devant les bâtiments dessinés : Racines = pagode à gauche, Serpent = château en haut à gauche (en haut de l'escalier), Lianes = fort à droite, Cascade = hutte sur le rocher, Jaguar = forteresse au bord de l'eau, Sanctuaire perdu = petite hutte de la plage, monde suivant = la barque. Les chemins suivent les pistes de sable dessinées (`routes`, points en fraction de l'image) ; aux fourches (troncs communs), le chat prend la branche poussée. **Choix à la lumière (20/12/2026, remplace tout ce qui précède et suit sur la carte)** : un projecteur éclaire le temple choisi (halo chaud qui pulse, anneau au sol, reste de la carte un peu assombri) ; le joystick (ou les flèches) déplace la lumière vers le temple visible le plus proche dans la direction poussée (à moins de ~70°, l'écart d'angle pénalisé), le chat y saute ; maintenir la poussée passe au suivant toutes les 0,4 s. Toucher un temple l'éclaire, toucher le temple éclairé (ou Action) y fait entrer. Les tracés des chemins ne sont plus dessinés. **Entrée en zoom « Neo Geo » (21/12/2026)** : en entrant dans un labyrinthe (après la question pour un temple déjà réussi), la carte se fige et grossit par paliers de gros pixels (×3,6 en 1 s) en amenant le temple au centre, puis un éclair blanc mène au temple ; pas pour les passages vers un autre monde. Ancienne règle : **Marche temple à temple (20/12/2026, remplace ce qui précède sur la carte)** : au repos sur un temple, pousser en gros vers un temple voisin (à moins de ~65° de sa direction en ligne droite ou du départ de son chemin) l'y emmène tout seul, virages et fourches compris, sans tenir la direction ; pousser vers le temple de départ fait demi-tour ; arrêt à chaque temple (relâcher puis repousser, ou garder la poussée 0,35 s, pour repartir). Toucher ou cliquer un temple visible y conduit par le plus court chemin (en étapes) ; toucher le temple où se trouve le chat y fait entrer. Un chemin qui passe devant un temple s'y arrête ; près d'un virage ou d'une fourche (à quelques pas), le chat se pose dessus pour tourner (18/12/2026). Souterrain : la Fosse aux Puces Royales est sur le quai droit du canal, sous le pont du Sanctuaire du Poisson Doré (déplacée le 18/12/2026 : le coin bas-gauche n'était pas accessible).
- Or (D10, décidé) : pas de réapparition à la revisite, pas d'autre usage pour l'instant. Reliques (D11, décidé) : catalogue fini.

## 12. Décisions à prendre (récapitulatif)

| ID | Question | Proposition | Bloquant pour |
|---|---|---|---|
| D01 | Système de santé (cœurs, valeur) | **Appliqué (M07)** : 3 cœurs par temple + 9 vies par monde (D28) | Mission 07 |
| D02 | Acquisition des accessoires | **Appliqué (M07)** : option A, charges rechargées à chaque visite (sablier 2, torche 2, antidote 2) | Mission 07 |
| D03 | Le sablier ralentit-il le compte à rebours ? | **Appliqué (M08)** : oui (réglable : `hourglass_slows_countdown`) | Mission 08 |
| D04 | Durée des temples / taille des grilles | **Décidé** : < 10 min, 40×40 → 72×72 | Mission 03 |
| D05 | Sortie « découverte » : vue ou atteinte ? | **Décidé** : vue (à 7 cases au plus, sans mur entre le joueur et la sortie) | Mission 06 |
| D06 | L'entrée compte-t-elle comme sortie en évasion ? | **Décidé** : oui, mais elle peut être bouchée par un éboulement | Mission 08 |
| D07 | Revisite d'un temple déjà pillé | **Appliqué (M08)** : option C — exploration libre (sorties sans chrono, sans rang), statue fantôme : « Rejouer l'évasion » pour améliorer rang et records. **On peut aussi ressortir par l'entrée (19/12/2026)**, une fois qu'on s'en est éloigné de 2 cases (le chat apparaît juste à côté) ; le chat le rappelle en arrivant (« Temple déjà réussi : je peux ressortir par l'entrée. »). Sortir par l'entrée ramène sur la carte sans tracer de nouveau chemin. **Avant d'y retourner, la carte demande confirmation (21/12/2026)** : stèle du menu pause (« Temple déjà exploré », nom, record, « Sortie possible par l'entrée »), boutons « Y retourner » et « Annuler » (`src/scenes/confirm.lua` ; Échap, Retour Android ou B : annuler). | Mission 08–09 |
| D08 | Reliques en cas d'échec | **Changé le 06/12/2026** (demande du développeur, trop punitif) : une relique ramassée est acquise tout de suite, même si le chat perd une vie | Mission 08 |
| D09 | Formule de score, seuils des médailles | **Appliqué (M08)** : score sur 1000 (temps 400, or 200, secrets 200, reliques 100, cœurs 100) ; Bronze = réussite, Argent ≥ 550, Or ≥ 800 — seuils à ajuster après parties | Mission 08 |
| D10 | Or : réapparition à la revisite ? autre usage ? | **Décidé (M09)** : non / aucun pour l'instant | Mission 09 |
| D11 | Catalogue de reliques fini ou procédural | **Décidé (M09)** : fini | Mission 09 |
| D12 | Monde fini ou infini, voyage libre | **Décidé (M09)** : fini (6 mondes de 5 temples + temples cachés), voyage libre entre temples découverts | Mission 09 |
| D13 | Confirmation avant prise de l'artefact | **Appliqué (M08)** : non ; bouton « Prendre » à côté de la statue et message d'aide à l'approche | Mission 08 |
| D14 | Moyen minimal de repousser une créature | **Appliqué (M07)** : aucun (on les évite ; le sablier aide) | Mission 07 |
| D15 | Mécanismes restant ouverts entre deux visites | **Appliqué (M06)** : portes de raccourci uniquement (aucune pour l'instant). Clés, leviers et portes reviennent à zéro à chaque nouvelle visite ; coffres, or, secrets, sorties et reliques restent acquis. Une reprise après interruption garde tout. | Mission 06 |
| D16 | Exposer la seed au joueur | Non au lancement | — |
| D17 | Abandon en exploration : or conservé ? | **Appliqué** : oui (l'or est acquis dès qu'il est ramassé) | Mission 08 |
| D18 | Nombre de biomes au lancement | 1 pour le prototype, 3 cible | Mission 04 |
| D19 | Langues au lancement | Français, textes externalisés | Mission 11 |
| D20 | Nom du personnage | — | Art |
| D21 | Comportement si l'artefact est pris sans sortie découverte | **Appliqué** : les sorties restent découvrables ; un chemin vers une sortie est garanti (V8) | Mission 08 |
| D23 | Durée du compte à rebours d'évasion : actuellement ~30 s (minimum) pour un trajet minimal de 9 à 18 s | À calibrer par des parties réelles | Mission 08 |
| D24 | Évasion par l'entrée : destination et rang | Rang et records comme une sortie (M08) ; destination : retour au nœud d'origine (Mission 09) | Mission 08–09 |
| D25 | Oxygène dans le monde sous-marin | **Hypothèse retenue** : jauge qui baisse doucement, poches d'air et bouteilles pour la remplir | Mission 16 |
| D26 | Enchaînement des temples sur la carte | **Décidé (06/12/2026)** : embranchements, chaque sortie révèle un temple différent ; les 6 mondes dans l'ordre | Mission 09 |
| D27 | Brouillard dans le temple | **Décidé le 06/12/2026** (demande du développeur) : jamais vu = presque noir, à peine perceptible ; ce que le chat voit (ligne de vue de 5 cases, arrêtée par les murs) se découvre et **reste éclairé** ; la mini-carte se dessine au fur et à mesure avec les cases vues. Voir §19. **20/12/2026** : vue du chat portée à 6 cases (5 avant) et lumière autour de lui à 96 px (60 avant ; `data/player.lua`, `light_radius`) ; la torche reste à 120 px. | Mission 08 |
| D28 | Les 9 vies : santé dans un temple et conséquence à 0 vie | Proposition : 3 cœurs dans un temple ; perdre tous ses cœurs = 1 vie perdue et retour à l'entrée du temple (carte et secrets conservés) ; à 0 vie, retour sur la carte, le temple est à refaire et les vies remontent à 9, mais le badge « 9 vies » de ce monde est perdu **Écran « une vie perdue » refait (20/12/2026)** : dans le cadre du menu pause (tablette de pierre, chapeau, torche, boussole), une ligne par case en lettrage gravé : titre, les 9 cœurs sur deux cases (celui qui vient d'être perdu s'efface en montant), vies restantes, suite (retour à l'entrée / je me relève ici / retour à la carte) et ce qui est gardé ; arrivée avec un petit rebond. | Mission 07 |
| D29 | Fragments de carte | **Appliqué (04/12/2026)** : un fragment par temple, dans un coffre choisi d'après la seed du temple (de préférence un coffre ordinaire ; le coffre de la salle secrète garde sa relique). À l'ouverture, la carte sort du coffre et flotte ; E (« Ramasser ») la prend. Acquis définitivement. Temple caché à 5 fragments : Mission 09 | Mission 06–09 |
| D30 | Tenues du chat | **Décidé (06/12/2026)** : tenues gagnées dès la Mission 09 (temple caché, paliers de reliques, badge) et listées ; dessins fournis plus tard par le développeur ; menu de choix en Mission 11 | Mission 09 (gain) et 11 (menu) |
| D31 | Vêtements du chat dans les coffres | **Appliqué (07/12/2026, demande du développeur)** : un vêtement par labyrinthe (`data/garments.lua`) : chaque labyrinthe contient le prochain vêtement de la liste pas encore trouvé (le 1er labyrinthe visité les bottes, le 2e le short, le 3e la veste, le 4e le chapeau, quel que soit le chemin pris ; ordre revu le 17/12/2026), dans son propre coffre : **un objet par coffre** (relique, fragment de carte, vêtement et or ne partagent jamais un coffre) ; s'il n'y a pas de coffre libre, un coffre est ajouté dans une salle ordinaire (case gardée dans la progression du temple, `extra_chests`), de même pour le fragment de carte ; ce coffre ne donne pas d'or. Protections (`protects` dans `data/garments.lua`, 16/12/2026) : les **bottes de randonnée** protègent des piranhas (morsures sans effet), le **short d'aventurier** protège des serpents (ni dégât ni poison), la **veste** des jets de flammes, le **chapeau d'aventurier** du venin des scorpions (la piqûre fait toujours perdre un cœur, mais n'empoisonne plus) — échange bottes/short et chapeau le 17/12/2026. Il sort et flotte, « Ramasser » ; le chat le porte aussitôt, puis dans tous les labyrinthes suivants et sur la carte (`progression.garments`). **Vêtements par monde (17/12/2026)** : chaque vêtement appartient à un monde (`world` dans `data/garments.lua`) ; il n'est trouvé, porté et ne protège que dans ce monde. En arrivant dans le Souterrain, le chat n'a plus l'équipement de la jungle (il le retrouve s'il y retourne) ; équipements du Souterrain : 1er donjon visité → **jambières d'armure** (17/12/2026) : ni les pics ni les pièges à loup ne blessent plus le chat (le piège se referme sans le retenir) ; 2e donjon visité → **bras d'armure** (17/12/2026) : les coups de poing des squelettes rebondissent sans dégât (le squelette reste étourdi) ; 3e donjon visité → **plastron d'armure** (18/12/2026) : les jets de flammes ne brûlent plus le chat ; 4e donjon visité → **casque d'armure** (18/12/2026) : aucune protection, il est lourd : le chat avance à 88 % de sa vitesse (`speed` dans `data/garments.lua`) ; 5e donjon visité → **épée lumineuse** (18/12/2026) : le chat la tient à la main ; dans les donjons du Souterrain, plus d'ombre (pleine lumière) et tout le labyrinthe est dévoilé, mini-carte comprise, sauf les salles secrètes pas encore trouvées (`lights`). Liste actuelle (jungle) : bottes de randonnée, short d'aventurier, veste d'aventurier, chapeau d'aventurier ; les suivants viendront avec les planches du développeur (une fois tout trouvé, les coffres redonnent de l'or). | Fait |
| D32 | Messages du jeu | **Appliqué (07/12/2026, demande du développeur)** : toutes les informations sont dites par le héros, à la première personne (« J'ai une clé ancienne ! »), dans une bulle de BD animée au-dessus de sa tête (temple et carte du monde) ; une bulle à la fois, les suivantes attendent. Les rappels de touche « (E pour ramasser) » sont retirés des bulles : le libellé du bouton contextuel les donne déjà. | Fait |
| D33 | Empoisonnement et salles au trésor (affichage) | **Appliqué (07/12/2026, demande du développeur)** : empoisonné, le chat flashe en vert (0,18 s toutes les 0,5 s) jusqu'à l'antidote ; le chrono « Pièces : N s » des salles au trésor n'est plus affiché (le délai avant que les pièces disparaissent reste en jeu). | Fait |
| D34 | Jets de flammes | **Appliqué (16/12/2026, demande du développeur)** : bouches à flammes (cycle : repos, avertissement 0,7 s où la bouche rougeoie et fume, jet 1 s ; 1 cœur), 2 à 4 par temple selon la difficulté (`flames` dans `data/temple_gen.lua`, `src/gen/flames.lua`), au cœur des salles, jamais près d'un autre élément. Elles ne s'allument qu'**à partir du 3e labyrinthe visité** (choix fait à la 1re visite, `progress.flames`). La **veste d'aventurier** en protège. Générateur v15. Son « fwoosh » quand les flammes jaillissent près du chat (20/12/2026). | Fait |
| D35 | Labyrinthe bonus des 5 fragments | **Appliqué (16/12/2026, demande du développeur)** : le temple caché (5 fragments de carte) est un labyrinthe bonus (`bonus = true`, `data/world.lua`) : sans danger, sans clé, porte, coffre ni salle secrète ; uniquement des pièces (beaucoup), une entrée (bouchée par un rocher dès l'arrivée), une seule sortie à trouver, et **2 minutes** avant l'éboulement, dès l'entrée (17/12/2026 ; 60 s auparavant ; labyrinthe agrandi : 11-12 salles, 6 à 9 pièces par salle, environ 86 pièces). Sortie atteinte : écran « Trésor récupéré ! », pièces gardées. Temps écoulé : pas de vie perdue, mais les pièces de cette course sont perdues. **Une seule tentative (17/12/2026)** : qu'on en sorte, qu'il s'écroule ou qu'on l'abandonne par le menu pause (« Abandonner (tout s'écroule) », pièces perdues), il devient « écroulé » sur la carte (état `closed`) : parchemin grisé, gravats, on ne peut plus y entrer. Un labyrinthe bonus de l'ancien réglage jamais terminé est refait en 2 minutes (`generator.BONUS_VERSION`). Les éboulements ne blessent pas. | Fait |
| D36 | Manette et écran titre | **Appliqué (16/12/2026, demande du développeur)** : écran titre sans « Temples (outil) » ni « Test appareil » (outils de développement, encore accessibles sur PC par F9 et F10) ; nouveau bouton **« Options manette »** : choisir le bouton de chaque action (Action, Sablier, Torche, Antidote, Pause ; gâchettes comprises), échange si le bouton était pris, « Par défaut » (A, X, Y, B, Start). Déplacement : stick gauche ou croix (non attribuable). Menus (titre, pause, résultats, options) à la manette (croix/stick, A valide, B revient) et au clavier (flèches, Entrée, Retour arrière), bouton choisi encadré de lumière. PC et mobile (manette USB ou Bluetooth reconnue par le système). | Fait |
| D37 | Un artefact par temple | **Appliqué (16/12/2026, demande du développeur)** : chaque labyrinthe a son artefact, dans l'ordre de visite (`data/artifacts.lua`) : pelote de laine en or, gamelle de poissons en or, collier en or, souris mécanique en or, arbre à chat en or (17/12/2026 : remplacent les chaussettes et le short en or massif)… Toujours choisi d'après le rang de visite (ordre des visites gardé dans la sauvegarde ; `src/progression/artifact_shelf.lua`), donc un changement de la liste s'applique aussi aux temples déjà visités (le labyrinthe bonus ne compte pas). Même règle de rang pour les jets de flammes (D34). | Fait |
| D38 | Étagère des artefacts | **Appliqué (17/12/2026, demande du développeur)** : sur l'écran de score, une étagère « Mes trésors » présente les artefacts rapportés, dans l'ordre des visites (`src/progression/artifact_shelf.lua`, 5 places, plus si besoin). À la 1re évasion d'un temple, son artefact tombe sur l'étagère et s'y pose (petit rebond, reflet doré, son de pièce). Pas d'étagère après le labyrinthe bonus. | Fait |
| D40 | Artefacts par monde, étagère à étages | **Appliqué (18/12/2026, demande du développeur)** : chaque monde a sa liste d'artefacts (`world` dans `data/artifacts.lua`), attribués selon l'ordre de visite des labyrinthes de ce monde (Souterrain : 1er donjon → maneki-neko d'argent, 2e → chat égyptien d'argent, 3e → chat d'argent endormi, 4e → chat érudit d'argent, 5e → chat surfeur d'argent ; au-delà des artefacts fournis, la liste du monde recommence). L'étagère « Mes trésors » a un étage par monde commencé (Jungle en haut, puis Souterrain…), avec le nom du monde sur chaque planche ; elle s'adapte à la place (échelle réduite, puis seulement les derniers mondes si elle ne tient pas). **Écran de score refait (20/12/2026)** : en haut, le titre illustré « Évasion réussie » du développeur, qui flotte très légèrement (« Trésor récupéré ! » en texte pour le labyrinthe bonus) ; plus d'encart médaille/artefact à gauche ; le tableau des scores est au centre dans le cadre du menu pause (une ligne par case : temps, or, secrets, reliques, cœurs, score sur la dernière ; « Nouveau record ! » en face de la case ; la sortie empruntée sous le titre) ; l'étagère est à gauche, sous l'emblème illustré « Mes trésors » du développeur posé à cheval sur son encadré (il flotte aussi un peu ; noms des mondes et sortie dans la police dorée des titres), et montre tous les étages, sans en couper (l'échelle se réduit), les artefacts déjà rapportés apparaissant un par un avant que le nouveau tombe. La médaille reste enregistrée et affichée sur la carte. | Fait |
| D39 | Monde 2 : le Souterrain | **En cours (17/12/2026, Mission 14)** : à la sortie des Ruines de Chat-Pultec, une barque s'ouvre sur la rivière de la jungle ; on y marche et « Action » emmène le chat sur la carte du Souterrain (une barque permet aussi de revenir). Le Souterrain a 5 temples (difficultés 2, 3, 3, 4, 5) en embranchements comme la jungle, et son propre labyrinthe bonus à 5 fragments ; vies (9) et fragments comptés par monde. Les vêtements, artefacts (rang de visite) et musiques (rang de visite, la liste recommence au début) continuent d'un monde à l'autre. **Musiques propres au Souterrain (19/12/2026)** : les 5 donjons du Souterrain ont leur musique, selon l'ordre de visite (`souterrain1` à `souterrain5`, `data/audio.lua`, `world_music`) ; un monde sans musique propre reprend celles de la jungle. **Donjons (17/12/2026)** : les temples du Souterrain sont des donjons (dalles et murs de pierre, piliers, statues, urnes, ossements, toiles d'araignée, cristaux, lanternes ; `data/tilesets/souterrain.lua`, `data/props_souterrain.lua`). Dangers : pics, jets de flammes et les autres pièges du jeu (pièges à loup, gouffres, dalles) ; **ni rivière ni piranha, ni serpent, ni scorpion** (`data/temple_gen.lua`, `worlds.souterrain`) ; monstre du donjon : le **squelette** (17/12/2026) — il erre dans sa salle, poursuit le chat qu'il voit à moins de 4 cases (sans quitter sa salle), son coup de poing coûte un cœur, puis il reste étourdi 2 s environ (étoiles), le temps de s'éloigner ; 1 à 5 par donjon selon la difficulté (`data/dangers.lua`, `skeleton`) ; et l'**araignée** (18/12/2026) — elle erre, et si elle voit le chat à moins de 3,5 cases elle se ramasse un instant puis bondit vers l'endroit où il était ; sa morsure coûte un cœur, puis elle reprend son souffle (`spider`). Squelettes et araignées sont tirés au hasard (environ moitié-moitié). Même principe que la jungle : clés dans les coffres, porte de la salle de l'artefact, clé des sorties, fragment de carte dans un coffre, labyrinthe bonus (2 minutes, une tentative) avec les 5 fragments du Souterrain, dans le même décor. Un temple du Souterrain généré avec des règles plus anciennes et pas terminé est refait (`world_rules`, version 3 : squelettes et araignées). | En cours |
| D41 | Monde 3 : l'Égypte | **En cours (20/12/2026, Mission 15)** : après le Repaire du Grand Grattouilleur (les 5 temples du Souterrain réussis), l'escalier au bord droit du Souterrain mène en Égypte (arrivée : l'escalier sombre en bas à gauche). Carte : cirque de sable autour d'un obélisque. Temples : Tombe de Miaoutankhamon (tombeau bleu, 1er) → Temple de Bastet ou Palais du Pharaon Ronronès → Pyramide des Mille Griffes (escalier de droite) → Grand Obélisque du Sphinx (au centre, dernier ; l'Égypte est le dernier monde du jeu depuis le 23/12/2026 : plus de Caraïbes annoncées). Bonus : le Caveau des sables (escalier au sarcophage). Noms provisoires. Labyrinthes : décor et dangers de la jungle en attendant ceux d'Égypte. |
| D42 | Le Cœur de la Pyramide et la fin du jeu | **Appliqué (23/12/2026, Mission 15, demande du développeur)** : quand les 5 temples d'Égypte sont réussis, une pyramide dorée s'illumine sur la carte (« Le Cœur de la Pyramide », la lumière y va seule). Niveau fixe, sans monstres, pièges, or, fragment ni éboulement : grande salle avec 4 leviers, escalier à rambarde dorée (planche du développeur) qui monte en diagonale vers un coffre en haut. Les leviers se baissent dans un ordre précis, différent à chaque partie, trouvé par essais et erreurs (un mauvais levier fait tout remonter). Les 4 bons leviers brillent et le coffre s'ouvre : le sceptre patte de chat (planche du développeur) en sort, fanfare, et vole dans la main du chat, qui le garde partout. Un mur s'écroule derrière le coffre et dévoile une grande porte gravée d'une patte de chat, qui ne s'ouvre qu'avec le sceptre. Derrière la porte : tableau des scores de l'Égypte, tableau des scores de toute l'aventure, puis l'image de fin du développeur (Moustache au coin du feu) où « Bravo vous avez gagné » arrive en rebondissant, puis s'efface en fondu sous le logo du jeu ; musique de l'écran titre. Toucher l'écran fait avancer, puis ramène à la carte. Musique du niveau : celle du développeur (Suno). |
| D43 | Marché de la carte | **Appliqué (23/12/2026, demande du développeur)** : bouton « Marché » sur chaque carte (sous « Accueil », ou sous le bouton pause sur écran tactile ; touche M). Le chat dépense les pièces ramassées (bourse = or ramassé − pièces dépensées ; l'or ramassé reste celui des tableaux de fin). Objets à l'unité, un de chaque à la fois, servis dans le prochain labyrinthe (gardés pour une reprise ou une nouvelle tentative, oubliés au retour sur la carte ; rien dans la pyramide ; la boussole attend un labyrinthe avec artefact) : fiole d'antidote (+1 antidote, 12 pièces), une vie (dans le monde de la carte, 9 au plus, tout de suite, 35), sablier d'or (+30 s au compte à rebours de l'évasion, 30), boussole magique (flèche dorée autour du chat vers l'artefact, 40), carte magique (labyrinthe tout éclairé pendant 2 minutes, salles secrètes non trouvées exceptées, 55). Chaque achat fait monter le prix de l'objet (+6, +15, +12, +15, +20). Calibrage : 30 à 55 pièces ramassées par labyrinthe, soit environ un achat par labyrinthe ; tout acheter une fois = 172 pièces ≈ 4 labyrinthes (data/market.lua). Marchand (24/12/2026) : la grenouille au haut-de-forme et son stand (planche du développeur), à gauche de l'écran du Marché ; elle parle dans une bulle (accueil, achat, refus avec les pièces qui manquent) et s'anime (repos, geste de présentation après un achat, main au menton sur un refus). |
| D44 | Temples bonus, sortie du jeu, vibrations | **Appliqué (24/12/2026, demande du développeur)** : chaque monde a son temple bonus (jungle : Sanctuaire perdu ; Souterrain : l'Éboulis oublié ; Égypte : le Caveau des sables), qui apparaît avec les 5 fragments de carte de ce monde. Au chargement d'une partie, les fragments sont recomptés d'après les temples où ils ont été ramassés (des parties anciennes en avaient perdu de la liste) et un temple bonus dû apparaît tout de suite. Menu pause : « Sortir du jeu » (sauvegarde puis ferme l'application ; pas sur iOS) ; la carte a maintenant son menu pause (Reprendre, Accueil, Son, Vibrations, Sortir du jeu) au lieu de renvoyer directement à l'écran titre. Vibrations du téléphone (Android, iOS) quand le héros est touché et quand une porte s'ouvre (porte à clé, salle au trésor, grande porte de la pyramide) ; réglage « Vibrations : oui / non » dans le menu pause. |
| D45 | Logo d'ouverture, fin, touches | **Appliqué (24/12/2026, demande du développeur)** : au lancement, logo « Oxy Game » au milieu sur fond noir (apparition en fondu 3 s, 1 s affiché, disparition en fondu 1,5 s ; toucher l'écran ou une touche passe), puis l'écran titre. Après l'image de fin, toucher l'écran ramène à l'écran titre. Clavier : action **O** (au lieu de E), antidote **P** (au lieu de 3 ; 3 du pavé numérique gardé) ; textes du jeu mis à jour (« O : Prendre », « P Antidote ×2 », message du poison). Le bouton « Options manette » de l'écran titre devient « Commandes » et rappelle aussi les touches du clavier. |
| D22 | Touche Espace = sablier et touche 1 = sablier (doublon voulu ?) | Oui, Espace raccourci du sablier — **appliqué provisoirement en Mission 02** (`data/input.lua`) | Mission 02 |

## 13. Interactions (Mission 06) [IMPLÉMENTÉ, valeurs dans `data/interactions.lua`]

| Élément | Comportement |
|---|---|
| Or | Ramassé automatiquement au contact ; ajouté à l'or de la partie ; ne réapparaît pas. |
| Clé ancienne | **Dans un coffre** (depuis le 04/12/2026) : « Ouvrir », la clé sort du coffre et flotte, « Ramasser » (E), **saut de joie** ; la porte de son verrou s'ouvre toute seule quand le joueur la touche. Sans la clé, toucher la porte (ou « Action » devant elle) joue un son « bloqué » et le chat dit qu'il lui manque la clé (20/12/2026). Le coffre se referme à chaque nouvelle visite (D15). |
| Levier | Bouton d'action à proximité (« Tirer ») ; ouvre toutes les portes de son verrou ; légère secousse et message. |
| Porte fermée | À proximité, le bouton indique « Verrouillée » (clé) ou « Mécanisme » (levier) ; un appui affiche un indice. |
| Coffre | Bouton d'action (« Ouvrir ») ; 5 pièces d'or, ou une **relique** (saut de joie) dans le coffre de la salle secrète. |
| Passage secret | Mur fissuré ; le bouton d'action sans cible **fouille** les 4 cases voisines et la case devant le joueur ; le mur s'ouvre. |
| Sortie | Découverte quand elle est vue (D05) ; message et couleur verte sur la carte. |
| Assistance de proximité | Petite flèche au-dessus de l'élément ciblé (le plus proche, de préférence devant le joueur, à 20 px au plus) ; libellé au-dessus du bouton tactile ou « E : … » au clavier. |
| Mini-carte | En haut à droite, seules les cases explorées ; appui dessus ou touche M / Tab pour l'agrandir. Le chat y est représenté par sa tête (portrait), qui suit sa position en temps réel (06/12/2026). |

| Herse de pics | Troisième sorte de verrou (avec la clé et le levier) : des pics bloquent un couloir **sans faire de dégâts** (décision du 03/12/2026) ; ils se baissent quand le joueur marche sur la dalle de pression du verrou, placée dans la zone déjà accessible. À proximité : « Pics ». |
| Dalle secrète | Une salle secrète sur deux a une dalle dans la salle voisine : marcher dessus ouvre le mur fissuré. |
| Piège qui se referme | Dalle sur la première case d'une salle, à l'entrée d'un couloir de boucle : des pics se lèvent dans ce couloir derrière le joueur (jamais sur lui). Il faut prendre un autre chemin, toujours garanti (validateur : ces couloirs sont considérés fermés). 0 à 2 par temple selon la difficulté. |

Les dalles de verrou et les dalles surprise valent pour une visite (D15) ; un secret ouvert par une dalle reste ouvert.
Générateur : `GENERATOR_VERSION` = 2 (les temples déjà sauvegardés ne changent pas).

## 14. Dangers, santé et accessoires (Mission 07) [IMPLÉMENTÉ, valeurs dans `data/dangers.lua`]

| Élément | Comportement |
|---|---|
| Santé (pattes) | 3 pattes de chat par temple (affichées sous les vies). Un coup = 1 patte, puis 1,2 s d'invulnérabilité (le chat clignote). |
| Vies (D28) | 9 par monde, affichées en 9 cœurs à côté du portrait ; un cœur perdu s'efface en fondu (éclat blanc, monte et rétrécit), aussi en grand sur l'écran « Une vie perdue ». Plus de pattes : une vie perdue, message, retour à l'entrée du temple. **Depuis le 06/12/2026, rien de ce qui a été ramassé n'est perdu** : cases explorées, secrets, coffres, pièces, reliques, clés (et les portes qu'elles ont ouvertes) et leviers conservés ; seuls les dangers, les pattes et les accessoires sont remis à zéro. Pendant l'évasion, le chat se relève sur place (dernière case sûre), pattes pleines, l'idole toujours en main, et le chrono continue ; si le chrono s'écoule, le temple s'effondre : retour à l'entrée, l'idole retourne sur son socle (pièces, clés et reliques gardées). À 0 vie : retour à la carte (pour l'instant le titre), les vies reviennent à 9, le badge « 9 vies » du monde est perdu. |
| Poison | Serpent. Le chat devient vert ; 1 cœur perdu toutes les 6 s pendant 13 s ; l'antidote le soigne. |
| Pics | Sortent du sol en cycle : rentrés → à moitié (annonce 0,6 s) → sortis (dangereux 0,9 s). |
| Piège à loup (06/12/2026) | Visible mâchoires ouvertes (c'est son annonce). Le chat qui marche dessus : clac, 1 patte en moins, chat retenu 0,7 s sur le piège. Le piège reste fermé 2,5 s (sans danger), puis se rouvre. 2 pièges sur 3 dans les nouveaux temples (générateur version 6). Réglages : `bear_trap` dans `data/dangers.lua`. |
| Gouffre et pont (06/12/2026) | Bande de vide de 2 cases de haut qui traverse une salle d'un mur à l'autre, franchie par un pont de corde de 2 cases de large. Le vide est infranchissable (mais ne cache pas la vue) ; le pont tangue quand on marche dessus (visuel seulement, sans danger). Rien n'est posé sur le gouffre ni aux bouts du pont. 1 gouffre par temple (2 aux difficultés 4 et 5) si une salle s'y prête (au moins 6×5 cases, sans ouverture sur les côtés de la bande) : environ 6 temples sur 10 au début, presque tous ensuite (générateur version 7, `chasms` dans `data/temple_gen.lua`). |
| Rivière à piranhas (06/12/2026) | Coule du mur du haut au mur du bas d'une salle : 2 cases d'eau entre deux berges (rien n'est posé sur l'eau ni sur les berges). L'eau se traverse à gué, à 55 % de la vitesse (`water_speed`, `data/player.lua`). 1 piranha par rivière (2 si la salle a au moins 7 cases de haut). Quand le chat entre dans l'eau, le piranha réagit presque aussitôt (0,15 s) : remous là où le chat va passer (il vise sa trajectoire ; annonce 0,45 s), puis il jaillit et mord (1 patte) s'il touche le chat pendant son bond (moins de 12 px) ; il replonge, puis recommence 0,9 s plus tard tant que le chat est dans l'eau (réglage du 06/12/2026 : traverser sans se faire mordre demande de bien choisir son moment). Un seul piranha attaque à la fois. Près de la rivière, il saute de temps en temps sans danger (pour qu'on le voie). 1 rivière par temple (2 à la difficulté 5) si une salle s'y prête (presque toujours) ; générateur version 8, `rivers` dans `data/temple_gen.lua`, réglages `piranha` dans `data/dangers.lua`. Chaque bond d'un piranha fait « plop » (19/12/2026, `sfx` `plop`). |
| Flammes | (Anciens temples seulement depuis le 06/12/2026.) Bouche au sol : fumée (annonce 0,7 s), puis jet de flammes (1 s). |
| Sol fragile | (Anciens temples seulement depuis le 06/12/2026.) Se fissure sous le chat (0,7 s), puis s'effondre : s'il est encore dessus, il perd un cœur et remonte sur la dernière case sûre. Le trou se referme après 4 s. |
| Écart des pièges (06/12/2026) | Aucune créature n'est placée sur un piège ni sur une case voisine (générateur version 9). |
| Araignée | **Retirée le 06/12/2026** (trop petite, on la voyait mal ; générateur version 14). Reste gérée pour les temples déjà sauvegardés : patrouille d'un mur à l'autre de sa salle, 1 cœur. |
| Serpent | Animé (planche du développeur, 06/12/2026) : dort enroulé (« z »), s'éveille si le chat passe à 3 cases en vue (tête levée, gueule ouverte, « ! » pendant 0,5 s), ondule en ligne droite vers le chat, puis s'enroule et se rendort. Poison. **2 serpents garantis par temple (difficultés 1 à 3), 3 aux difficultés 4 et 5**, en plus des autres créatures (générateur version 5, `snakes` dans `data/temple_gen.lua`). |
| Scorpion | Erre dans sa salle en changeant de direction. 1 cœur + poison (poison ajouté le 17/12/2026 ; le chapeau d'aventurier évite le poison, pas le cœur). |
| Sablier (1 / Espace) | Ralentit pièges et créatures (×0,4) pendant 5 s ; le chat n'est pas ralenti. 2 par visite. Effet sur le compte à rebours : Mission 08. |
| Torche (2) | Grande lumière pendant 30 s et étincelles sur les murs secrets à 5 cases. 2 par visite. |
| Antidote (3) | Soigne le poison (aucune dose perdue sans poison). 2 par visite. |

Les créatures restent dans leur salle ; pièges et créatures reprennent leur état initial à chaque visite et à chaque reprise.

**Fléchettes retirées** (décision du 03/12/2026) : plus générées (générateur version 3) ; celles d'un temple déjà sauvegardé sont ignorées.

**Clé ancienne** : pixel art du développeur (`assets/gfx/key_ancient.png`), réduite à 30 px au sol (`key_ancient_small.png`) où elle flotte et scintille ; taille d'origine dans le compteur de clés.

**Portrait du chat** (en haut à gauche, dans un cadre décoratif) : la tête change à chaque vie perdue — 9 tire la langue, 8 rit, 7 neutre, 6 surpris, 5 et 4 fâché, 3 se cache le visage, 2 et 1 implore. Brèves réactions (1 s) : surpris quand il est touché, rieur quand il trouve une clé ou une relique (désactivables). Le portrait verdit sous l'effet du poison.

## 15. Artefact et évasion (Mission 08) [IMPLÉMENTÉ, valeurs dans `data/escape.lua`]

| Étape | Comportement |
|---|---|
| Approche | Message d'aide à 5 cases : « L'artefact ! Le prendre fera s'effondrer le temple. » ; bouton « Prendre » à côté de la statue. |
| Prise | Saut de joie, portrait rieur, alarme (secousse et pulsations rouges), message « Le temple s'effondre ! Trouve une sortie ! ». La statue est emportée. **Son de l'éboulement (19/12/2026)** : une ambiance étrange tourne en boucle par-dessus la musique tout le long de l'éboulement (et dans le labyrinthe bonus), avec un fondu d'entrée (1,5 s) et un fondu de sortie (2 s) à la sortie du temple (`data/audio.lua`, `ambience.collapse`). **La musique s'arrête quand l'artefact est pris (20/12/2026)** : elle s'éteint en fondu (≈ 1 s) pendant que l'ambiance monte ; seuls restent l'éboulement et les bruitages, pour le stress. |
| Compte à rebours | Durée fixée par le plan d'effondrement du temple (au moins 30 s, ≥ 1,4 × le trajet minimal). Gros chiffres sous l'or, rouges et clignotants sous 10 s. Le sablier le ralentit (D03). |
| Éboulements | Planifiés à la génération, entre 20 % et 80 % du temps. Annoncés 1,5 s avant (grondement, secousse, poussière et pierres qui tombent sur les cases). Les cases deviennent des gravats infranchissables : un tas de rochers apparaît dans un nuage de poussière animé (planche du développeur, 06/12/2026) et reste sur la case. Pris dessous : un cœur, retour sur la dernière case sûre. L'entrée peut être bouchée (D06) ; une sortie reste toujours atteignable (V8). |
| Pièges | Tournent 1,3 fois plus vite pendant l'évasion (toujours annoncés). |
| Urgence (04/12/2026) | Pendant toute l'évasion : secousses d'écran par intermittence avec petits flashs rouges, de plus en plus rapprochées (toutes les 2–4 s au début, 0,7–1,6 s à la fin) ; bord rouge de l'écran qui pulse de plus en plus fort et vite. Éboulement : forte secousse, flash rouge, voile de poussière et nuage de pierres projetées. Pendant tout le compte à rebours, le temple est « chargé » (06/12/2026) : 4 chutes de pierres à l'alarme, puis 1 ou 2 toutes les 0,45–0,9 s au début et 0,2–0,4 s à la fin, autour du chat (au pied des murs de préférence, à 2 cases au moins), chacune dans un nuage de poussière (décor seul, rien n'est bouché) ; poussière et gravillons qui tombent du plafond sur tout l'écran (30 à 90 par seconde) et voile brun de plus en plus épais. Réglages : `alarm_falls`, `falls_every`, `dust_rate`, `dust_haze` dans `data/escape.lua`. Réglages : `urgency` dans `data/escape.lua`. |
| Victoire | Atteindre une sortie ou l'entrée : **zoom de sortie « façon Neo Geo » (20/12/2026)** : le temple se fige, le chat saute de joie, la vue grossit par paliers de gros pixels (jusqu'à ×3,4 en 1,25 s) en ramenant le héros au centre, puis un éclair blanc ; ensuite écran de résultat (temps, or, secrets, reliques, cœurs, score, records battus ; la médaille n'y est plus affichée depuis le 20/12/2026). L'artefact est rapporté ; les reliques de la visite sont acquises (D08). |
| Échec | Plus de cœurs ou chrono écoulé (« Le temple s'est effondré ! ») : une vie perdue (D28), retour à l'entrée, l'artefact reste dans le temple, les reliques de la visite retournent dans leur coffre. |
| Reprise | Une évasion interrompue (appel, fermeture forcée) reprend au même instant, éboulements passés compris. |
| Revisite (D07) | Statue fantôme translucide : « Rejouer l'évasion ». Sans la rejouer, les sorties se prennent librement, sans rang. |
| Records | Par temple : meilleur score, meilleur temps, meilleure médaille, nombre d'évasions ; meilleur temps par sortie (et par l'entrée). |

Après l'écran de résultat : retour au titre en attendant la carte du monde (Mission 09).

## 16. Fragments de carte (04/12/2026) [IMPLÉMENTÉ dans le temple]

Un fragment par temple, caché dans un coffre (D29). Quand ce coffre s'ouvre, la carte sort du coffre (montée de 0,7 s après l'ouverture du couvercle) et flotte au-dessus ; « Ramasser » (E) la prend : saut de joie, message « Fragment de carte ! (n/5) ». Le fragment est acquis immédiatement et définitivement (il ne retourne pas dans le coffre en cas d'échec, contrairement aux reliques). Un coffre ouvert mais dont la carte n'a pas été ramassée la garde au-dessus de lui jusqu'à la visite suivante. Compte par monde ; le temple caché qui s'ouvre à 5 fragments arrive en Mission 09.

## 17. Salles au trésor et chasse aux pièces (04/12/2026) [IMPLÉMENTÉ]

But : donner un enjeu à la recherche des pièces pendant l'exploration (sans compte à rebours général, qui reste réservé à l'évasion).

| Élément | Comportement |
|---|---|
| Salles au trésor | 2 ou 3 par temple : petites salles murées collées à une salle, remplies de 4 à 7 pièces, visibles à travers les murs. Aucune fissure : la fouille ne les ouvre pas. Générateur version 4 (`vaults` dans `data/temple_gen.lua`). |
| Dalle | Une dalle par salle au trésor, dans la salle voisine. Marcher dessus ouvre le mur (secousse, poussière, « Un passage s'ouvre ! Vite, les pièces vont disparaître ! »). |
| Délai | Les pièces de la salle restent **12 s** (« Pièces : 12 s » sous l'or), clignotent pendant les 4 dernières, puis s'évaporent définitivement (étincelles dorées, « Trop tard… n pièces envolées »). Le sablier ralentit ce délai. Interrompu par une fermeture forcée : repris ; par une mort : les pièces restantes sont perdues. Réglages : `vault_time`, `vault_warn` dans `data/interactions.lua`. |
| Compteur | L'or affiché en haut est celui du temple : pièces trouvées / pièces du temple (« 12 / 50 »). Les pièces perdues comptent comme manquées dans le score (part « or »). |
| Trésor complet | Toutes les pièces du temple : saut de joie et « Trésor complet ! » (une fois par temple). |

## 18. Contenu des coffres (04/12/2026)

| Coffre | Contenu |
|---|---|
| Coffre de clé (un par verrou à clé) | La clé ancienne, qui sort du coffre et se ramasse (E). |
| Coffre du fragment (un par temple, coffre ordinaire tiré d'après la seed) | Le fragment de carte, qui sort du coffre et se ramasse (E). |
| Coffre de la salle secrète | La relique. |
| Autres coffres | Provisoirement 5 pièces d'or (`chest_gold`) ; contenus à définir plus tard. |

## 19. Brouillard, clé de l'idole et gouffres (06/12/2026) [IMPLÉMENTÉ]

- **Brouillard** : le labyrinthe est presque noir (lumière ambiante 0,035). Le chat découvre les cases qu'il voit : rayon de 5 cases, en ligne de vue (les murs arrêtent le regard mais se découvrent eux-mêmes ; un gouffre ne cache rien). Les cases découvertes restent éclairées (lumière ambiante 0,55) et sont sauvegardées. La lumière du chat, des torches, lanternes, sorties, cascade et de l'idole n'éclaire que les zones déjà vues : on ne devine pas les couloirs derrière les murs. Bords adoucis entre zones vues et noir. La mini-carte n'affiche que les cases découvertes. Réglages : `fog` dans `data/interactions.lua`.
- **Clé de l'idole** : chaque temple a au moins un verrou, et la dernière porte (celle de la salle de l'idole) s'ouvre toujours avec la clé ancienne, cachée dans un coffre (générateur version 10). Les autres verrous restent au hasard (clé, levier, dalle) ; difficulté 2 : 1 ou 2 verrous.
- **Gouffres** : un gouffre ne passe jamais devant le mur d'une salle secrète ou d'une salle au trésor. Règle de validation **V12** : chaque mur secret ou de salle au trésor donne sur une case atteignable.
- **Portes de sortie** (06/12/2026, générateur version 11) : chaque sortie est fermée par une porte, sur la case du couloir juste avant le bord. Une seule **clé des sorties** (pixel art du développeur, différente de la clé ancienne) les ouvre toutes, au contact, comme les portes à clé ancienne. Elle est cachée dans un coffre d'une salle ordinaire (ni l'entrée, ni la salle de l'idole, ni une salle cachée) et compte comme un verrou pour la validation (V3 : toujours atteignable). L'entrée reste ouverte : sans la clé des sorties, c'est la seule issue de l'évasion, et un éboulement peut la boucher (D06) ; un message le rappelle à la prise de l'idole. Une sortie fermée se découvre en voyant sa porte. Clé de la visite (D15) : à reprendre à chaque visite.
- **Seules portes du jeu** (06/12/2026, générateur version 12) : la porte de la salle de l'idole (clé ancienne) et les portes de sortie (clé des sorties). La salle de l'idole est fermée sur toutes ses entrées, et aucune autre porte n'existe : plus de porte à levier ni de porte « décorative ». Les verrous intermédiaires (difficultés 2 à 5) sont des herses de pics baissées par une dalle de pression. Les leviers restent gérés pour les temples déjà sauvegardés.
- **Entrée bouchée à l'alarme** (06/12/2026, générateur version 13) : dès que le chat prend l'idole, un rocher tombe devant l'entrée (tas de rochers et nuage de poussière). Il faut sortir par une porte de sortie, avec la clé des sorties. La validation (V8) garantit qu'une sortie reste atteignable après tous les éboulements.


# SAVE_SYSTEM — Spécification de la sauvegarde locale
## L'AVENTURIER

Version : 0.1 (Mission 00). Statut : proposition technique.

**Décision ferme** : sauvegarde exclusivement locale. Aucun compte, aucun cloud, aucune synchronisation, aucun serveur. Le jeu est entièrement jouable hors ligne. Les classements futurs ne conditionnent jamais la sauvegarde.

---

## 0. État de l'implémentation (Mission 05, 03/12/2026)

| Élément | Implémentation |
|---|---|
| Format | **Codec maison** (`src/save/codec.lua`) : texte, clés triées, analyseur dédié (aucun `load`). Option JSON écartée. |
| Stockage | `src/save/store.lua` : emplacements A/B, séquence, SHA-256 (`love.data.hash`), relecture de vérification, 2 essais d'écriture. |
| Fichiers | `save/profile_A|B.sav` (partie), `save/suspend_A|B.sav` (reprise), `save/settings_A|B.sav` (réglages, au lieu de `settings.cfg` : même robustesse), `save/backups/profile_<séquence>.sav`, `save/corrupted/*.bad`. |
| Secours | 3 copies les plus récentes, créées à la nouvelle partie et en quittant un temple. La copie « jalon » quotidienne (§5) n'est **pas** implémentée (à décider). |
| Quarantaine | 5 fichiers les plus récents. |
| Migrations | `src/save/migrations.lua` (format courant : 1) ; testée avec une migration fictive v1 → v2. |
| Temples | Structure stockée compressée (`src/save/temple_codec.lua`) : jamais régénérée (test dédié). Cases explorées : masque compressé. |
| Reprise | Instantané à usage unique : sauvegardé toutes les 30 s, à l'ouverture de la pause, à la perte de focus et à la fermeture ; reprise en exploration uniquement (l'évasion viendra en Mission 08). |
| Interface | Écran titre : Continuer (reprend l'instantané s'il existe), Nouvelle partie (confirmation ; l'ancienne partie reste en secours). Le menu « Restaurer une sauvegarde » (§5) est prévu en Mission 11. |
| Tests | 21 tests (codec, stockage, corruption, migrations, profil) ; scénario LÖVE vérifié : fermeture brutale → reprise exacte ; fichier tronqué → repli + quarantaine. |

---

## 1. Exigences

| # | Exigence |
|---|---|
| S1 | Reprendre une partie interrompue (y compris un run en cours). |
| S2 | Conserver les temples découverts : seeds, structures, état. |
| S3 | Conserver les sorties et destinations découvertes (carte du monde). |
| S4 | Conserver reliques, secrets, records personnels, or total, médailles. |
| S5 | Restaurer une sauvegarde précédente en cas de corruption. |
| S6 | Écriture atomique (ou équivalent) : une coupure pendant l'écriture ne détruit jamais la dernière sauvegarde valide. |
| S7 | Validation, versionnage, migration, sauvegarde de secours. |
| S8 | Aucune exécution de code issu d'un fichier de sauvegarde. |

## 2. Contraintes de LÖVE

- `love.filesystem` n'écrit que dans le dossier de sauvegarde de l'application (`t.identity`).
- `love.filesystem.write` **remplace entièrement** le fichier : une interruption pendant l'écriture peut laisser un fichier tronqué.
- `love.filesystem` **ne propose pas de fonction de renommage**. `os.rename` existe mais prend des chemins natifs complets (via `getSaveDirectory()`), et son comportement varie selon le système (sous Windows, le renommage échoue si la destination existe). **On n'utilisera donc pas le renommage** comme mécanisme d'atomicité.
- Outils disponibles dans LÖVE 11.5 : `love.data.hash` (SHA-256), `love.data.compress`/`decompress` (zlib), `love.data.encode` (base64). Si le projet migre un jour vers 12.0, `love.data.hash` y attend un type de conteneur en premier argument.

## 3. Stratégie : double emplacement A/B + séquence + empreinte

### 3.1 Principe
Au lieu d'écrire « fichier temporaire puis renommage », on alterne entre **deux fichiers** :
```
save/profile_A.sav
save/profile_B.sav
```
- Chaque écriture va dans l'emplacement **le plus ancien** (ou invalide), jamais dans celui qui contient la dernière sauvegarde valide.
- Chaque fichier contient un **numéro de séquence** croissant et une **empreinte SHA-256** du contenu.
- Au chargement : lire les deux, valider, garder le **valide de plus grande séquence**.
- Si l'écriture est interrompue, le fichier en cours d'écriture est invalide (empreinte fausse ou fichier tronqué) et l'autre emplacement reste intact → **S6 satisfaite sans renommage**.

### 3.2 Procédure d'écriture
```
1. données   = progression:to_table()            -- tables simples uniquement
2. schema.validate(données)                      -- refuse d'écrire un état incohérent
3. corps     = codec.encode(données)
4. entête    = { magic="AVTR", format=SAVE_FORMAT_VERSION, game=GAME_VERSION,
                 seq=dernier_seq+1, time=os.time(), size=#corps,
                 sha256=love.data.hash("sha256", corps) en hexadécimal }
5. cible     = emplacement ≠ celui de dernier_seq
6. love.filesystem.write(cible, entête_encodée .. "\n" .. corps)
7. relecture de vérification : read(cible) → décodage → empreinte identique ?
      oui → dernier_seq = seq ; succès
      non → journaliser, réessayer une fois, puis signaler l'échec (l'autre emplacement reste valide)
```

### 3.3 Procédure de chargement
```
pour chaque emplacement (A, B) :
  lire → séparer entête/corps → vérifier magic, taille, sha256
  → décoder → migrer si format < actuel → schema.validate
classer les emplacements valides par seq décroissante
  → utiliser le premier
  → si aucun valide : essayer les sauvegardes de secours (§5), de la plus récente à la plus ancienne
  → si rien : proposer une nouvelle partie, SANS supprimer les fichiers existants (quarantaine)
format > actuel (sauvegarde d'une version future du jeu) : refuser le chargement, ne rien écraser, avertir.
```

### 3.4 Quarantaine
Un fichier invalide n'est jamais supprimé automatiquement. Comme il n'y a pas de renommage, on **copie** son contenu brut vers `save/corrupted/<horodatage>_<nom>.bad` (écriture d'un nouveau fichier), puis l'emplacement peut être réutilisé par une prochaine écriture. Le nombre de fichiers en quarantaine est limité (ex. 5 plus récents) **[PROPOSÉ ; suppression des plus anciens = à valider]**.

## 4. Format

### 4.1 Encodage [PROPOSÉ]
- **Texte**, lisible pour le débogage, produit par un **codec maison** (`save/codec.lua`) qui ne gère que : `nil`, booléens, nombres (entiers et flottants finis), chaînes, tableaux, tables à clés chaînes.
- Décodage par un analyseur dédié, **jamais `load`/`loadstring`** (S8).
- Clés écrites **triées** → sortie déterministe (facilite les comparaisons et les tests).
- Alternative : JSON via `rxi/json.lua` (MIT). Décision à prendre en Mission 05 ; le reste de la spécification ne change pas.
- Les grosses données binaires (grilles de tuiles, masques d'exploration) sont stockées sous forme `base64(zlib(octets))`.

### 4.2 Fichiers

| Fichier | Contenu | Fréquence d'écriture |
|---|---|---|
| `save/profile_A.sav`, `save/profile_B.sav` | Progression complète (A/B) | Fin de run, entrée/sortie de temple, découverte majeure, menu |
| `save/suspend_A.sav`, `save/suspend_B.sav` | Instantané d'un run en cours (§6) | Mise en arrière-plan, pause, points de contrôle |
| `save/backups/profile_<seq>.sav` | Copies de secours | Voir §5 |
| `settings.cfg` | Réglages (volumes, commandes) | À la modification |
| `save/corrupted/*.bad` | Quarantaine | En cas d'échec de validation |

Les réglages sont séparés : une corruption de la progression ne doit pas réinitialiser les réglages, et inversement.

**Un seul profil** au lancement **[PROPOSÉ]** ; la structure (`profile_*`) permet d'ajouter des emplacements plus tard.

### 4.3 Schéma de la progression (v1, indicatif)
```lua
{
  format = 1,
  world = {
    world_seed = 123456789,
    current_node = "n12",
    nodes = {                                  -- tableau trié par id
      { id="n12", state="visited", temple_key="n12" },
      { id="n13", state="known" },             -- connu par une sortie découverte
    },
    edges_discovered = { {from="n12", exit=2, to="n13"} },
  },
  temples = {                                  -- un par temple généré
    {
      key = "n12",
      seed = 987654321, generator_version = 1,
      biome = "jungle", difficulty = 2,
      w = 64, h = 64,
      tiles = "<base64 zlib>",                 -- structure figée
      entities = { ... },                      -- liste triée par id
      explored = "<base64 zlib bitmask>",
      exits_discovered = { 1, 2 },
      secrets_found = { "s3" },
      chests_opened = { "c1", "c4" },
      relics_taken = { "r2" },
      artifact_taken = true,
      best = { medal="silver", score=7420,
               by_exit = { ["1"] = { escape_time=83.4, score=7420 } } },
    },
  },
  progression = {
    gold_total = 1530,
    relics = { "r2", "r7" },                   -- ids du catalogue
    garments = { "short" },                    -- vêtements portés par le chat (data/garments.lua, 07/12/2026)
    stats = { runs=14, escapes=9, deaths=5 },
  },
  meta = { play_time = 5321.5, created = 1764600000 },
}
```
Le schéma définitif est fixé en Mission 05 et documenté dans `save/schema.lua`.

### 4.4 Taille estimée
Un temple de 96×96 cases = 9 216 octets de tuiles avant compression ; après zlib et base64, quelques kilo-octets. Avec 40 temples, la sauvegarde complète reste de l'ordre de quelques centaines de kilo-octets : compatible avec une écriture complète à chaque sauvegarde. À mesurer (si l'écriture dépasse ~50 ms sur mobile, envisager un fichier par temple).

## 5. Sauvegardes de secours

- Après chaque fin de run réussie (ou au plus une fois toutes les N minutes), copie de la progression valide dans `save/backups/profile_<seq>.sav`.
- Rotation : conserver les **3 plus récentes** + **1 sauvegarde « jalon »** par jour de jeu sur les 3 derniers jours **[PROPOSÉ]**.
- Menu « Restaurer une sauvegarde » (réglages) : liste des secours avec date et résumé (temples, reliques, or). Restaurer = écrire ce contenu comme nouvelle séquence A/B (aucun fichier n'est détruit).

## 6. Reprise d'un run interrompu (suspension)

- Sur mobile, le système peut tuer l'application en arrière-plan. Pour S1, un **instantané du run** est écrit dans `suspend_A/B.sav` lors de `love.focus(false)`, `love.visible(false)`, de l'ouverture de la pause et de `love.quit`.
- **Constat Mission 01 (Android, LÖVE 11.5, 02/12/2026)** : `love.focus(false)` est bien reçu au passage en arrière-plan, puis la boucle est bloquée jusqu'au retour (`love.focus(true)`). L'instantané peut donc être écrit sur `focus(false)`. Par prudence (le système peut tuer l'application sans préavis dans d'autres cas : manque de mémoire, plantage), il est aussi écrit **périodiquement pendant le run** (proposition : toutes les 15–30 s et à chaque découverte notable).
- Contenu : clé du temple, phase (exploration/évasion), position et santé du joueur, charges d'accessoires, chrono restant, état des créatures et pièges, collectes du run non encore validées, état des effondrements.
- Au lancement : si un instantané valide existe → proposer « Reprendre le temple ».
- **Usage unique [PROPOSÉ]** : l'instantané est invalidé (marqué consommé par une nouvelle écriture) dès la reprise, pour éviter la triche par rechargement. Une reprise de l'évasion se fait en pause, avec un court délai avant de relancer le chrono.
- Si l'instantané est invalide ou incompatible : le run est considéré comme abandonné (or conservé selon D17), la progression reste intacte.
- Simplification possible pour le prototype : suspension seulement en exploration, et reprise de l'évasion depuis la prise de l'artefact **[À DÉCIDER]**.

## 7. Versionnage et migrations

- `SAVE_FORMAT_VERSION` (entier) dans l'entête et dans les données.
- `save/migrations.lua` : liste ordonnée `migrations[n] = function(data) ... return data end` qui transforme v(n) en v(n+1).
- Au chargement : appliquer successivement toutes les migrations de `format` jusqu'à la version courante, puis valider.
- Après migration réussie, la sauvegarde suivante est écrite au nouveau format ; une **copie de secours** de l'ancienne version est faite avant toute migration.
- Chaque migration a un **test** avec un fichier d'exemple de l'ancienne version (`tests/fixtures/save_v1.sav`…).
- `generator_version` est indépendant : les structures des temples étant stockées, les migrations de format n'ont pas à régénérer les temples.

## 8. Validation (`save/schema.lua`)

- Types et présence des champs obligatoires.
- Bornes : seeds entières 32 bits, tailles de grille dans les limites, or ≥ 0, identifiants de reliques présents dans le catalogue.
- Cohérence : `current_node` existe ; chaque temple référencé par un nœud existe ; longueur décompressée des tuiles = `w × h`.
- En cas d'anomalie **non critique** (ex. relique inconnue après une mise à jour) : correction et journalisation plutôt que rejet ; anomalie **critique** : rejet → emplacement suivant.

## 9. Moments de sauvegarde

| Moment | Fichier |
|---|---|
| Création de partie | profile |
| Première génération d'un temple (avant d'y jouer) | profile |
| Fin de run (succès, échec, abandon) | profile + backup éventuelle ; invalidation de suspend |
| Découverte d'une sortie / d'un secret / d'une relique en cours de run | suspend (la progression est validée en fin de run selon les règles D08) |
| Pause, perte de focus, arrière-plan | suspend (+ profile si hors run) |
| Modification des réglages | settings.cfg |

Les écritures sont faites **hors de la boucle de rendu critique** quand c'est possible (ex. pendant l'écran de résultat). Une écriture en thread (`love.thread`) est envisageable si les mesures montrent un à-coup visible **[à mesurer]**.

## 10. Classements futurs : séparation

- Aucun champ réseau obligatoire dans la sauvegarde.
- Si les classements sont ajoutés : un fichier distinct (`online.cfg` : consentement, identifiant anonyme, file d'envoi) dont l'absence ou la corruption n'a aucun effet sur la progression.
- Remarque : une sauvegarde locale modifiable ne permet pas de garantir l'intégrité des scores en ligne. L'anti-triche est un sujet à part entière, hors périmètre de la sauvegarde.

## 11. Tests requis (Mission 05)

- Aller-retour encode/décode sur des données de référence (égalité stricte).
- Fichier tronqué à 0 %, 50 %, 99 % → chargement de l'autre emplacement.
- Empreinte modifiée, `magic` incorrect, format futur → comportements attendus.
- Les deux emplacements corrompus → récupération depuis les secours.
- Interruption simulée entre l'écriture et la vérification.
- Migration v1 → v2 sur un fichier d'exemple.
- Sur appareil Android : tuer l'application pendant un run, puis relancer → reprise proposée.

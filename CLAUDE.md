# CLAUDE.md — Règles permanentes du projet « MOUSTACHE ET LA PATTE DU DESTIN » (anciennement L'AVENTURIER)

Ce fichier est lu au début de chaque session de développement. Il prime sur toute habitude par défaut.
La documentation de référence se trouve dans `00_DOCUMENTATION/`. En cas de conflit entre un document et ce fichier, ce fichier l'emporte ; signaler le conflit.

## 1. Identité du projet

- Jeu : **Moustache et la patte du destin** (titre fixé le 14/12/2026, anciennement « L'AVENTURIER ») — aventure / exploration / labyrinthes / trésors / évasion. Le héros est un chat aventurier nommé **Moustache**. Le dossier de sauvegarde garde l'identité technique `laventurier` (ne pas la changer).
- Technologie : **LÖVE 11.5 / Lua (LuaJIT 2.1)** sur toutes les plateformes (PC et Android en 11.5). Ne pas utiliser d'API propre à LÖVE 12.0 (préversion envisagée le 01/12/2026 puis écartée le 02/12/2026).
- Solo uniquement. Vue de dessus permanente. Pixel art rétro 16 bits.
- **Mobile First**, orientation **paysage uniquement**. Objectif 60 FPS.
- Plateformes : Windows, Linux, macOS, Android, iOS (iOS : faisabilité à confirmer, voir `PLATFORM_SPECIFICATION.md`).

## 2. Interdits absolus (ne jamais réintroduire)

Multijoueur (toute forme) · défis quotidiens · boutique · achats d'équipement · microtransactions · arbre de compétences · gardiens / boss · dialogues complexes · événements narratifs aléatoires · inventaire volumineux · roue de sélection d'accessoires · mode portrait · sauvegarde cloud / comptes joueurs / synchronisation distante · musique commerciale · rendu 3D ou style réaliste.

## 3. Règles de jeu non négociables

- Pas de compte à rebours pendant l'exploration. Le compte à rebours démarre **uniquement** à la récupération de l'artefact principal.
- Un temple découvert **n'est jamais régénéré** : sa seed, sa structure et son état sont persistés.
- Trois accessoires maximum : Sablier, Torche, Antidote. La clé ancienne est automatique, sans bouton.
- Un seul bouton contextuel d'interaction.
- Les pièges doivent être identifiables (visuel ou son) avant d'être dangereux.
- Pas de combat complexe : observation, évitement, anticipation.
- Les pièces d'or sont conservées même en cas d'échec.
- Les règles marquées « À DÉCIDER » dans `GAME_RULES.md` ne doivent pas être tranchées dans le code sans validation humaine : utiliser une valeur de configuration provisoire clairement marquée.

## 4. Règles d'architecture

- Respecter les couches décrites dans `ARCHITECTURE.md`. Sens des dépendances : `core` ← `platform`/`input`/`audio`/`save` ← `game` ← `ui`/`render`.
- **`src/gen/` est du Lua pur** : aucun appel à `love.*`, testable hors LÖVE avec LuaJIT.
- **Déterminisme de la génération** :
  - PRNG maison (`src/core/rng.lua`), jamais `math.random` ni `love.math.random` dans la génération.
  - Jamais `pairs()` pour un parcours dont l'ordre influence le résultat : utiliser des tableaux indexés triés.
  - Arithmétique entière dans la génération ; pas de flottants dans les décisions.
  - Toute modification du générateur incrémente `GENERATOR_VERSION`.
- La logique de jeu n'appelle pas `love.graphics`. Le rendu ne modifie pas l'état du jeu.
- La logique de jeu lit des **actions** (`move_x`, `move_y`, `interact`, `item_1..3`, `pause`), jamais directement des touches ou des touches tactiles.
- Les fonctionnalités en ligne futures sont isolées dans `src/online/`, désactivées par défaut, et **ne doivent jamais** être appelées par `save/` ni bloquer le jeu.
- Pas de modules vides créés « pour plus tard ». Un module n'existe que s'il contient du code utile.

## 5. Règles de sauvegarde

- Sauvegarde **exclusivement locale**, via `love.filesystem`.
- Écriture en double emplacement A/B + numéro de séquence + empreinte SHA-256 (`love.data.hash`). Jamais d'écrasement de l'unique copie valide.
- Ne jamais charger une sauvegarde avec `load`/`loadstring` (pas d'exécution de code issu d'un fichier).
- Toute modification du schéma incrémente `SAVE_FORMAT_VERSION` et ajoute une migration testée.
- Ne jamais supprimer un fichier de sauvegarde corrompu : le mettre en quarantaine.

## 6. Mobile

- Multitouch obligatoire : chaque contrôle tactile capture **un identifiant tactile** et l'ignore pour les autres contrôles.
- Ignorer les événements souris émulés à partir du tactile (`istouch == true`).
- Respecter `love.window.getSafeArea()` pour toute l'interface.
- Sauvegarder sur `love.focus(false)` / `love.visible(false)` ; ne pas compter sur `love.quit` sur mobile.
- Mettre le jeu en pause automatiquement en cas de perte de focus.
- Zones tactiles : taille minimale ≈ 9 mm physiques (voir `MOBILE_CONTROLS.md`).
- Toute fonctionnalité tactile doit être vérifiée sur un smartphone réel avant d'être déclarée terminée.

## 6 bis. Tests automatiques
- Les modules en Lua pur (`input/virtual_stick`, `input/actions`, `game/*`, plus tard `gen/*`, `save/*`) ont des tests dans `tests/`. Commande : `luajit tests/run.lua` depuis la racine. Tous les tests doivent passer avant de livrer.

## 7. Rendu pixel art

- `love.graphics.setDefaultFilter("nearest", "nearest")`.
- Mise à l'échelle **entière** du monde ; vue logique de taille variable (voir `ART_DIRECTION.md`).
- Tuiles 16×16 (proposition à valider). Tilesets modulaires, pas de grandes images fixes.
- `SpriteBatch` pour les tuiles ; éviter les allocations par image (pression GC).

## 8. Méthode de travail

- Versionnage Git : un commit par mission validée par l'utilisateur, message `Mission NN : <résumé>`. Ne jamais versionner `build/` ni les fichiers `.love`.
- Travailler mission par mission (`ROADMAP.md`). **Ne jamais commencer la mission suivante sans validation explicite de l'utilisateur.**
- Examiner l'existant avant toute modification. Ne supprimer aucun fichier sans autorisation.
- Ne pas télécharger ni intégrer d'assets définitifs. Placeholders uniquement, clairement nommés `placeholder_*`.
- Ne pas ajouter de dépendance tierce sans justification écrite et validation. Bibliothèques autorisées : licences permissives (MIT, zlib, BSD), copiées dans `lib/` avec leur licence.
- Signaler clairement hypothèses et incertitudes. Ne pas affirmer une compatibilité plateforme non testée.
- Mettre à jour la documentation concernée quand une décision est validée.
- Code et commentaires : identifiants en anglais, commentaires et documentation en français.
- Conventions Lua : `local` partout, modules retournant une table, `snake_case` pour fonctions/variables, `PascalCase` pour les « classes », pas de variables globales (sauf `love`).

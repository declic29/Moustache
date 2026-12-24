# Faire tester le jeu sur Android (24/12/2026)

Dépôt GitHub : https://github.com/declic29/Moustache

## Ce qui se passe à chaque `git push`

Le fichier `.github/workflows/android.yml` lance sur GitHub, à chaque envoi sur la branche principale :

1. les tests du jeu (`luajit tests/run.lua`) : si un test échoue, rien n'est publié ;
2. la fabrication de `moustache.love` (main.lua, conf.lua, src, data, assets) ;
3. la fabrication de l'application Android tout-en-un `moustache-debug.apk` (LÖVE 11.5 + le jeu,
   nom « Moustache », icône `android/res`, identifiant `com.oxygame.moustache`) ;
4. la publication des deux fichiers dans **Releases → « Moustache — version de test »** (lien public,
   remplacé à chaque envoi).

Durée : environ 10 minutes. Suivi : onglet **Actions** du dépôt (rond jaune = en cours, vert = réussi,
rouge = échec : cliquer pour voir l'étape fautive).

## Envoyer le jeu à des amis

Lien à partager : https://github.com/declic29/Moustache/releases/tag/test

Sur le téléphone Android :

1. ouvrir le lien, toucher `moustache-debug.apk` pour le télécharger ;
2. ouvrir le fichier téléchargé ; Android demande d'autoriser l'installation depuis le navigateur
   (« sources inconnues ») : accepter ;
3. installer, puis lancer « Moustache ».

Pour une nouvelle version : réinstaller par-dessus, les parties sont gardées (même identifiant).

## Limites

- L'APK est signé avec une clé de test (« debug ») : parfait pour des testeurs, pas pour le Play Store
  (il faudrait une clé de publication et un fichier `.aab`).
- iPhone : pas d'installation directe possible sans Mac, Xcode et compte développeur Apple.
- Icône : `_sources/android/make_icon.py` (tête de Moustache sur un rond vert cerclé d'or).

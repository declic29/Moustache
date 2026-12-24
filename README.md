<p align="center">
  <img src="assets/gfx/title_logo.png" alt="Moustache et la Patte du Destin" width="620">
</p>

<p align="center">
  <b>Un jeu d'aventure en pixel art 16 bits : un chat explorateur, des temples qui s'écroulent<br>
  et un sceptre légendaire caché au cœur d'une pyramide.</b>
</p>

<p align="center">
  <a href="https://github.com/declic29/Moustache/releases/tag/test"><img alt="Télécharger pour Android" src="https://img.shields.io/badge/T%C3%A9l%C3%A9charger-Android%20(APK)-3DDC84?style=for-the-badge&logo=android&logoColor=white"></a>
  <a href="https://github.com/declic29/Moustache/releases/tag/test"><img alt="Télécharger pour Windows" src="https://img.shields.io/badge/T%C3%A9l%C3%A9charger-Windows-0078D6?style=for-the-badge&logo=windows&logoColor=white"></a>
  <a href="https://love2d.org/"><img alt="Fait avec LÖVE 11.5" src="https://img.shields.io/badge/Fait%20avec-L%C3%96VE%2011.5-E74A99?style=for-the-badge"></a>
  <a href="https://github.com/declic29/Moustache/actions/workflows/android.yml"><img alt="Fabrication Android" src="https://github.com/declic29/Moustache/actions/workflows/android.yml/badge.svg"></a>
</p>

<p align="center">
  <img src="00_DOCUMENTATION/captures/titre.jpg" alt="Écran titre" width="820">
</p>

---

## 🐾 L'histoire

Moustache, chat aventurier au chapeau de cuir, part à la recherche de la **Patte du Destin**, un sceptre
légendaire. De la jungle aux souterrains, puis jusqu'aux sables d'Égypte, il explore des temples
**jamais deux fois les mêmes** : il y trouve des trésors, déjoue les pièges, puis s'enfuit avant que tout
ne s'écroule sur lui.

## 🗺️ Le jeu

- **3 mondes, 18 temples** : la jungle, le Souterrain et l'Égypte. Chaque monde a 5 temples et un
  temple bonus caché, qui apparaît quand on a réuni les 5 fragments de carte du monde.
- **Des labyrinthes générés** : salles, couloirs, passages secrets, dalles qui ouvrent les salles au
  trésor, coffres, clés et portes, tout change d'une partie à l'autre.
- **L'évasion** : dès que l'artefact est pris, le temple s'effondre. Il faut retrouver la sortie avant
  la fin du compte à rebours.
- **Des créatures et des pièges** : serpents, araignées, squelettes, scorpions, momies, piranhas,
  flammes, pics…
- **Des surprises** : un écureuil qui danse, un coffre qui s'enfuit en courant, une momie qui fait le
  signe de la victoire en sortant de son sarcophage…
- **La garde-robe de Moustache** : tenues et équipements trouvés dans les temples, chacun avec son
  pouvoir (ne plus craindre les flammes, gagner du temps pour s'échapper…).
- **L'étagère des artefacts** : chaque temple réussi y dépose son trésor.
- **Le marché** : un marchand grenouille vend, contre les pièces ramassées, antidotes, vies, sablier
  d'or, boussole magique et carte magique.
- **La grande finale** : le Cœur de la Pyramide, ses quatre leviers à baisser dans le bon ordre, et le
  sceptre patte de chat.

## 📸 Captures

<table>
  <tr>
    <td><img src="00_DOCUMENTATION/captures/jungle.jpg" alt="Un temple de la jungle"></td>
    <td><img src="00_DOCUMENTATION/captures/egypte.jpg" alt="Un temple d'Égypte"></td>
  </tr>
  <tr>
    <td align="center"><i>Un temple de la jungle</i></td>
    <td align="center"><i>Un temple d'Égypte</i></td>
  </tr>
  <tr>
    <td><img src="00_DOCUMENTATION/captures/carte_egypte.jpg" alt="La carte d'Égypte"></td>
    <td><img src="00_DOCUMENTATION/captures/marche.jpg" alt="Le marché"></td>
  </tr>
  <tr>
    <td align="center"><i>La carte d'Égypte et la pyramide finale</i></td>
    <td align="center"><i>Le marché du marchand grenouille</i></td>
  </tr>
  <tr>
    <td><img src="00_DOCUMENTATION/captures/pyramide.jpg" alt="Le Cœur de la Pyramide"></td>
    <td><img src="00_DOCUMENTATION/captures/fin.jpg" alt="L'écran de fin"></td>
  </tr>
  <tr>
    <td align="center"><i>Le Cœur de la Pyramide : les leviers et l'escalier</i></td>
    <td align="center"><i>Le repos bien mérité</i></td>
  </tr>
</table>

## 📱 Jouer

### Sur Android

1. Sur le téléphone, ouvrir la page **[Releases → version de test](https://github.com/declic29/Moustache/releases/tag/test)**.
2. Télécharger `moustache-debug.apk` et l'ouvrir.
3. Autoriser l'installation depuis une source inconnue, puis lancer **Moustache**.

Le jeu se joue en paysage, au doigt (joystick et boutons à l'écran) ou avec une manette Bluetooth.
Les parties sont gardées quand on installe une nouvelle version par-dessus.

### Sur Windows

1. Sur la page **[Releases → version de test](https://github.com/declic29/Moustache/releases/tag/test)**,
   télécharger `Moustache-Installation.exe`.
2. L'ouvrir et suivre l'assistant d'installation. Il n'a pas besoin des droits d'administrateur, et
   crée les raccourcis sur le Bureau et dans le menu Démarrer.
3. Si Windows affiche « Windows a protégé votre ordinateur », cliquer sur « Informations
   complémentaires » puis « Exécuter quand même » : le jeu n'est pas signé numériquement.

Pour le désinstaller : Paramètres de Windows → Applications.

### Sur ordinateur, avec LÖVE (Windows, macOS, Linux)

1. Installer [LÖVE 11.5](https://love2d.org/).
2. Télécharger le dépôt, puis lancer `love .` dans son dossier. Sous Windows, il suffit aussi de
   glisser le dossier sur `love.exe`.

`moustache.love`, sur la même page Releases, se lance aussi directement avec LÖVE 11.5.

## 🎮 Commandes

| Action | Clavier | Manette |
|---|---|---|
| Se déplacer | Z Q S D (W A S D en QWERTY) ou flèches | Stick gauche ou croix |
| Action (ouvrir, prendre, parler…) | **O** | A |
| Sablier | 1 ou Espace | X |
| Torche | 2 | Y |
| Antidote | **P** | B |
| Pause | Échap | Start |
| Marché (sur la carte) | M | — |

Les boutons de la manette se changent dans le menu **Commandes** de l'écran titre.

## 🛠️ Pour les développeurs

- **Moteur** : [LÖVE](https://love2d.org/) 11.5 (Lua), sans bibliothèque externe.
- **Organisation** : `src/` pour le code (génération des temples, jeu, rendu, scènes), `data/` pour
  les réglages, `assets/` pour les images, sons et polices, `_sources/` pour les originaux et les
  scripts qui les convertissent, `00_DOCUMENTATION/` pour les règles du jeu et la feuille de route.
- **Tests** : `luajit tests/run.lua`.
- **Android et Windows** : à chaque envoi sur `main`, [GitHub Actions](.github/workflows/android.yml)
  lance les tests, fabrique `moustache.love`, l'APK et l'installateur Windows
  ([`tools/windows`](tools/windows/build_windows.sh)), puis les publie dans Releases. Voir
  [PARTAGE_ANDROID.md](00_DOCUMENTATION/PARTAGE_ANDROID.md).

## 🎨 Crédits

- **Création et direction artistique** : déclic29 · **Oxy Game**.
- **Programmation** : avec l'aide de Claude (Anthropic).
- **Sons et musiques** : la provenance et la licence de chaque fichier sont détaillées dans
  [`assets/LICENSES.md`](assets/LICENSES.md). Certaines sont encore à vérifier avant une diffusion
  publique (musiques faites avec Suno, sons venant de Pixabay et de Freesound).

<p align="center">
  <img src="assets/gfx/splash_oxy_game.png" alt="Oxy Game" width="140"><br>
  <sub>Un jeu Oxy Game</sub>
</p>

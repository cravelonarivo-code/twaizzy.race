# Twaizzy Race

Jeu de rallye en 3D pour Android, fait avec **Godot 4.7** (moteur de rendu « Compatibilité »).
Championnat de 4 rallyes × 3 spéciales générées par le code (terre, asphalte, neige et verglas),
météo (pluie, neige, brouillard), nuit avec phares, copilote vocal en français, 4 voitures fictives,
dégâts et assistance entre les spéciales. Direction à l'inclinaison du téléphone.

Gratuit, sans publicité, sans connexion internet, sans collecte de données.

## Arborescence

```
project.godot            réglages du projet (paysage, Jolt, 60 Hz, rendu Compatibilité)
export_presets.cfg       préréglage d'export Android (com.twaizzy.race, Android 10+)
scenes/main.tscn         scène unique : tout le reste est construit par le code
scripts/core/            game.gd (autoload : réglages, progression, sauvegarde), main.gd (navigation)
scripts/data/            voitures (cars.gd) et rallyes/spéciales/pilotes IA (rallies.gd)
scripts/track/           génération du tracé, des notes et du relief (stage_builder.gd), décor 3D (stage_world.gd)
scripts/car/             physique de la voiture (rally_car.gd), modèle 3D (car_model.gd), son moteur (engine_audio.gd)
scripts/race/            déroulement d'une spéciale, HUD, caméra, copilote, météo, commandes, pilote automatique de test
scripts/ui/              menus et commandes tactiles
shaders/                 route et terrain
audio/copilote/          (vide) enregistrements optionnels du copilote, voir plus bas
store/                   fiche Play Store, icône 512, image de présentation, captures, politique de confidentialité
tools/                   scripts de test et de génération des icônes (non exportés)
```

## Lancer sur PC

Installer Godot 4.7.x, ouvrir le dossier, lancer (F5). Au clavier : flèches, Espace (frein à main),
C (caméra), R (replacer), Échap (pause). Une manette fonctionne aussi.

## Compiler l'APK (test)

1. Dans Godot : *Éditeur → Paramètres de l'éditeur → Export → Android* : indiquer le chemin du SDK Android
   (et Java 17+).
2. *Éditeur → Gérer les modèles d'export* : télécharger les modèles 4.7.x.
3. *Projet → Installer le modèle de compilation Android* (crée le dossier `android/`, ignoré par git).
4. *Projet → Exporter → Android → Exporter le projet*, cocher « Exporter en mode débogage ».

En ligne de commande :

```bash
godot --headless --path . --export-debug Android build/twaizzy-race.apk
```

Installer sur un téléphone branché (débogage USB activé) :

```bash
adb install -r build/twaizzy-race.apk
```

## Clé de signature (publication)

Le Play Store exige un fichier **AAB signé**. La clé ne doit **jamais** être mise dans le dépôt
(`*.keystore` et `*.jks` sont ignorés par git). **Garde-la précieusement avec son mot de passe :
sans elle, tu ne pourras plus publier de mise à jour** (sauf si tu actives la signature d'application
Google Play, recommandée, auquel cas c'est une « clé d'importation » que Google peut réinitialiser).

Créer la clé une seule fois (Java est installé avec Android Studio ou le JDK) :

```bash
keytool -genkeypair -v -keystore twaizzy-release.keystore -alias twaizzy -keyalg RSA -keysize 2048 -validity 10000
```

Puis compiler l'AAB de publication en donnant la clé par variables d'environnement :

```bash
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/chemin/vers/twaizzy-release.keystore
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=twaizzy
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD='ton-mot-de-passe'
godot --headless --path . --export-release Android build/twaizzy-race.aab
```

(Dans `export_presets.cfg`, `gradle_build/export_format=1` produit un AAB, `0` un APK. Le préréglage est
en APK pour les tests : passe-le à 1 pour la publication, ou change-le dans la fenêtre d'export.)

À chaque nouvelle version : augmenter `version/code` (1, 2, 3…) et `version/name` dans le préréglage.

## Publier sur le Play Store

1. Compte développeur Google Play (25 $ une fois) : https://play.google.com/console
2. Créer l'application « Twaizzy Race », langue par défaut français, jeu, gratuit.
3. Remplir la fiche avec `store/fiche_play_store.md` ; images : `store/icone_512.png`,
   `store/image_presentation_1024x500.png`, captures `store/captures/`.
4. Politique de confidentialité : publier `store/politique_confidentialite.html` sur une page web
   publique (GitHub Pages par exemple) et coller l'adresse dans la console.
5. Questionnaires : contenu (classification), public cible, sécurité des données (aucune donnée collectée),
   publicité (non).
6. Les nouveaux comptes personnels doivent d'abord faire un **test fermé avec au moins 12 testeurs
   pendant 14 jours** avant de pouvoir publier en production.
7. Envoyer l'AAB dans *Tests → Test fermé* puis, après la période de test, en *Production*.

## Voix du copilote

Par défaut, le copilote utilise la synthèse vocale française du téléphone (Paramètres Android →
Synthèse vocale ; installer la voix française de Google si besoin). Les notes s'affichent aussi à l'écran.

Pour une vraie voix enregistrée, place dans `audio/copilote/` un fichier par mot (`.ogg`, `.wav` ou `.mp3`).
Le jeu les utilise automatiquement **si tous** sont présents :

| Fichier | Dire | Fichier | Dire |
|---|---|---|---|
| `gauche` | « gauche » | `50` | « cinquante » |
| `droite` | « droite » | `100` | « cent » |
| `epingle` | « épingle » | `150` | « cent cinquante » |
| `1` … `6` | « un » … « six » | `200` | « deux cents » |
| `serre` | « serre » | `250` | « deux cent cinquante » |
| `ouvre` | « ouvre » | `300` | « trois cents » |
| `long` | « long » | `saut` | « saut » |
| `et` | « et » | `bosse` | « bosse » |
| `verglas` | « attention verglas » | `arrivee` | « arrivée, à fond ! » |

Enregistrer chaque mot court, sans blanc au début ni à la fin.

## Problèmes fréquents

- **La voiture ne tourne pas quand on penche le téléphone** : les capteurs doivent être activés dans
  `project.godot` (`input_devices/sensors/enable_accelerometer` et `enable_gravity`, désactivés par défaut
  depuis Godot 4.4). Si le téléphone n'a pas de capteur, le jeu passe tout seul aux flèches à l'écran.
  Dans Réglages, « Calibrer » puis vérifier que le curseur suit l'inclinaison (sinon « Inverser »).
- **Le jeu saccade** : Réglages → Qualité graphique → Basse (la 3D est calculée en plus petite résolution,
  sans ombres ni herbe). « Afficher les FPS » indique le nombre d'images par seconde (60 = parfait).

## Tests automatiques

Le jeu contient un pilote automatique pour tester les spéciales sans téléphone :

```bash
# Spéciale 1 du rallye 1 avec la Vortex, sans fenêtre
godot --headless --fixed-fps 60 --path . -- --autotest --rally=0 --stage=0 --car=vortex
# Captures d'écran (nécessite un affichage, ex. xvfb-run)
godot --rendering-driver opengl3 --path . -- --autotest --rally=2 --stage=1 --touch --shots=/tmp/captures --tag=neige
godot --rendering-driver opengl3 --path . -- --screen=championship --shots=/tmp/captures --tag=menu
```

## Licence et contenus

Tout le contenu (code, voitures, tracés, sons) est original et généré par le code. Les noms de voitures,
rallyes et pilotes sont fictifs.

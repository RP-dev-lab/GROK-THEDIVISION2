# Division 2 — gestionnaire d'équipement

Application de bureau pour enregistrer l'équipement et les armes de **Tom Clancy's The Division 2**, consulter la base de référence du jeu et générer des builds à partir de ce que vous possédez.

Ce n'est pas un outil officiel. Les noms, talents et valeurs appartiennent à Ubisoft et Massive Entertainment.

## Prérequis

- Windows 64 bits (cible prévue). Lazarus avec LCL, par exemple `C:\lazarus\`. Aucun paquet supplémentaire : SQLdb et `TIBConnection` sont livrés avec FPC.
- Firebird SQL 5.0, serveur local. Le compte du service Firebird doit pouvoir créer le fichier `.fdb` à l'emplacement choisi.
- Les chemins ne sont pas codés en dur. L'assistant et `division2.ini` indiquent l'hôte, le port, le fichier, l'utilisateur, le mot de passe et le jeu de caractères `UTF8`.

## Créer la base

1. Copiez `division2.ini.example` vers `division2.ini` à la racine du dépôt ou à côté de l'exécutable.
2. Renseignez le fichier `.fdb` (un chemin que le service Firebird peut écrire) et le mot de passe SYSDBA. Sous Windows, le mot de passe initial est souvent dans `SYSDBA.password` du dossier d'installation, ou `masterkey` sur une vieille installation.
3. Lancez l'application. L'assistant propose **Créer la base et importer** : cela exécute `CREATE DATABASE` puis `sql/migrations/001_schema.sql` et `002_reference.sql`.

En ligne de commande, avec le binaire `dbtool` :

```text
dbtool --config=division2.ini --create --migrate
dbtool --config=division2.ini --counts
```

`isql` peut aussi jouer les scripts une fois la base créée (`isql -ch UTF8 -i sql/migrations/001_schema.sql`). Validez la transaction entre le script de schéma et les insertions : Firebird n'accepte pas d'écrire dans une table créée dans la même transaction non validée. L'application le fait toute seule.

Le mot de passe reste en clair dans le fichier ini. Restreignez les droits du fichier.

## Ouvrir et compiler dans Lazarus

1. Fichier → Ouvrir → `src/division2.lpi`.
2. Le mode de compilation par défaut est **Win64** (widgetset win32 de Lazarus, aucun réglage GTK). L'exécutable sort dans `bin\`, les unités dans `lib\`.
3. L'inspecteur de projet liste les unités et les fiches : fenêtre principale (`uMain`), assistant (`uWizard`), édition d'objet (`uItemEdit`), dialogue texte (`uTextDlg`). Double-cliquez une fiche pour l'ouvrir dans le concepteur.
4. Compiler (Maj+F9).
5. Les tests du moteur : ouvrez `src/tests/test_buildengine.lpi`, ou en console :

```text
fpc -Mobjfpc -Sc -Sh -Fusrc/domain -FUlib/test -FElib/test src/tests/test_buildengine.lpr
lib/test/test_buildengine -a --format=plain
```

Aucun paquet OPM n'est requis.

## Utilisation

- **Inventaire** : chaque ligne est un exemplaire, avec ses rolls (cœur, attributs, mod, talent). Recherche, favori, quantité, export / import JSON.
- **Référence** : armes, pièces, talents, marques, ensembles, compétences.
- **Générateur** : objectif DPS, tank, skill, hybride ou personnalisé ; spécialisation ; source inventaire ou base complète (builds cibles au roll maximum) ; contraintes d'ensemble, de marque, d'exotique ; montre SHD ; groupe. Le détail affiche les bonus actifs, le DPS soutenu estimé et les compétences conseillées.
  - **Réglages avancés…** : pièces, talents et classes d'arme imposés, second ensemble ou marque, couleurs de cœurs, statistiques minimales, exclusions, tirs à la tête, synergie, nombre de builds.
  - **Affiner ce build…** : cocher les pièces à garder, comparer les remplacements, exclure, régénérer.
  - **Profils** : enregistrer et recharger une demande complète.
  - Un build ne contient jamais plus de 2 exotiques : 1 d'armure et 1 arme.
- **Builds** et **Comparaison** : les builds enregistrés gardent une copie des pièces.
- **Outils** : sauvegarde `gbak`, rechargement de la référence, thème sombre (optionnel), langue des noms (français ou anglais).

Les doublons signalent un exemplaire de la même pièce dont chaque roll est inférieur ou égal à un autre. Le recalibrage propose de remplacer l'attribut le moins utile pour l'objectif DPS par un meilleur roll maximum. Les exotiques ne sont pas recalibrés.

## Mettre à jour les données de jeu

Les CSV sont dans `data/reference/` (copie du dépôt [div2hub/game-data](https://github.com/div2hub/game-data), commit `ad478ec`, 27 novembre 2026). Après une mise à jour des CSV :

```text
python3 tools/build_seed.py
```

Cela régénère `sql/migrations/002_reference.sql`. Dans l'application : Outils → Recharger la référence. L'inventaire et les builds enregistrés ne sont pas effacés. Les scripts numérotés dans `sql/migrations/` (dont `003_french_names.sql`) sont appliqués tout seuls au démarrage. Le rechargement de la référence réapplique ensuite `sql/seeds/french_names.sql`.

## Sources et couverture

| Élément | Contenu livré |
| --- | --- |
| Armes | 292 (toutes les familles : FA, fusil, précision, PM, mitrailleuse, pompe, pistolet), nommées et exotiques, dégâts, cadence, chargeur, rechargement, tête, emplacements de mods |
| Équipement | 519 pièces, six emplacements |
| Marques | 38, bonus 1/2/3 pièces chiffrés |
| Ensembles | 30, bonus 2/3 pièces et talent à 4 pièces, talents de gilet et de sac |
| Talents | 386 (arme et armure), texte anglais du jeu, résumé français du profil de calcul, et un nom français quand la source le permet |
| Attributs | plages niveau 40, y compris les valeurs fixes des nommés |
| Mods | mods d'équipement et mods d'arme |
| Compétences et spécialisations | liste et arbres (consultatifs) |
| Saison | le snapshot inclut Y8S4 Spearfall (novembre 2026) : August, Forward Observer, Field General, etc. |

La compilation des CSV est sous [CC BY 4.0](data/reference/LICENSE). Voir `data/reference/NOTICE.md`. [SHD.gg](https://shd.gg/d2) a servi à vérifier la forme du catalogue (marques, ensembles, exotiques), pas à copier le site.

`known_gaps.csv` de cette copie ne contient aucune ligne de donnée manquante. Ce n'est pas une garantie que chaque talent exotique récent est chiffré parfaitement dans le score : voir les limites.

## Limites

- Les mods de compétence (performance mods) ne sont pas dans la source. Les compétences sont listées, pas optimisées slot par slot.
- Les arbres de spécialisation sont consultables. Seul le +1 palier du Technicien entre dans le calcul.
- Les augmentations saisonnières sont en base, pas dans le score.
- Les coefficients de synergie sont des hypothèses du programme, pas des valeurs du jeu (voir `docs/MOTEUR.md`).
- Les profils de talents sont des moyennes (temps d'activation supposé). Ils sont dans `tools/build_seed.py` et expliqués dans `docs/MOTEUR.md`.
- L'interface reste en français. Outils → Langue des pièces choisit l'anglais ou le français pour les noms (armes, pièces, marques, ensembles, talents, attributs, mods, compétences). Le choix est enregistré dans `division2.ini` (`ui/language`, défaut `fr`) et la recherche accepte les deux langues. Si le nom français manque, le nom anglais est affiché. Les talents enregistrés et le calcul restent sur le nom anglais.
- Les noms français viennent de [BDDFr](https://github.com/joint-task-french/BDDFr) (branche `dev`), une compilation communautaire du client français, pas des fichiers officiels d'Ubisoft. Comme BDDFr ne donne pas les noms anglais, les pièces nommées, exotiques et talents qu'on ne peut pas rapprocher automatiquement sont appariés à la main dans `tools/french_aliases.py` (couverture : 499 pièces sur 519, 282 armes sur 292, 361 talents sur 386 ; les objets les plus récents, absents de BDDFr, restent en anglais). Beaucoup d'ensembles gardent leur nom anglais dans le client français. Les mods d'arme ne sont presque pas appariés. `tools/build_french.py` (variable `BDDFR` = dossier du clone BDDFr) écrit `sql/seeds/french_names.sql` et affiche le taux de correspondance.
- **Builds méta** : l'onglet Builds contient les builds DPS méta de la saison en cours (Y8S4 « Spearfall »), préfixés « Méta Y8S4 ». Ils viennent de guides publics (sources et date dans les notes du build, affichées par « Voir »). Les pièces sans attributs précisés reçoivent les meilleurs jets pour l'objectif. `tools/build_meta.py` écrit `sql/seeds/meta_builds.sql`, rejoué au démarrage quand sa révision change (il remplace alors les builds méta, pas les autres).
- Le thème par défaut est le gris système (`clBtnFace`, `ui/theme=standard`). Le thème sombre reste dans Outils et n'est appliqué que si `theme=dark`.
- Les messages Firebird affichés par l'assistant sont convertis depuis l'encodage Windows (cp1252) vers UTF-8. L'assistant crée le dossier du fichier `.fdb` quand le serveur est local.
- La sauvegarde `gbak` demande que `gbak` soit dans le PATH ou renseigné dans `paths/gbak`.

## Vérification

Sur une machine Linux (Ubuntu 24.04) avec FPC 3.2.2, Lazarus 3.0 et Firebird 5.0.4 :

- `lazbuild` compile `src/division2.lpi` (widgetset GTK2).
- `dbtool` crée une base Firebird 5, applique les scripts `001`, `002` et `003`, puis les noms français. Une base qui avait déjà `001` et `002` reçoit `003` au démarrage, sans effacer l'inventaire.
- L'auto-contrôle du générateur sur la base complète renvoie un build (gilet Striker, sac NinjaBike, arme Fafnir dans l'essai DPS).
- Version 1.1, sous Windows 11 avec Lazarus et FPC 3.2.2 et Firebird 5 : l'application Win64 compile, les 21 tests passent, la migration 004 s'applique sur une base existante.
- Version 1.2, même machine : l'application compile, les 31 tests passent, les migrations 004 et 005 s'appliquent sur une copie d'une base existante, les écrans de génération ont été parcourus par un pilote automatique.
- Les tests FPCUnit du moteur couvrent (plafond de critique, bonus de marque, 4 pièces, NinjaBike, Core Exercise, plafond de palier, Glass Cannon, verrouillage, ensemble requis, un seul exotique, doublon, recalibrage, découpage SQL).

La vérification Linux ci-dessus date de la version 1.0. Les changements sont listés dans [CHANGELOG.md](CHANGELOG.md). Le code LCL n'appelle pas d'API Windows spécifique.

## Licence

Le code de l'application est fourni pour votre usage dans ce dépôt. Les données de référence restent sous CC BY 4.0 pour la compilation, et le jeu reste la propriété d'Ubisoft / Massive.

# Architecture

Le programme est découpé en trois couches. L'interface ne calcule pas les builds, et le moteur ne connaît ni Firebird ni la LCL.

## Domaine (`src/domain`)

- `uModels` : pièces, loadouts, demande de build, score.
- `uCatalog` : base de référence en mémoire (marques, ensembles, talents, attributs).
- `uScoring` : agrégation des bonus et formule de dégâts.
- `uOptimizer` : recherche par faisceau, graines d'ensembles, amélioration locale, rolls parfaits pour les builds cibles.
- `uAnalysis` : exemplaires dominés et suggestion de recalibrage.
- `uSqlScript` : découpage des scripts SQL (guillemets et commentaires).

## Données (`src/data`)

- `uConfig` : `division2.ini`, chemins résolus à partir de l'exécutable ou du fichier de config. Aucun chemin utilisateur n'est codé en dur.
- `uDatabase` : `TIBConnection` (SQLdb, livré avec FPC).
- `uMigrate` : scripts `sql/migrations/NNN_*.sql`, table `schema_migrations`.
- `uRepo` : chargement du catalogue, inventaire, builds enregistrés.
- `uExchange` : import / export JSON et CSV de l'inventaire.

## Interface (`src/ui`)

Formulaires LCL (fichiers `.lfm`, libellés français) : accueil, inventaire, référence, générateur, builds, comparaison, assistant. `uBuildView` dessine la fiche d'un build généré (cartes d'équipement et d'armes, totaux, bonus, talents) et l'exporte en PNG. Le thème par défaut est le gris système ; le thème sombre est optionnel. La langue des noms de pièces (`en` / `fr`) est dans `division2.ini`.

## Programmes

| Binaire | Rôle |
| --- | --- |
| `src/division2.lpi` | Application fenêtrée |
| `src/dbtool/dbtool.lpi` | Création, migrations, comptages, auto-contrôle sans interface |
| `src/tests/test_buildengine.lpi` | Tests FPCUnit du moteur |

Sur Windows, ouvrez `src/division2.lpi` dans Lazarus et compilez pour Win64. Le fichier projet ne force pas le système : Lazarus utilise la cible de la machine.

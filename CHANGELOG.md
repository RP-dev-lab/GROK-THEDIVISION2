# Journal des versions

## En cours — armes cohérentes avec l'armure

- L'arme principale suit l'armure : un bonus de marque ou d'ensemble, un attribut ou
  un talent propre à une classe d'arme (ex. Fenris pour les fusils d'assaut) impose
  cette classe, au lieu de la meilleure arme brute (souvent le Nemesis).
- Les résultats proposent d'abord le meilleur build de chaque classe d'arme, puis
  complètent par score : plus de cinq variantes autour de la même arme.
- Nemesis : la charge (environ 1 s, hypothèse) est comptée comme un délai avant
  chaque tir et non plus comme un bonus de dégâts. Son DPS baisse d'environ 45 %.
- Fiche du build : sous chaque talent, une ligne dit s'il profite du build
  (▲ vert), s'il est freiné (▼ orange) ou sans effet (✕ rouge), et pourquoi.

## En cours — noms français et builds méta

### Noms français
- Pièces nommées, exotiques, pièces d'ensemble et de marque, armes nommées et talents :
  appariement à la main avec BDDFr (`tools/french_aliases.py`). Couverture passée de
  273 à 499 pièces sur 519, de 134 à 282 armes sur 292, de 141 à 361 talents sur 386.
- Corrige des talents mal traduits par le rapprochement automatique (Depuis les ombres /
  À la lumière inversés, Max BPM, Un pour tous, Resolved, Flashpoint…).
- Les objets récents absents de BDDFr (Fafnir, Iron Will, Loaded for Bear, Apex Protocol,
  Field General…) restent en anglais.

### Builds méta
- Sept builds DPS méta de la saison Y8S4 « Spearfall » ajoutés à l'onglet Builds
  (Striker, Fureur du chasseur, Iron Will, Ember Engine), avec sources et conseils.
- « Voir » et la comparaison complètent les attributs non précisés par les meilleurs jets.

### Correctif
- `dbtool` compile de nouveau (unité `uTargetPool` manquante).

## En cours — écran du générateur

### Fiche du build
- Le build sélectionné s'affiche en cartes : six pièces puis trois armes, avec
  l'emplacement, la rareté (exotique, nommé, ensemble, haut de gamme), la marque,
  chaque attribut avec sa couleur (rouge, bleu, jaune), sa valeur et son maximum
  quand il n'est pas atteint, les mods et le talent avec sa description.
- Colonne « Totaux » : score et répartition dégâts / tank / compétence / utilité,
  nombre de cœurs de chaque couleur, statistiques clés, bonus de marques et
  d'ensembles (pièces portées sur pièces requises, paliers actifs en clair),
  somme des attributs et liste des talents.
- La colonne passe sous les cartes quand la fenêtre est étroite ; thème sombre pris en charge.
- « Exporter l'image… » enregistre la fiche en PNG.
- L'ancien texte reste dans l'onglet « Détail du calcul ».

### Réglages
- Chaque liste du générateur a un libellé ; les boutons sont regroupés sur une ligne.
- La liste des résultats montre le rang, le score, les cœurs et les pièces maîtresses.

## 1.2 — 16 décembre 2026

Données de jeu inchangées.

### Synergie
- Un talent ne compte que si ses conditions sont réunies : arme requise, statut,
  Pulse, armure bonus, chance de critique, palier de compétence.
- Signalement du critique perdu au-delà du plafond et des bonus de classe d'arme inutilisés.
- Deux compétences conseillées pour chaque build, avec la raison du choix.

### Composition du set
- Réglages avancés : pièces, talents et classes d'arme imposés ; second ensemble
  et seconde marque ; couleurs de cœurs ; statistiques minimales ; exclusions ;
  plafond de tirs à la tête ; poids personnalisés ; nombre et diversité des builds.
- Affiner un build : remplacements classés, pièces à garder, exclusions, régénération.
- Profils de génération (`*.profil`).
- Quand aucun build n'est possible, le programme explique pourquoi.
- Jamais plus de 2 exotiques : 1 d'armure et 1 arme (arme de poing comprise).
- Sur les builds « base complète », la couleur des cœurs libres est choisie.

La migration `005_build_model.sql` mémorise le plafond de tête et l'option de synergie.
La recherche est plus longue : environ 4 à 12 s sur la base complète selon les réglages.

## 1.1 — 16 décembre 2026

Données de jeu inchangées : le commit `ad478ec` de div2hub/game-data (27 novembre 2026)
était toujours le plus récent à cette date.

### Corrections
- Sur un Windows français, une valeur décimale saisie dans la fiche (`8,5` ou `8.5`)
  était enregistrée à 0. L'import JSON tronquait `8,5` à `8`.
- Les mods d'équipement d'une pièce possédée n'étaient pas comptés dans le score,
  et la fiche les proposait avec la valeur 0.
- Le générateur échouait souvent avec un ensemble, une marque ou un exotique requis
  alors qu'un build existait.
- L'arme secondaire et l'arme de poing étaient choisies sans tenir compte du score.
- Un build « tank », « compétence » ou « hybride » était enregistré et recalculé avec
  les poids DPS. L'option « Meilleurs mods d'arme » n'était pas mémorisée
  (migration `004_build_options.sql`).
- Un build enregistré prend les cases cochées au moment de la génération.
- L'import JSON ignore les références inconnues.

### Améliorations
- Le résultat liste les pièces à équiper, leurs attributs et leurs talents.
- Choix de la spécialisation et du nombre de pièces de marque (1 à 3).
- Onglet Builds : voir le détail, supprimer.
- Builds « base complète » : attributs et mods ajustés selon le score réel.
- Onglet Référence : bonus des marques, ensembles et pièces.
- Fiche d'inventaire : toute la base dans la liste, plage de chaque attribut,
  contrôle de la saisie, libellés français.
- `gbak` est trouvé dans le dossier d'installation de Firebird.
- Doublons affichés par nom ; recalibrage selon l'objectif choisi au générateur.

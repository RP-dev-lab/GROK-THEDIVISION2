# Journal des versions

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

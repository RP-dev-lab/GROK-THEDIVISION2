# Moteur de builds

Le score n'est pas le chiffre de dégâts affiché par le jeu. C'est une estimation pour classer des loadouts. Les bonus de marque et d'ensemble (1/2/3 ou 2/3 pièces, talent à 4 pièces) sont lus tels quels dans les données. Les talents sont un profil moyen : valeur de pointe × part du temps où le bonus est supposé actif.

## Formule de dégâts (arme principale)

```
balle = dégâts_de_base
      × (1 + dégâts d'arme)
      × (1 + dégâts du type d'arme)
      × (1 + cibles à découvert)
      × (1 + dégâts à l'armure)
      × (1 + dégâts aux points de vie)
      × produit des amplifications
      × (1 + chance_critique × dégâts_critiques)
      × (1 + (tête_native + tête_bonus) × taux_de_tête)

DPS soutenu = balle × chargeur / (temps_de_tir + rechargement)
```

- Chance de critique plafonnée à 60 %. Les dégâts critiques de base sont 25 %.
- Le taux de tête est une hypothèse de visée, pas une stat du jeu : fusil d'assaut 35 %, fusil 55 %, précision 80 %, PM 22 %, mitrailleuse 28 %, pompe 18 %, pistolet 30 %.
- La cadence, le chargeur et le rechargement modifient le cycle.
- Le talent d'arme ne s'applique qu'à cette arme. Les talents d'armure sont globaux.
- NinjaBike (`Resourceful`) ajoute 1 pièce à chaque marque et chaque ensemble déjà porté.
- Un seul exotique d'armure et un seul exotique d'arme.
- Palier de compétence plafonné à 6. Le Technicien ajoute +1 palier avant le plafond.
- Core Exercise : chaque cœur donne 50 % (80 % avec Inner Core) de la valeur type des deux autres couleurs. Un cœur jaune compte comme 15 % d'efficacité de compétence.

## Montre SHD (case cochée)

Hypothèse d'une montre au niveau 1000, appliquée en entier :

- +10 % dégâts d'arme, +10 % chance critique, +20 % dégâts critiques, +20 % dégâts de tête
- +10 % armure totale, +10 % protection contre les dangers
- +10 % dégâts, hâte, réparation et effets de statut des compétences

## Score

```
score = poids_dps × (DPS / 100 000)
      + poids_tank × (armure_effective / 25 000)
      + poids_skill × puissance_compétence
      + poids_utilité × somme des profils « utility »
```

Objectifs : DPS (1 / 0,05 / 0,05 / 0,05), tank (0,08 / 1 / 0,08 / 0,25), skill (0,08 / 0,08 / 1 / 0,3), hybride (0,4 / 0,3 / 0,3 / 0,15).

L'armure effective tient compte de l'armure totale, d'une partie de l'armure bonus, de la régénération, de la résistance et des dégâts subis amplifiés (Glass Cannon, par exemple).

## Recherche

Pas de produit cartésien des six emplacements.

1. Faisceau de largeur 22. À chaque emplacement, les 6 meilleures pièces parmi un pré-tri de 18.
2. Graine par ensemble : quatre pièces de l'ensemble (gilet et sac en priorité) puis le meilleur complément.
3. Deux passes d'amélioration locale.
4. Choix de l'arme principale, secondaire et de poing parmi les 24 meilleures armes candidates.

Une petite impulsion favorise les ensembles incomplets dans le faisceau. Elle reste inférieure au gain réel du talent à 4 pièces, pour ne pas défaire un ensemble complet.

Les builds « base complète » fabriquent un exemplaire au roll maximum de chaque pièce de référence, avec le talent compatible le plus utile pour l'objectif.

## Ce qui n'est pas simulé

- Arbres de spécialisation (sauf le +1 palier du Technicien).
- Mods de compétence (absents de la source). Les mods d'arme peuvent être estimés par la case « Meilleurs mods d'arme ».
- Augmentations saisonnières.
- Partie précise de chaque talent conditionnel (couvert, distance, alliés). Le profil est une moyenne documentée dans `tools/build_seed.py`.
- Les textes anglais des talents sont ceux du jeu (via la compilation div2hub). L'interface en donne un résumé français du profil de calcul.

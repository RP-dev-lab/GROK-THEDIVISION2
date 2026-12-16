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

## Synergie

Le profil d'un talent est multiplié par un facteur selon le reste du build. Seules
les restrictions de classe d'arme viennent du texte du jeu ; **les autres
coefficients sont des hypothèses du programme**. La case « Tenir compte des
conditions de talents » les désactive.

| Talents | Facteur |
|---|---|
| Dead Man's Hand, On Point | 0 sans fusil ou fusil de précision |
| Headache | 0 sans fusil de précision |
| Opportunistic | 0 sans fusil à pompe ou de précision ; 0,5 si seule la secondaire convient |
| Obliterate | chance de critique / 40, entre 0,3 et 1,25 |
| Wicked, Pressure Point, Symptom Aggravator, Rules of Engagement, Shock and Awe | 1,25 avec une source de statut, sinon 0,85 |
| Spotter, Flatline | 1,4 avec Pulse, sinon 0,8 |
| Intimidate | 1,5 avec une source d'armure bonus, sinon 0,6 |
| Spark, Tech Support, Combined Arms, Kinetic Momentum | 0,6 + 0,2 × palier (3 au plus) |
| Streamline | 1 − 0,2 × palier |
| Concussion | 1,3 avec un fusil de précision, 0,8 hors fusils |

## Contraintes

- Au plus 2 exotiques : 1 d'armure et 1 arme, arme de poing comprise.
- Une pièce imposée, un talent exigé ou une classe d'arme filtrent les candidats.
  Sur un exemplaire « base complète », le talent exigé est posé s'il est compatible.
- Les statistiques minimales ne comptent pas l'arme.
- Une contrainte non remplie pèse bien plus que le score ; un build qui en viole
  une n'est pas affiché.

## Recherche

Pas de produit cartésien des six emplacements.

1. Faisceau de largeur 22. À chaque emplacement, les 6 meilleures pièces parmi un pré-tri de 18.
2. Graine par ensemble : quatre pièces de l'ensemble (gilet et sac en priorité) puis le meilleur complément.
3. Graines par exotique d'armure et par marque (trois pièces).
4. Jusqu'à quatre passes d'amélioration locale, puis échange de deux pièces à la fois sur les deux meilleurs builds. Une contrainte non remplie pèse bien plus que le score.
5. Des graines supplémentaires partent de chaque classe d'arme, pour trouver les builds bâtis autour d'un fusil ou d'un fusil de précision.
6. Choix des armes : chaque candidate est évaluée comme arme tenue en main (40 candidates pour la principale et la secondaire, toutes les armes de poing). La secondaire diffère de la principale.
7. Builds « base complète » seulement : cœurs libres, attributs secondaires, mods et talents réajustés selon le score réel.
8. Les builds affichés diffèrent entre eux du nombre de pièces demandé.

Une petite impulsion favorise les ensembles incomplets dans le faisceau. Elle reste inférieure au gain réel du talent à 4 pièces, pour ne pas défaire un ensemble complet.

Les builds « base complète » fabriquent un exemplaire au roll maximum de chaque pièce de référence, avec le talent compatible le plus utile pour l'objectif.

## Ce qui n'est pas simulé

- Arbres de spécialisation (sauf le +1 palier du Technicien).
- Mods de compétence (absents de la source). Les mods d'arme peuvent être estimés par la case « Meilleurs mods d'arme ».
- Augmentations saisonnières.
- Partie précise de chaque talent conditionnel (couvert, distance, alliés). Le profil est une moyenne documentée dans `tools/build_seed.py`.
- Les textes anglais des talents sont ceux du jeu (via la compilation div2hub). L'interface en donne un résumé français du profil de calcul.

#!/usr/bin/env python3
"""Écrit sql/seeds/meta_builds.sql : les builds DPS méta de la saison en cours.

Les builds sont enregistrés comme des builds sauvegardés (source_mode = 'meta')
qui pointent vers les pièces de référence. L'application complète les
attributs manquants avec les meilleurs jets pour l'objectif à l'ouverture.
Le script est rejouable : il efface les builds méta puis les réinsère, et
l'application ne le relance que si META_REVISION change (voir uMigrate.pas).
"""

from __future__ import annotations

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "sql" / "seeds" / "meta_builds.sql"

# Garder en phase avec MetaRevision dans src/data/uMigrate.pas.
META_REVISION = "meta-y8s4-1"

SLOTS = ("mask", "chest", "backpack", "gloves", "holster", "knees", "primary", "secondary", "sidearm")

BUILDS = [
    {
        "name": "Méta Y8S4 — Striker, Feu de Saint-Elme et Memento",
        "objective": "dps",
        "group": False,
        "spec": "gunner",
        "skills": ("Striker Drone", "Reviver Hive"),
        "slots": {
            "mask": ("gear:mask:strikers-battlegear-mask", ""),
            "chest": ("gear:chest:fenris-group-ab-chest", "Obliterate"),
            "backpack": ("gear:backpack:memento", ""),
            "gloves": ("gear:gloves:strikers-battlegear-gloves", ""),
            "holster": ("gear:holster:strikers-battlegear-holster", ""),
            "knees": ("gear:knees:strikers-battlegear-kneepads", ""),
            "primary": ("weapon:assault-rifle:st-elmos-engine", ""),
            "secondary": ("weapon:shotgun:acs-12", ""),
            "sidearm": ("weapon:pistol:quickstep", ""),
        },
        "notes": (
            "Rang S (divisionbuilds.pro) ; « Default Striker AR » rang S chez lfcarry.com (TU Y8S3.3), "
            "non modifié par Y8S4 selon onlyfarms.gg. Usage : héroïque solo, monde ouvert, Compte à rebours. "
            "Cœurs : surtout rouges (lfcarry : 5 rouges / 2 bleus / 1 jaune, avec une pièce Česká au lieu "
            "du torse Fenris). Attributs : chances de coup critique vers 50-55 %, puis dégâts critiques. "
            "Jeu : l'ACS-12 monte les cumuls Striker en début de combat, puis le Feu de Saint-Elme tient la durée."
        ),
    },
    {
        "name": "Méta Y8S4 — Striker solo (Première floraison, Sheriff)",
        "objective": "dps",
        "group": False,
        "spec": "gunner",
        "skills": ("Crusader Shield", "Decoy"),
        "slots": {
            "mask": ("gear:mask:strikers-battlegear-mask", ""),
            "chest": ("gear:chest:strikers-battlegear-chest", ""),
            "backpack": ("gear:backpack:strikers-battlegear-backpack", ""),
            "gloves": ("gear:gloves:deathgrips", ""),
            "holster": ("gear:holster:strikers-battlegear-holster", ""),
            "knees": ("gear:knees:turmoil", ""),
            "primary": ("weapon:assault-rifle:first-bloom", ""),
            "secondary": ("weapon:shotgun:sheriff", ""),
        },
        "notes": (
            "Source : onlyfarms.gg, guide mis à jour le 16/12/2026 pour Y8S4 « Spearfall ». "
            "Héroïque et légendaire en solo. Deux ou trois cœurs bleus, le reste rouge. "
            "Repères (feuille Y8S3) : protection par élimination 329 000, protection contre les élites 12 %, "
            "chances de critique 59 %, dégâts critiques 119 %. Le Sheriff gagne un mod exotique (+15 % de "
            "chances de critique). Le guide cite aussi le FM Vitesse supérieure (Gear Shift) : "
            "le Sheriff étant une arme principale, il prend ici la place d'arme secondaire. Bouclier balistique en solo."
        ),
    },
    {
        "name": "Méta Y8S4 — Striker blindé (Ratel, Memento)",
        "objective": "dps",
        "group": False,
        "spec": "gunner",
        "skills": ("Reviver Hive", "Crusader Shield"),
        "slots": {
            "mask": ("gear:mask:strikers-battlegear-mask", ""),
            "chest": ("gear:chest:strikers-battlegear-chest", ""),
            "backpack": ("gear:backpack:memento", ""),
            "gloves": ("gear:gloves:deathgrips", ""),
            "holster": ("gear:holster:strikers-battlegear-holster", ""),
            "knees": ("gear:knees:strikers-battlegear-kneepads", ""),
            "primary": ("weapon:assault-rifle:the-ratel", ""),
        },
        "notes": (
            "Source : xboosty.com, guide Spearfall du 26/11/2026 (version « Armored »). "
            "Solo, jeu à couvert. Le guide met tous les cœurs en protection (bleus) ; "
            "variante Belstone : torse Everyday Carrier et gants libres, cœurs rouges sauf torse et holster. "
            "Spécialisation au choix (Artilleur proposé ici), deuxième compétence non précisée."
        ),
    },
    {
        "name": "Méta Y8S4 — Fureur du chasseur, Scorpio et Memento",
        "objective": "dps",
        "group": False,
        "spec": "firewall",
        "skills": ("Striker Shield", "Banshee Pulse"),
        "slots": {
            "mask": ("gear:mask:hunters-fury-mask", ""),
            "chest": ("gear:chest:sokolov-concern-chest", "Intimidate"),
            "backpack": ("gear:backpack:memento", ""),
            "gloves": ("gear:gloves:hunters-fury-gloves", ""),
            "holster": ("gear:holster:hunters-fury-holster", ""),
            "knees": ("gear:knees:hunters-fury-kneepads", ""),
            "primary": ("weapon:shotgun:scorpio", ""),
            "secondary": ("weapon:smg:dark-winter", ""),
            "sidearm": ("weapon:pistol:tdi-kard-custom", ""),
        },
        "notes": (
            "Rang S (divisionbuilds.pro) ; « Legendary Crowd Lock » rang A chez lfcarry.com "
            "(avec le torse Zero F's de Badger Tuff). Combat rapproché agressif au calibre 12 avec contrôle. "
            "Attributs : 45-55 % de chances de critique, puis dégâts critiques. "
            "Le bouclier Striker peut céder la place à un drone."
        ),
    },
    {
        "name": "Méta Y8S4 — Fureur du chasseur et Fafnir",
        "objective": "dps",
        "group": False,
        "spec": "gunner",
        "skills": ("Crusader Shield", "Reviver Hive"),
        "slots": {
            "mask": ("gear:mask:coyotes-mask", ""),
            "chest": ("gear:chest:hunters-fury-chest", ""),
            "backpack": ("gear:backpack:memento", ""),
            "gloves": ("gear:gloves:hunters-fury-gloves", ""),
            "holster": ("gear:holster:hunters-fury-holster", ""),
            "knees": ("gear:knees:hunters-fury-kneepads", ""),
            "primary": ("weapon:shotgun:fafnir", ""),
        },
        "notes": (
            "Sources : onlyfarms.gg (16/12/2026), Fureur du chasseur renforcée par Y8S4 ; "
            "« Dragon's Breath CQB » chez lfcarry.com. Variante critique avec le Masque de Coyote ; "
            "variante effets d'état : sac The Setup et Le Catalyseur. "
            "Attributs : 55 % de chances de critique ou plus, puis dégâts critiques. "
            "Arme secondaire non précisée par les guides."
        ),
    },
    {
        "name": "Méta Y8S4 — Tireur d'élite Iron Will (Prima Donna)",
        "objective": "dps",
        "group": False,
        "spec": "sharpshooter",
        "skills": ("Decoy", "Reviver Hive"),
        "slots": {
            "mask": ("gear:mask:aces-eights-mask", ""),
            "chest": ("gear:chest:iron-will", ""),
            "backpack": ("gear:backpack:melon-baller", ""),
            "gloves": ("gear:gloves:aces-eights-gloves", ""),
            "holster": ("gear:holster:aces-eights-holster", ""),
            "knees": ("gear:knees:aces-eights-kneepads", ""),
            "primary": ("weapon:marksman-rifle:prima-donna", ""),
        },
        "notes": (
            "Sources : onlyfarms.gg (16/12/2026) et xboosty.com (26/11/2026) ; classé C, « à tester en "
            "Escalade », chez divisionbuilds.pro. Solo à longue distance, build économique. "
            "Iron Will (exotique Y8S3) transforme le tir au corps suivant en headshot. "
            "Cœurs rouges, attributs : dégâts de headshot, puis dégâts d'arme, puis maniement. "
            "Sac : Melon Baller (onlyfarms) ou The Gift (xboosty). Ensemble : Aces & Eights ou Hotshot. "
            "Améliorations : Mantis, Shroud, Nemesis."
        ),
    },
    {
        "name": "Méta Y8S4 — Ember Engine brûlure (Fafnir, groupe)",
        "objective": "skill",
        "group": True,
        "spec": "firewall",
        "skills": ("Firestarter Chem Launcher", "Incinerator Turret"),
        "slots": {
            "mask": ("gear:mask:vile", ""),
            "chest": ("gear:chest:ember-engine-chest", ""),
            "backpack": ("gear:backpack:ember-engine-backpack", ""),
            "gloves": ("gear:gloves:ember-engine-gloves", ""),
            "holster": ("gear:holster:ember-engine-holster", ""),
            "primary": ("weapon:shotgun:fafnir", ""),
            "secondary": ("weapon:rifle:urban-mdr", ""),
        },
        "notes": (
            "Source : onlyfarms.gg (16/12/2026), build de groupe par défaut de Y8S4. Dégâts de brûlure "
            "et contrôle par effets d'état. Cœurs : tier de compétence partout, effets d'état en second. "
            "Genouillères : n'importe quelle pièce tier de compétence avec effets d'état. "
            "Le bonus d'effets d'état de la montre revient avec Y8S4.2. Variantes d'arme : Dragon de fer, "
            "ou Pestilence avec Pyromane. Lanceur chimique Mousse anti-émeute pour le contrôle."
        ),
    },
]

SOURCES = (
    "Saison : Y8S4 « Spearfall » (depuis le 26/11/2026). Sources consultées le 16/12/2026 : "
    "onlyfarms.gg/guides/the-division-2-builds-best-builds-for-pve, "
    "xboosty.com/blog/the-division-2/best-division-2-builds-for-spearfall-legendary-open-world-escalation-and-solo-91, "
    "divisionbuilds.pro/en/tier-list, lfcarry.com/guides/division-2-builds."
)


def q(value: str) -> str:
    return "'" + value.replace("'", "''") + "'"


def main() -> None:
    lines = [
        "/* Builds DPS méta de la saison en cours, générés par tools/build_meta.py.",
        "   Rejouable : efface les builds méta (source_mode = 'meta') puis les réinsère. */",
        "DELETE FROM saved_builds WHERE source_mode = 'meta';",
    ]
    for build in BUILDS:
        notes = build["notes"] + " " + SOURCES
        if len(notes) > 1000:
            raise SystemExit(f"notes trop longues ({len(notes)}) : {build['name']}")
        if len(build["name"]) > 160:
            raise SystemExit(f"nom trop long : {build['name']}")
        lines.append(
            "INSERT INTO saved_builds (name, objective, notes, source_mode, specialization, "
            "skill_1, skill_2, use_watch, in_group, summary_text) VALUES ("
            f"{q(build['name'])}, {q(build['objective'])}, {q(notes)}, 'meta', {q(build['spec'])}, "
            f"{q(build['skills'][0])}, {q(build['skills'][1])}, TRUE, "
            f"{'TRUE' if build['group'] else 'FALSE'}, {q(notes)});"
        )
        for slot in SLOTS:
            if slot not in build["slots"]:
                continue
            ref_id, talent = build["slots"][slot]
            lines.append(
                "INSERT INTO saved_build_slots (build_id, slot, owned_id, ref_id, talent_name, label) "
                f"SELECT id, {q(slot)}, NULL, {q(ref_id)}, {q(talent)}, '' FROM saved_builds "
                f"WHERE source_mode = 'meta' AND name = {q(build['name'])};"
            )
    lines.append(f"UPDATE ref_meta SET meta_value = {q(META_REVISION)} WHERE meta_key = 'meta_builds_rev';")
    lines.append(
        "INSERT INTO ref_meta (meta_key, meta_value) "
        f"SELECT 'meta_builds_rev', {q(META_REVISION)} FROM rdb$database "
        "WHERE NOT EXISTS (SELECT 1 FROM ref_meta WHERE meta_key = 'meta_builds_rev');"
    )
    OUT.parent.mkdir(parents=True, exist_ok=True)
    with OUT.open("w", encoding="utf-8", newline="\r\n") as handle:
        handle.write("\n".join(lines) + "\n")
    print(f"écrit {OUT} ({len(BUILDS)} builds)")


if __name__ == "__main__":
    main()

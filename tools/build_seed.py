#!/usr/bin/env python3
"""Build Firebird seed SQL from the vendored Division 2 CSV snapshot.

The CSVs under data/reference come from div2hub/game-data (CC BY 4.0).
This script does not fetch the network. Re-run it after updating the CSVs:

    python3 tools/build_seed.py

Outputs sql/migrations/002_reference.sql (re-runnable: wipes reference
tables only, never the inventory or saved builds).
"""

from __future__ import annotations

import csv
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REF = ROOT / "data" / "reference"
OUT = ROOT / "sql" / "migrations" / "002_reference.sql"

SOURCE_COMMIT = "ad478ec7dadd8b62a495a08359fbcf3fee54b7fb"
SOURCE_DATE = "2026-11-27"
SOURCE_NOTE = (
    "Snapshot div2hub/game-data du 27 novembre 2026 "
    "(commit ad478ec), contenu Y8S4 Spearfall inclus."
)

STAT_FR = {
    "weapon-damage": "Dégâts d'arme",
    "assault-rifle-damage": "Dégâts de fusil d'assaut",
    "lmg-damage": "Dégâts de mitrailleuse",
    "smg-damage": "Dégâts de pistolet-mitrailleur",
    "rifle-damage": "Dégâts de fusil",
    "marksman-rifle-damage": "Dégâts de fusil de précision",
    "shotgun-damage": "Dégâts de fusil à pompe",
    "pistol-damage": "Dégâts de pistolet",
    "health-damage": "Dégâts aux points de vie",
    "dtoc": "Dégâts aux cibles à découvert",
    "critical-hit-chance": "Chance de coup critique",
    "critical-hit-damage": "Dégâts critiques",
    "headshot-damage": "Dégâts de tête",
    "damage-to-armor": "Dégâts à l'armure",
    "weapon-handling": "Maniement",
    "magazine-size": "Taille du chargeur",
    "swap-speed": "Vitesse de changement d'arme",
    "burn-damage": "Dégâts de brûlure",
    "burn-duration": "Durée de brûlure",
    "explosive-damage": "Dégâts explosifs",
    "signature-weapon-damage": "Dégâts d'arme signature",
    "increased-threat": "Menace augmentée",
    "ammo-capacity": "Capacité de munitions",
    "melee-damage": "Dégâts de mêlée",
    "electronic-damage": "Dégâts électroniques",
    "armor": "Armure",
    "armor-regeneration": "Régénération d'armure",
    "hazard-protection": "Protection contre les dangers",
    "health": "Santé",
    "explosive-resistance": "Résistance aux explosifs",
    "incoming-repairs": "Réparations reçues",
    "armor-on-kill": "Armure par élimination",
    "total-armor": "Armure totale",
    "health-on-kill": "Santé par élimination",
    "shock-resistance": "Résistance aux chocs",
    "disrupt-resistance": "Résistance à la perturbation",
    "pulse-resistance": "Résistance au pulse",
    "reduced-threat": "Menace réduite",
    "damage-resistance": "Résistance aux dégâts",
    "protection-from-elites": "Protection contre les élites",
    "burn-resistance": "Résistance aux brûlures",
    "bleed-resistance": "Résistance au saignement",
    "blind-deaf-resistance": "Résistance cécité/surdité",
    "disorient-resistance": "Résistance à la désorientation",
    "ensnare-resistance": "Résistance à l'entrave",
    "skill-tier": "Palier de compétence",
    "reload-speed": "Vitesse de rechargement",
    "stability": "Stabilité",
    "accuracy": "Précision",
    "optimal-range": "Portée optimale",
    "rate-of-fire": "Cadence de tir",
    "skill-haste": "Hâte de compétence",
    "skill-damage": "Dégâts de compétence",
    "repair-skills": "Réparation des compétences",
    "status-effects": "Effets de statut",
    "skill-duration": "Durée de compétence",
    "skill-efficiency": "Efficacité de compétence",
    "skill-health": "Santé de compétence",
    "shield-health": "Santé du bouclier",
    "scanner-pulse-haste": "Hâte du pulse scanner",
    "outgoing-healing": "Soins prodigués",
    "damage-amp": "Dégâts amplifiés",
    "incoming-damage": "Dégâts subis",
    "utility": "Utilité",
    "bonus-armor": "Armure bonus",
}

WEAPON_FILES = [
    ("assault_rifles.csv", "assault-rifle"),
    ("lmgs.csv", "lmg"),
    ("mmrs.csv", "marksman-rifle"),
    ("pistols.csv", "pistol"),
    ("rifles.csv", "rifle"),
    ("shotguns.csv", "shotgun"),
    ("smgs.csv", "smg"),
]

GEAR_FILES = [
    ("masks.csv", "mask"),
    ("chests.csv", "chest"),
    ("backpacks.csv", "backpack"),
    ("gloves.csv", "gloves"),
    ("holsters.csv", "holster"),
    ("knees.csv", "knees"),
]

SPEC_FILES = [
    ("sharpshooter.csv", "sharpshooter", "Tireur d'élite"),
    ("demolitionist.csv", "demolitionist", "Démolisseur"),
    ("survivalist.csv", "survivalist", "Survivaliste"),
    ("gunner.csv", "gunner", "Artilleur"),
    ("technician.csv", "technician", "Technicien"),
    ("firewall.csv", "firewall", "Pare-feu"),
]

# Peak values before uptime. Uptime is the fraction of time the bonus is
# assumed active for a solo (or group, if requires_ally) fight.
# effect = (id, bucket, stat, amount, uptime, requires_ally)
SET_EFFECTS: dict[str, list[tuple]] = {
    "Dead Man's Hand": [("aces-amp", "amp", "damage-amp", 75, 0.28, False)],
    "Stoic": [("aegis-dr", "dr", "damage-resistance", 15, 0.8, False)],
    "Apex Engine": [
        ("apex-wd", "awd", "weapon-damage", 130, 0.5, False),
        ("apex-tier", "flat", "skill-tier", 2, 0.5, False),
    ],
    "On Point": [
        ("bp-wd", "awd", "weapon-damage", 80, 0.5, False),
        ("bp-wh", "add", "weapon-handling", 40, 0.5, False),
    ],
    "Charging": [("cav-dr", "dr", "damage-resistance", 20, 0.45, False)],
    "Camaraderie": [
        ("cam-wd", "awd", "weapon-damage", 48, 0.5, False),
        ("cam-chd", "add", "critical-hit-damage", 36, 0.5, False),
    ],
    "Core Exercise": [],
    "Indirect Transmission": [("ecl-util", "utility", "utility", 25, 1, False)],
    "Spontaneous Combustion": [("ember-util", "utility", "utility", 18, 0.7, False)],
    "Helping Hand": [
        ("fg-amp", "amp", "damage-amp", 40, 0.55, True),
        ("fg-dtoc", "add", "dtoc", 30, 0.35, True),
    ],
    "Makeshift Repairs": [("fnd-dr", "dr", "damage-resistance", 22, 0.85, False)],
    "Ground Control": [
        ("fi-wd", "awd", "weapon-damage", 15, 0.75, False),
        ("fi-sd", "add", "skill-damage", 15, 0.75, False),
    ],
    "Feedback Loop": [
        ("hw-sd", "add", "skill-damage", 10, 0.65, False),
        ("hw-rep", "add", "repair-skills", 10, 0.65, False),
    ],
    "Heartstopper": [
        ("hb-amp", "amp", "damage-amp", 55, 0.6, False),
        ("hb-ba", "add", "bonus-armor", 62.5, 0.6, False),
    ],
    "Headache": [("hs-amp", "amp", "damage-amp", 50, 0.45, False)],
    "Apex Predator": [
        ("hf-amp", "amp", "damage-amp", 35, 0.85, False),
        ("hf-stack", "amp", "damage-amp", 15, 0.4, False),
    ],
    "Huddle": [("ma-tier", "flat", "skill-tier", 2, 0.45, True)],
    "Crowd Control": [
        ("nd-chd", "add", "critical-hit-damage", 70, 0.65, False),
        ("nd-cleave", "amp", "damage-amp", 18, 0.4, False),
    ],
    "Rules of Engagement": [("od-amp", "amp", "damage-amp", 40, 0.7, False)],
    "Ortiz Incinerator Turret Prototype": [("exuro-util", "utility", "utility", 30, 0.8, False)],
    "Ortiz Rapid Application Nanite Prototype": [
        ("refi-rep", "add", "repair-skills", 80, 0.7, False)
    ],
    "Return to Sender": [("ref-util", "utility", "utility", 28, 0.8, False)],
    "Tend and Befriend": [("rig-sd", "add", "skill-damage", 25, 0.55, False)],
    "Striker's Gamble": [("striker-amp", "amp", "damage-amp", 65, 0.65, False)],
    "Hackstep Protocol": [("sc-wd", "awd", "weapon-damage", 20, 0.25, False)],
    "Aggressive Recon": [("tots-util", "utility", "utility", 12, 0.3, False)],
    "Throttle Control": [
        ("ts-chd", "add", "critical-hit-damage", 250, 0.45, False),
        ("ts-wh", "add", "weapon-handling", 25, 0.45, False),
    ],
    "Red, White and Blue": [("tp-amp", "amp", "damage-amp", 15, 0.34, False)],
    "From the Shadows Into the Light": [
        ("um-chd", "add", "critical-hit-damage", 40, 0.4, False),
        ("um-rpm", "add", "rate-of-fire", 14, 0.4, False),
        ("um-reg", "add", "armor-regeneration", 8, 0.35, False),
    ],
    "Symphony": [("virt-wd", "awd", "weapon-damage", 35, 0.5, False)],
}

# (target_effect_id, scale_amount, scale_uptime)
MODIFIERS: dict[str, list[tuple]] = {
    "No Limit": [("aces-amp", 100 / 75, 1)],
    "Polyethylene Plating": [("aegis-dr", 8 / 5, 1)],
    "Point of Honor": [("bp-wd", 9 / 4, 1)],
    "Point of no Return": [("bp-wd", 1, 1.25), ("bp-wh", 1, 1.25)],
    "Safe Charging": [("cav-dr", 1.4, 1)],
    "One for All": [("cam-wd", 7 / 4, 1)],
    "Symptom Aggravator": [],
    "Blitz": [("fg-dtoc", 45 / 30, 1)],
    "Improved Materials": [("fnd-dr", 50 / 35, 1)],
    "Tactical Superiority": [("fi-wd", 25 / 15, 1), ("fi-sd", 25 / 15, 1)],
    "Positive Reinforcement": [("hw-sd", 25 / 10, 1), ("hw-rep", 25 / 10, 1)],
    "Max BPM": [("hb-amp", 2, 1), ("hb-ba", 2, 1)],
    "Cold": [("hb-ba", 2.5 / 1.25, 1)],
    "Parabellum Rounds": [("od-amp", 60 / 40, 1)],
    "Best Buds": [("rig-sd", 2, 1)],
    "Press the Advantage": [("striker-amp", 2, 1)],
    "Risk Management": [("striker-amp", 0.9 / 0.65, 1)],
    "Snowball": [("ts-chd", 8 / 5, 1)],
    "Sustainability": [("ts-chd", 75 / 50, 1), ("ts-wh", 75 / 50, 1)],
    "Patriotic Boost": [("tp-amp", 2, 1)],
    "Fortissimo": [("virt-wd", 2, 1)],
    "Critical Measures": [("nd-cleave", 122 / 65, 1)],
    "From the Shadows": [("um-chd", 1.5, 1), ("um-rpm", 1.5, 1)],
    "Into the Light": [("um-reg", 1.4, 1)],
}

# Talents whose chest/backpack text adds a bonus instead of scaling the 4-piece.
EXTRA_EFFECTS: dict[str, list[tuple]] = {
    "Veer Override": [("veer-amp", "amp", "damage-amp", 20, 0.35, False)],
    "Veer Failsafe": [("veer-sd", "add", "skill-damage", 20, 0.4, False)],
    "Symptom Aggravator": [("ecl-amp", "amp", "damage-amp", 30, 0.65, False)],
    "Heatstroke": [("exuro-amp", "amp", "damage-amp", 40, 0.45, False)],
    "Signature Moves": [("tots-amp", "amp", "damage-amp", 50, 0.2, False)],
    "Inner Core": [],
    "Outer Core": [],
    "Water Boy": [],
    "Ace in the Sleeve": [("aces-util", "utility", "utility", 8, 1, False)],
    "Deceit": [],
    "Overcharging": [("cav-dr2", "dr", "damage-resistance", 8, 0.4, False)],
    "All for One": [("cam-util", "utility", "utility", 6, 1, False)],
    "Flashpoint": [("ember-util2", "utility", "utility", 6, 1, False)],
    "White Hot": [("ember-util3", "utility", "utility", 4, 1, False)],
    "Process Refinery": [],
    "Advanced Combat Tactics": [("fi-util", "utility", "utility", 8, 1, False)],
    "Short Circuit": [("hw-util", "utility", "utility", 6, 1, False)],
    "Stand Tall": [("hs-util", "utility", "utility", 8, 1, False)],
    "Lucky": [("hs-util2", "utility", "utility", 6, 1, False)],
    "Endless Hunger": [("hf-stack", "amp", "damage-amp", 0, 1, False)],
    "Overwhelming Force": [],
    "Hivemind": [],
    "Smart Cooperation": [],
    "Target Rich Environment": [("nd-util", "utility", "utility", 6, 1, False)],
    "Trauma Specialist": [("od-util", "utility", "utility", 8, 1, False)],
    "Chain Combustion": [("exuro-util2", "utility", "utility", 8, 1, False)],
    "Overcharged Nanites": [("refi-rep2", "add", "repair-skills", 40, 0.6, False)],
    "Improved Dampeners": [("refi-util", "utility", "utility", 10, 1, False)],
    "Increased Interest": [("ref-util2", "utility", "utility", 10, 1, False)],
    "Over-engineered": [("ref-ba", "add", "bonus-armor", 30, 0.4, False)],
    "Complete Uptime": [("rig-util", "utility", "utility", 12, 1, False)],
    "Compiler Optimization": [("sc-util", "utility", "utility", 4, 1, False)],
    "Multithreaded Execution": [("sc-ba", "add", "bonus-armor", 25, 0.25, False)],
    "Specialized Destruction": [("tots-util2", "utility", "utility", 8, 1, False)],
    "Waving the Flag": [("tp-util", "utility", "utility", 4, 1, False)],
    "From the Shadows": [],
    "Into the Light": [],
    "Accelerando": [("virt-util", "utility", "utility", 6, 1, False)],
}

# Fix modifiers that I represented poorly as zero-amount extras: drop zero effects later.

# Stack / known talents where a naive percent read is wrong.
MANUAL_EFFECTS: dict[str, list[tuple]] = {
    "Obliterate": [("obl-wd", "awd", "weapon-damage", 20, 0.75, False)],
    "Perfect Obliterate": [("pobl-wd", "awd", "weapon-damage", 25, 0.78, False)],
    "Glass Cannon": [
        ("gc-amp", "amp", "damage-amp", 25, 1, False),
        ("gc-in", "incoming", "incoming-damage", 50, 1, False),
    ],
    "Perfect Glass Cannon": [
        ("pgc-amp", "amp", "damage-amp", 30, 1, False),
        ("pgc-in", "incoming", "incoming-damage", 60, 1, False),
    ],
    "Vigilance": [("vig-wd", "awd", "weapon-damage", 25, 0.82, False)],
    "Perfect Vigilance": [("pvig-wd", "awd", "weapon-damage", 30, 0.82, False)],
    "Composure": [("comp-wd", "awd", "weapon-damage", 15, 0.55, False)],
    "Perfect Composure": [("pcomp-wd", "awd", "weapon-damage", 20, 0.55, False)],
    "Intimidate": [("int-amp", "amp", "damage-amp", 36, 0.4, False)],
    "Perfect Intimidate": [("pint-amp", "amp", "damage-amp", 40, 0.42, False)],
    "Spotter": [("spot-amp", "amp", "damage-amp", 15, 0.55, False)],
    "Perfect Spotter": [("pspot-amp", "amp", "damage-amp", 20, 0.55, False)],
    "Focus": [("focus-amp", "amp", "damage-amp", 40, 0.4, False)],
    "Perfect Focus": [("pfocus-amp", "amp", "damage-amp", 50, 0.4, False)],
    "Unbreakable": [("ub-dr", "dr", "damage-resistance", 20, 0.25, False)],
    "Perfect Unbreakable": [("pub-dr", "dr", "damage-resistance", 25, 0.25, False)],
    "Adrenaline Rush": [("adr-ba", "add", "bonus-armor", 20, 0.45, False)],
    "Bloodsucker": [("bld-ba", "add", "bonus-armor", 15, 0.4, False)],
    "Vanguard": [("van-util", "utility", "utility", 16, 0.35, False)],
    "Protector": [("pro-util", "utility", "utility", 12, 0.4, False)],
    "Overwatch": [("ow-amp", "amp", "damage-amp", 12, 0.5, True)],
    "Spark": [("spark-wd", "awd", "weapon-damage", 15, 0.5, False)],
    "Perfect Spark": [("pspark-wd", "awd", "weapon-damage", 20, 0.5, False)],
    "Kinetic Momentum": [("km-sd", "add", "skill-damage", 30, 0.7, False)],
    "Perfect Kinetic Momentum": [("pkm-sd", "add", "skill-damage", 40, 0.7, False)],
    "Combined Arms": [("carm-sd", "add", "skill-damage", 15, 0.45, False)],
    "Tech Support": [("tech-sd", "add", "skill-damage", 25, 0.55, False)],
    "Perfect Tech Support": [("ptech-sd", "add", "skill-damage", 30, 0.55, False)],
    "Opportunistic": [("opp-amp", "amp", "damage-amp", 10, 0.4, False)],
    "Perfect Opportunistic": [("popp-amp", "amp", "damage-amp", 15, 0.4, False)],
    "Wicked": [("wick-amp", "amp", "damage-amp", 18, 0.4, False)],
    "Perfect Wicked": [("pwick-amp", "amp", "damage-amp", 24, 0.4, False)],
    "Companion": [("cmp-sd", "add", "skill-haste", 15, 0.5, False)],
    "Calculated": [("calc-util", "utility", "utility", 10, 0.4, False)],
    "Shock and Awe": [("saa-sd", "add", "skill-damage", 20, 0.35, False)],
    "Galvanize": [("gal-util", "utility", "utility", 10, 0.35, False)],
    "Efficient": [("eff-util", "utility", "utility", 8, 1, False)],
    "Entrench": [("ent-ba", "add", "bonus-armor", 10, 0.3, False)],
    "Leadership": [("lead-util", "utility", "utility", 8, 0.3, False)],
    "Perfect Leadership": [("plead-util", "utility", "utility", 10, 0.3, False)],
    "Resourceful": [],
    "Kill Confirmed": [
        ("mem-wd", "awd", "weapon-damage", 30, 0.7, False),
        ("mem-se", "add", "skill-efficiency", 30, 0.7, False),
        ("mem-reg", "add", "armor-regeneration", 3, 0.7, False),
    ],
    "Pack Instincts": [
        ("coy-chc", "add", "critical-hit-chance", 12, 0.5, False),
        ("coy-chd", "add", "critical-hit-damage", 15, 0.5, False),
    ],
    "Vicious Cycle": [("cath-util", "utility", "utility", 14, 0.6, False)],
    "Toxic Delivery": [("vile-util", "utility", "utility", 16, 0.7, False)],
    "Ablative Nano-Plating": [("tard-util", "utility", "utility", 22, 0.35, False)],
    "Bleeding Edge": [("ridge-util", "utility", "utility", 14, 0.4, False)],
    "One in Hand.../... Two in the Bag": [("acosta-tier", "flat", "skill-tier", 1, 0.25, False)],
    "Transference Overclock": [("btsu-util", "utility", "utility", 20, 0.3, False)],
    "Quick Draw": [("dodge-util", "utility", "utility", 8, 0.2, False)],
    "Alternating Current": [("wave-sd", "add", "skill-damage", 15, 0.7, False)],
    "Stand Your Ground": [("sawyer-util", "utility", "utility", 8, 0.4, False)],
    "Actum Est": [("elmo-amp", "amp", "damage-amp", 20, 0.45, False)],
    "Bullet Hell": [("bk-util", "utility", "utility", 10, 0.5, False)],
    "Plague of the Outcasts": [("pest-amp", "amp", "damage-amp", 15, 0.5, False)],
    "Incessant Chatter": [("chat-util", "utility", "utility", 8, 0.4, False)],
    "Breathe Free": [("ld-amp", "amp", "damage-amp", 25, 0.4, False)],
    "Payment in Kind": [("bf-amp", "amp", "damage-amp", 15, 0.35, False)],
    "Rule Them All": [("ouro-amp", "amp", "damage-amp", 20, 0.45, False)],
    "Eagle's Strike": [("eb-amp", "amp", "damage-amp", 18, 0.3, False)],
    "Big Game Hunter": [("bighorn-hs", "add", "headshot-damage", 25, 0.5, False)],
    "Adaptive Instincts": [("cham-amp", "amp", "damage-amp", 20, 0.35, False)],
    "Capacitance": [
        ("cap-wd", "awd", "weapon-damage", 7.5, 0.8, False),
        ("cap-sd", "add", "skill-damage", 15, 0.6, False),
    ],
    "Agonizing Bite": [("dia-amp", "amp", "damage-amp", 20, 0.35, False)],
    "Binary Trigger": [("merc-amp", "amp", "damage-amp", 15, 0.4, False)],
    "Electromagnetic Accelerator": [("nem-amp", "amp", "damage-amp", 25, 0.35, False)],
    "In Plain Sight": [("mantis-util", "utility", "utility", 12, 0.4, False)],
    "The Trap": [("sacrum-amp", "amp", "damage-amp", 20, 0.4, False)],
    "Septic Shock": [("scorpio-util", "utility", "utility", 18, 0.6, False)],
    "Sandman": [("sweet-util", "utility", "utility", 6, 0.15, False)],
    "Regicide": [("reg-amp", "amp", "damage-amp", 20, 0.25, False)],
    "Liberty or Death": [("lib-util", "utility", "utility", 6, 0.3, False)],
    "Geri and Freki": [("rav-amp", "amp", "damage-amp", 15, 0.35, False)],
    "Unnerve": [("strega-amp", "amp", "damage-amp", 18, 0.4, False)],
    "Convergent": [("aug-hs", "add", "headshot-damage", 60, 0.25, False)],
    "High Priority Target": [("shroud-amp", "amp", "damage-amp", 40, 0.35, False)],
    "Pakhan": [("pak-mag", "add", "magazine-size", 40, 0.4, False)],
    "Disruptor Rounds": [("blue-util", "utility", "utility", 14, 0.45, False)],
    "Ardent": [("lung-util", "utility", "utility", 12, 0.4, False)],
    "Busy Little Bee": [("bee-amp", "amp", "damage-amp", 15, 0.3, False)],
}

BUCKET_FR = {
    "amp": "dégâts amplifiés",
    "awd": "dégâts d'arme",
    "add": "bonus",
    "flat": "bonus fixe",
    "dr": "résistance aux dégâts",
    "incoming": "dégâts subis",
    "utility": "utilité situationnelle",
}


def slugify(name: str) -> str:
    s = name.lower().replace("'", "").replace("’", "")
    s = re.sub(r"[^a-z0-9]+", "-", s)
    return s.strip("-") or "item"


def q(value: str | None) -> str:
    if value is None:
        return "NULL"
    text = value.replace("\r", " ").replace("\n", " ").replace("\t", " ")
    text = text.replace("'", "''")
    if len(text) > 1900:
        text = text[:1897] + "..."
    return "'" + text + "'"


def num(value: float | None) -> str:
    if value is None:
        return "NULL"
    text = f"{value:.6f}".rstrip("0").rstrip(".")
    return text if text not in ("", "-0") else "0"


def boolean(value: bool) -> str:
    return "TRUE" if value else "FALSE"


def parse_number(raw: str) -> tuple[float, bool]:
    raw = raw.strip()
    if raw.endswith("%"):
        return float(raw[:-1]), True
    return float(raw), False


def parse_bonus_cell(cell: str) -> list[tuple]:
    cell = (cell or "").strip()
    if cell in ("", "N/A"):
        return []
    found = []
    for part in cell.split("|"):
        part = part.strip()
        if part.startswith("stat:"):
            body = part[5:]
            stat_id, _, raw_val = body.rpartition(":")
            amount, is_percent = parse_number(raw_val)
            found.append(("stat", stat_id, amount, is_percent, None))
        elif part.startswith("talent:"):
            found.append(("talent", None, None, None, part[7:].strip()))
    return found


def read_csv(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as handle:
        return list(csv.DictReader(handle))


def na(value: str | None) -> str:
    if value is None:
        return ""
    value = value.strip()
    return "" if value in ("N/A",) else value


def classify_sentence(text: str) -> tuple[str, str]:
    low = text.lower()
    if "amplified" in low or "amplifies" in low or "amplify" in low:
        if "damage you take" in low or "damage taken" in low:
            return "incoming", "incoming-damage"
        return "amp", "damage-amp"
    if "critical hit chance" in low:
        return "add", "critical-hit-chance"
    if "critical hit damage" in low or "critical damage" in low:
        return "add", "critical-hit-damage"
    if "headshot" in low:
        return "add", "headshot-damage"
    if "skill haste" in low:
        return "add", "skill-haste"
    if "skill damage" in low:
        return "add", "skill-damage"
    if "skill repair" in low or "repair" in low:
        return "add", "repair-skills"
    if "status" in low:
        return "add", "status-effects"
    if "armor regen" in low:
        return "add", "armor-regeneration"
    if "total weapon damage" in low or "weapon damage" in low:
        return "awd", "weapon-damage"
    if "damage resistance" in low:
        return "dr", "damage-resistance"
    if "skill tier" in low:
        return "flat", "skill-tier"
    return "utility", "utility"


def uptime_for(text: str) -> float:
    low = text.lower()
    conditional = any(
        word in low
        for word in (
            "stack",
            "while",
            "after",
            "chance",
            "cover",
            "kill",
            "reload",
            "within",
            "when ",
            "if ",
        )
    )
    return 0.55 if conditional else 0.9


def auto_effects(desc: str) -> list[tuple]:
    text = re.sub(r"\s+", " ", desc or "").strip()
    if not text or text == "N/A":
        return []
    effects: list[tuple] = []
    stack = re.search(
        r"(\d+(?:\.\d+)?)\s*%.{0,160}?stacks? up to (\d+)",
        text,
        flags=re.I,
    )
    if stack:
        total = float(stack.group(1)) * float(stack.group(2))
        bucket, stat = classify_sentence(text)
        if bucket == "amp":
            total = min(total, 80)
        elif bucket == "awd":
            total = min(total, 60)
        elif bucket == "add":
            total = min(total, 80)
        else:
            total = min(total, 40)
        if total > 0:
            effects.append(("auto-stack", bucket, stat, total, 0.55, False))
        return effects

    low = text.lower()
    deal = re.search(
        r"(?:damage you deal is amplified|all damage you deal is amplified) by \+?(\d+(?:\.\d+)?)%",
        low,
    )
    take = re.search(
        r"(?:damage you take is amplified|damage taken is amplified) by \+?(\d+(?:\.\d+)?)%",
        low,
    )
    if deal:
        effects.append(("auto-amp", "amp", "damage-amp", min(float(deal.group(1)), 40), 1, False))
    if take:
        effects.append(
            ("auto-in", "incoming", "incoming-damage", min(float(take.group(1)), 80), 1, False)
        )
    if effects:
        return effects

    amp = re.search(
        r"amplif\w* (?:total |your |all )?(?:weapon )?damage by \+?(\d+(?:\.\d+)?)%",
        low,
    )
    if not amp:
        amp = re.search(r"amplified by \+?(\d+(?:\.\d+)?)%", low)
    if amp and "stacks up to" not in low:
        effects.append(
            ("auto-amp", "amp", "damage-amp", min(float(amp.group(1)), 40), uptime_for(text), False)
        )
        return effects

    wd = re.search(
        r"(?:total weapon damage|weapon damage) by \+?(\d+(?:\.\d+)?)%",
        low,
    )
    if wd and "per stack" not in low and "each stack" not in low:
        effects.append(
            ("auto-wd", "awd", "weapon-damage", min(float(wd.group(1)), 40), uptime_for(text), False)
        )
        return effects

    for stat, pattern in (
        ("critical-hit-chance", r"critical hit chance by \+?(\d+(?:\.\d+)?)%"),
        ("critical-hit-damage", r"critical hit damage by \+?(\d+(?:\.\d+)?)%"),
        ("headshot-damage", r"headshot damage by \+?(\d+(?:\.\d+)?)%"),
        ("skill-damage", r"skill damage by \+?(\d+(?:\.\d+)?)%"),
        ("skill-haste", r"skill haste by \+?(\d+(?:\.\d+)?)%"),
        ("repair-skills", r"(?:skill repair|repair skills) by \+?(\d+(?:\.\d+)?)%"),
        ("status-effects", r"status effects by \+?(\d+(?:\.\d+)?)%"),
    ):
        found = re.search(pattern, low)
        if found and "per stack" not in low:
            effects.append(
                ("auto-add", "add", stat, min(float(found.group(1)), 40), uptime_for(text), False)
            )
            return effects
    return []


def effects_for(name: str, desc: str) -> list[tuple]:
    if name in SET_EFFECTS:
        return [e for e in SET_EFFECTS[name] if e[3] > 0]
    if name in MANUAL_EFFECTS:
        return [e for e in MANUAL_EFFECTS[name] if e[3] > 0]
    if name in EXTRA_EFFECTS:
        return [e for e in EXTRA_EFFECTS[name] if e[3] > 0]
    if name in MODIFIERS and name not in EXTRA_EFFECTS:
        return []
    return auto_effects(desc)


def describe_fr(effects: list[tuple], modifiers: list[tuple]) -> str:
    if modifiers and not effects:
        bits = [
            f"modifie {target} ×{scale_a:.2f}"
            + (f", disponibilité ×{scale_u:.2f}" if abs(scale_u - 1) > 0.01 else "")
            for target, scale_a, scale_u in modifiers
        ]
        return "Talent de gilet ou de sac : " + "; ".join(bits) + ". Le texte complet du jeu est en anglais."
    if not effects:
        return "Texte du jeu en anglais. Talent situationnel non chiffré dans le calcul, ou sans bonus direct."
    bits = []
    for _eid, bucket, stat, amount, uptime, ally in effects:
        label = STAT_FR.get(stat, stat)
        if bucket == "utility":
            bits.append(f"utilité {amount:.0f} (estimation)")
        elif bucket == "flat":
            bits.append(f"+{amount:.0f} {label} (environ {uptime * 100:.0f} % du temps)")
        else:
            bits.append(
                f"+{amount:.1f} % {label} ({BUCKET_FR.get(bucket, bucket)}, "
                f"environ {uptime * 100:.0f} % du temps)"
            )
        if ally:
            bits[-1] += ", surtout en groupe"
    return "Profil utilisé par le calcul : " + "; ".join(bits) + ". Texte du jeu en anglais."


class Writer:
    def __init__(self) -> None:
        self.lines: list[str] = []
        self.bonus_id = 1
        self.warnings: list[str] = []

    def add(self, statement: str) -> None:
        self.lines.append(statement.strip() + ";")

    def bonus(
        self,
        kind: str,
        owner: str,
        pieces: int,
        stat_id: str | None,
        amount: float | None,
        is_percent: bool | None,
        talent_name: str | None,
    ) -> None:
        pct = "NULL" if is_percent is None else boolean(is_percent)
        self.add(
            "INSERT INTO ref_bonuses (id, owner_kind, owner_id, pieces, stat_id, amount, is_percent, talent_name) "
            f"VALUES ({self.bonus_id}, {q(kind)}, {q(owner)}, {pieces}, {q(stat_id) if stat_id else 'NULL'}, "
            f"{num(amount) if amount is not None else 'NULL'}, {pct}, {q(talent_name) if talent_name else 'NULL'})"
        )
        self.bonus_id += 1


def build(preview: bool) -> int:
    writer = Writer()
    ids: set[str] = set()

    def claim(ident: str, what: str) -> str:
        base = ident
        n = 2
        while ident in ids:
            ident = f"{base}-{n}"
            n += 1
            writer.warnings.append(f"slug en doublon pour {what}: {base}")
        ids.add(ident)
        return ident

    brand_ids: dict[str, str] = {}
    set_ids: dict[str, str] = {}
    talent_names: set[str] = set()

    for row in read_csv(REF / "stats.csv"):
        stat_id = row["id"].strip()
        writer.add(
            "INSERT INTO ref_stats (id, name_en, name_fr, value_formats) VALUES ("
            f"{q(stat_id)}, {q(row['name'])}, {q(STAT_FR.get(stat_id, row['name']))}, {q(row['value_formats'])})"
        )
    for extra_id, fr in (
        ("damage-amp", "Dégâts amplifiés"),
        ("incoming-damage", "Dégâts subis"),
        ("utility", "Utilité"),
        ("bonus-armor", "Armure bonus"),
    ):
        writer.add(
            "INSERT INTO ref_stats (id, name_en, name_fr, value_formats) VALUES ("
            f"{q(extra_id)}, {q(fr)}, {q(fr)}, 'percent')"
        )

    for row in read_csv(REF / "attributes.csv"):
        try:
            range_min, min_pct = parse_number(row["range_min"])
            range_max, max_pct = parse_number(row["range_max"])
        except ValueError:
            writer.warnings.append(f"attribut illisible {row['id']}")
            continue
        proto = row.get("proto_max") or ""
        proto_v = None
        if proto and proto != "N/A":
            proto_v, _ = parse_number(proto)
        is_percent = min_pct or max_pct
        writer.add(
            "INSERT INTO ref_attributes (id, stat_id, range_min, range_max, proto_max, is_percent, compatibility, category, fidelity) "
            f"VALUES ({q(row['id'])}, {q(row['stat_id'])}, {num(range_min)}, {num(range_max)}, "
            f"{num(proto_v) if proto_v is not None else 'NULL'}, {boolean(is_percent)}, "
            f"{q(row['compatibility'])}, {q(row['category'])}, {q(row.get('fidelity') or '')})"
        )

    for row in read_csv(REF / "gear" / "brand_sets.csv"):
        name = row["name"].strip()
        ident = claim("brand:" + slugify(name), name)
        brand_ids[name] = ident
        writer.add(
            "INSERT INTO ref_brands (id, name, default_core) VALUES ("
            f"{q(ident)}, {q(name)}, {q(row['default_core_stat_id'])})"
        )
        for pieces, col in ((1, "1pc_bonus"), (2, "2pc_bonus"), (3, "3pc_bonus")):
            for kind, stat_id, amount, is_percent, talent in parse_bonus_cell(row[col]):
                if kind == "stat":
                    writer.bonus("brand", ident, pieces, stat_id, amount, is_percent, None)
                else:
                    writer.bonus("brand", ident, pieces, None, None, None, talent)

    for row in read_csv(REF / "gear" / "gear_sets.csv"):
        name = row["name"].strip()
        ident = claim("set:" + slugify(name), name)
        set_ids[name] = ident
        talent_4 = ""
        for pieces, col in ((2, "2pc_bonus"), (3, "3pc_bonus"), (4, "4pc_bonus")):
            parsed = parse_bonus_cell(row[col])
            for kind, stat_id, amount, is_percent, talent in parsed:
                if kind == "talent" and pieces == 4:
                    talent_4 = talent or ""
                if kind == "stat":
                    writer.bonus("gearset", ident, pieces, stat_id, amount, is_percent, None)
                elif kind == "talent" and pieces != 4:
                    writer.bonus("gearset", ident, pieces, None, None, None, talent)
        writer.add(
            "INSERT INTO ref_gear_sets (id, name, default_core, talent_4pc) VALUES ("
            f"{q(ident)}, {q(name)}, {q(row['default_core_stat_id'])}, {q(talent_4)})"
        )

    talent_rows: list[tuple[str, str, str]] = []
    for kind, path in (
        ("gear", REF / "gear" / "gear_talents.csv"),
        ("weapon", REF / "weapons" / "weapon_talents.csv"),
    ):
        for row in read_csv(path):
            talent_rows.append((kind, row["name"].strip(), row["description"], row["compatibility"]))

    seen_talent_ids: set[str] = set()
    emitted_talent_math: set[str] = set()
    preview_rows = []
    for kind, name, desc, compat in talent_rows:
        ident = "talent:" + slugify(name)
        if ident in seen_talent_ids:
            ident = ident + "-" + kind
        seen_talent_ids.add(ident)
        ids.add(ident)
        talent_names.add(name)
        effects = effects_for(name, desc)
        modifiers = MODIFIERS.get(name, [])
        fr = describe_fr(effects, modifiers)
        writer.add(
            "INSERT INTO ref_talents (id, name, kind, compatibility, description_en, description_fr) VALUES ("
            f"{q(ident)}, {q(name)}, {q(kind)}, {q(compat or '')}, {q(desc or '')}, {q(fr)})"
        )
        if name not in emitted_talent_math:
            emitted_talent_math.add(name)
            for effect in effects:
                eid, bucket, stat, amount, uptime, ally = effect
                writer.add(
                    "INSERT INTO ref_talent_effects (talent_name, effect_id, bucket, stat_id, amount, uptime, requires_ally) "
                    f"VALUES ({q(name)}, {q(eid)}, {q(bucket)}, {q(stat)}, {num(amount)}, {num(uptime)}, {boolean(ally)})"
                )
            for target, scale_a, scale_u in modifiers:
                writer.add(
                    "INSERT INTO ref_talent_modifiers (source_talent, target_effect_id, scale_amount, scale_uptime) "
                    f"VALUES ({q(name)}, {q(target)}, {num(scale_a)}, {num(scale_u)})"
                )
            if preview and (effects or modifiers):
                preview_rows.append((name, effects, modifiers))

    def fixed_talent(spec: str) -> str:
        spec = na(spec)
        if spec.startswith("fixed:"):
            return spec[6:].strip()
        return ""

    slot_cols_gear = [
        ("core", "core_1"),
        ("core", "core_2"),
        ("core", "core_3"),
        ("minor", "minor_1"),
        ("minor", "minor_2"),
        ("minor", "minor_3"),
        ("mod", "mod_1"),
        ("mod", "mod_2"),
        ("mod", "mod_3"),
        ("talent", "talent_slot"),
    ]

    for filename, slot in GEAR_FILES:
        for row in read_csv(REF / "gear" / filename):
            name = row["name"].strip()
            ident = claim(f"gear:{slot}:{slugify(name)}", name)
            brand = na(row["brand_set"])
            gset = na(row["gear_set"])
            brand_id = brand_ids.get(brand) if brand else None
            set_id = set_ids.get(gset) if gset else None
            if brand and brand_id is None:
                writer.warnings.append(f"marque inconnue pour {name}: {brand}")
            if gset and set_id is None:
                writer.warnings.append(f"ensemble inconnu pour {name}: {gset}")
            named = row["is_named"].strip().upper() == "TRUE"
            exotic = row["is_exotic"].strip().upper() == "TRUE"
            writer.add(
                "INSERT INTO ref_gear (id, name, slot, brand_id, gear_set_id, is_named, is_exotic) VALUES ("
                f"{q(ident)}, {q(name)}, {q(slot)}, {q(brand_id) if brand_id else 'NULL'}, "
                f"{q(set_id) if set_id else 'NULL'}, {boolean(named)}, {boolean(exotic)})"
            )
            index_by_kind: dict[str, int] = {}
            for kind, col in slot_cols_gear:
                spec = na(row.get(col, ""))
                if not spec:
                    continue
                index_by_kind[kind] = index_by_kind.get(kind, 0) + 1
                writer.add(
                    "INSERT INTO ref_item_slots (item_id, slot_kind, slot_index, spec) VALUES ("
                    f"{q(ident)}, {q(kind)}, {index_by_kind[kind]}, {q(spec)})"
                )
                if kind == "talent" and spec.startswith("fixed:"):
                    tname = spec[6:].strip()
                    if tname not in talent_names:
                        writer.warnings.append(f"talent fixe inconnu sur {name}: {tname}")

    weapon_slot_cols = [
        ("optics", "optics"),
        ("magazine", "magazine"),
        ("muzzle", "muzzle"),
        ("underbarrel", "underbarrel"),
        ("talent", "talent_slot"),
        ("core", "core_1"),
        ("core", "core_2"),
        ("core", "core_3"),
        ("minor", "minor_1"),
        ("minor", "minor_2"),
        ("minor", "minor_3"),
    ]
    for filename, weapon_class in WEAPON_FILES:
        for row in read_csv(REF / "weapons" / filename):
            name = row["name"].strip()
            ident = claim(f"weapon:{weapon_class}:{slugify(name)}", name)

            def fnum(col: str, default: float = 0) -> float:
                raw = (row.get(col) or "").strip()
                if raw in ("", "N/A"):
                    writer.warnings.append(f"{name}: {col} vide")
                    return default
                try:
                    return float(raw)
                except ValueError:
                    writer.warnings.append(f"{name}: {col} illisible ({raw})")
                    return default

            named = row["is_named"].strip().upper() == "TRUE"
            exotic = row["is_exotic"].strip().upper() == "TRUE"
            writer.add(
                "INSERT INTO ref_weapons (id, name, weapon_class, family, slot_type, is_named, is_exotic, "
                "base_damage, base_rpm, base_mag, base_reload, optimal_range, base_hsd) VALUES ("
                f"{q(ident)}, {q(name)}, {q(weapon_class)}, {q(row['family'])}, {q(row['slot_type'])}, "
                f"{boolean(named)}, {boolean(exotic)}, {num(fnum('base_damage'))}, {num(fnum('base_rpm'))}, "
                f"{num(fnum('base_mag_size'))}, {num(fnum('base_reload_time', 2))}, "
                f"{num(fnum('optimal_range'))}, {num(fnum('hsd'))})"
            )
            index_by_kind = {}
            for kind, col in weapon_slot_cols:
                spec = na(row.get(col, ""))
                if not spec:
                    continue
                index_by_kind[kind] = index_by_kind.get(kind, 0) + 1
                writer.add(
                    "INSERT INTO ref_item_slots (item_id, slot_kind, slot_index, spec) VALUES ("
                    f"{q(ident)}, {q(kind)}, {index_by_kind[kind]}, {q(spec)})"
                )

    for row in read_csv(REF / "weapons" / "weapon_mods.csv"):
        name = row["name"].strip()
        ident = claim("wmod:" + slugify(name), name)
        stats = na(row.get("stats", ""))
        stat_id, amount, is_percent = "", 0.0, False
        if stats:
            first = stats.split("|")[0]
            stat_id, _, raw_val = first.rpartition(":")
            if raw_val:
                try:
                    amount, is_percent = parse_number(raw_val)
                except ValueError:
                    writer.warnings.append(f"mod d'arme illisible {name}: {stats}")
                    stat_id = ""
        writer.add(
            "INSERT INTO ref_weapon_mods (id, name, category, compatibility, stat_id, amount, is_percent) VALUES ("
            f"{q(ident)}, {q(name)}, {q(row['category'])}, {q(row['compatibility'])}, {q(stat_id)}, "
            f"{num(amount)}, {boolean(is_percent)})"
        )

    for row in read_csv(REF / "gear" / "gear_mods.csv"):
        range_min, min_pct = parse_number(row["range_min"])
        range_max, max_pct = parse_number(row["range_max"])
        writer.add(
            "INSERT INTO ref_gear_mods (id, stat_id, range_min, range_max, is_percent, category) VALUES ("
            f"{q(row['id'])}, {q(row['stat_id'])}, {num(range_min)}, {num(range_max)}, "
            f"{boolean(min_pct or max_pct)}, {q(row['category'])})"
        )

    for row in read_csv(REF / "skills" / "skills.csv"):
        name = row["name"].strip()
        ident = claim("skill:" + slugify(name), name)
        writer.add(
            "INSERT INTO ref_skills (id, name, family) VALUES ("
            f"{q(ident)}, {q(name)}, {q(row['skill'])})"
        )

    notes = {
        "technician": "Le calcul ajoute +1 palier de compétence (plafond 6). L'arbre de points reste consultatif.",
        "sharpshooter": "Arbre consultatif. Aucun passif d'arbre n'est ajouté automatiquement au calcul.",
        "demolitionist": "Arbre consultatif. Aucun passif d'arbre n'est ajouté automatiquement au calcul.",
        "survivalist": "Arbre consultatif. Aucun passif d'arbre n'est ajouté automatiquement au calcul.",
        "gunner": "Arbre consultatif. Aucun passif d'arbre n'est ajouté automatiquement au calcul.",
        "firewall": "Arbre consultatif. Aucun passif d'arbre n'est ajouté automatiquement au calcul.",
    }
    for filename, spec_id, label in SPEC_FILES:
        writer.add(
            "INSERT INTO ref_specializations (id, name, passive_note) VALUES ("
            f"{q(spec_id)}, {q(label)}, {q(notes[spec_id])})"
        )
        if spec_id == "technician":
            writer.add(
                "INSERT INTO ref_spec_passives (spec_id, stat_id, amount, is_percent) VALUES ("
                f"{q(spec_id)}, 'skill-tier', 1, FALSE)"
            )
        seen_nodes: set[str] = set()
        for row in read_csv(REF / "specializations" / filename):
            node = row["name"].strip()
            if not node or node in seen_nodes:
                continue
            seen_nodes.add(node)
            desc = na(row.get("description", ""))
            parent = na(row.get("parent", ""))
            raw_tier = na(row.get("max_tier", ""))
            try:
                max_tier = int(float(raw_tier)) if raw_tier else 0
            except ValueError:
                max_tier = 0
            writer.add(
                "INSERT INTO ref_spec_nodes (spec_id, name, node_type, parent_name, description_en, max_tier) VALUES ("
                f"{q(spec_id)}, {q(node)}, {q(na(row.get('type', '')) or 'node')}, {q(parent)}, {q(desc)}, {max_tier})"
            )

    for row in read_csv(REF / "augments.csv"):
        min_v, min_pct = parse_number(str(row["min_value"]))
        max_v, max_pct = parse_number(str(row["max_value"]))
        writer.add(
            "INSERT INTO ref_augments (id, name, description_en, min_value, max_value, is_percent) VALUES ("
            f"{q(slugify(row['name']))}, {q(row['name'])}, {q(row['description'])}, "
            f"{num(min_v)}, {num(max_v)}, {boolean(min_pct or max_pct)})"
        )

    gear_count = sum(1 for line in writer.lines if line.startswith("INSERT INTO ref_gear "))
    weapon_count = sum(1 for line in writer.lines if line.startswith("INSERT INTO ref_weapons "))
    meta = {
        "source": "div2hub/game-data",
        "source_commit": SOURCE_COMMIT,
        "source_date": SOURCE_DATE,
        "source_note": SOURCE_NOTE,
        "license": "CC BY 4.0 (compilation) ; contenu de jeu Ubisoft / Massive",
        "gear_count": str(gear_count),
        "weapon_count": str(weapon_count),
        "warning_count": str(len(writer.warnings)),
        "scoring_note": "Les bonus de marque et d'ensemble sont exacts. Les talents utilisent un profil moyen documenté dans docs/MOTEUR.md.",
    }
    for key, value in meta.items():
        writer.add(f"INSERT INTO ref_meta (meta_key, meta_value) VALUES ({q(key)}, {q(value)})")

    deletes = [
        "DELETE FROM ref_meta",
        "DELETE FROM ref_talent_modifiers",
        "DELETE FROM ref_talent_effects",
        "DELETE FROM ref_item_slots",
        "DELETE FROM ref_bonuses",
        "DELETE FROM ref_spec_passives",
        "DELETE FROM ref_spec_nodes",
        "DELETE FROM ref_specializations",
        "DELETE FROM ref_augments",
        "DELETE FROM ref_skills",
        "DELETE FROM ref_gear_mods",
        "DELETE FROM ref_weapon_mods",
        "DELETE FROM ref_weapons",
        "DELETE FROM ref_gear",
        "DELETE FROM ref_talents",
        "DELETE FROM ref_gear_sets",
        "DELETE FROM ref_brands",
        "DELETE FROM ref_attributes",
        "DELETE FROM ref_stats",
    ]
    header = [
        "/* Données de référence The Division 2.",
        "   Généré par tools/build_seed.py. Ne pas éditer à la main.",
        "   Rejouable : efface uniquement les tables ref_*, pas l'inventaire.",
        "   Source : div2hub/game-data, commit " + SOURCE_COMMIT + ", " + SOURCE_DATE + ". */",
    ]
    body = header + [d + ";" for d in deletes] + writer.lines
    if not preview:
        OUT.write_text("\n".join(body) + "\n", encoding="utf-8")
        print(f"écrit {OUT} ({len(body)} instructions, {OUT.stat().st_size} octets)")
        print(f"pièces {gear_count}, armes {weapon_count}, avertissements {len(writer.warnings)}")
        for warning in writer.warnings[:40]:
            print("  !", warning)
        if len(writer.warnings) > 40:
            print(f"  ... {len(writer.warnings) - 40} autres")
    else:
        interesting = [
            "Obliterate",
            "Glass Cannon",
            "Vigilance",
            "Intimidate",
            "Focus",
            "Striker's Gamble",
            "Press the Advantage",
            "Throttle Control",
            "Heartstopper",
            "Convergent",
            "Actum Est",
            "Kill Confirmed",
        ]
        by_name = {name: (effects, mods) for name, effects, mods in preview_rows}
        for name in interesting:
            print(name, by_name.get(name, "ABSENT"))
        ranked = []
        for name, effects, _mods in preview_rows:
            for effect in effects:
                if effect[1] in ("amp", "awd") and effect[3] >= 30:
                    ranked.append((effect[3], name, effect[1], effect[2]))
        ranked.sort(reverse=True)
        print("--- gros profils ---")
        for row in ranked[:25]:
            print(row)
    return 0


if __name__ == "__main__":
    sys.exit(build("--preview" in sys.argv))

#!/usr/bin/env python3
"""Build sql/seeds/french_names.sql from the French community database.

Source: https://github.com/joint-task-french/BDDFr (branch dev), a French
fan compilation of in-game names. English rows come from data/reference.
Unmatched rows are left empty so the app shows the English name.
"""

from __future__ import annotations

import csv
import os
import json
import re
from collections import defaultdict
from pathlib import Path

import french_aliases as A

ROOT = Path(__file__).resolve().parents[1]
REF = ROOT / "data" / "reference"
BDD = Path(os.environ.get("BDDFR", "/tmp/bddfr")) / "src" / "data"
OUT = ROOT / "sql" / "seeds" / "french_names.sql"

SLOT = {
    "mask": "masque",
    "chest": "torse",
    "backpack": "sac_a_dos",
    "gloves": "gants",
    "holster": "holster",
    "knees": "genouilleres",
}
WCLASS = {
    "assault_rifles.csv": "assault-rifle",
    "rifles.csv": "rifle",
    "mmrs.csv": "marksman-rifle",
    "smgs.csv": "smg",
    "lmgs.csv": "lmg",
    "shotguns.csv": "shotgun",
    "pistols.csv": "pistol",
}


def norm(value: str) -> str:
    value = value.lower().replace("'", "").replace("’", "").replace("–", " ")
    value = (
        value.replace("é", "e")
        .replace("è", "e")
        .replace("ê", "e")
        .replace("ë", "e")
        .replace("à", "a")
        .replace("á", "a")
        .replace("â", "a")
        .replace("ç", "c")
        .replace("ù", "u")
        .replace("û", "u")
        .replace("ô", "o")
        .replace("ö", "o")
        .replace("î", "i")
        .replace("ï", "i")
        .replace("č", "c")
    )
    return re.sub(r"[^a-z0-9]+", "", value)


def strip_jsonc(text: str) -> str:
    out = []
    i = 0
    n = len(text)
    in_str = False
    esc = False
    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""
        if in_str:
            out.append(ch)
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
            i += 1
            continue
        if ch == '"':
            in_str = True
            out.append(ch)
            i += 1
            continue
        if ch == "/" and nxt == "/":
            i += 2
            while i < n and text[i] not in "\n\r":
                i += 1
            continue
        if ch == "/" and nxt == "*":
            i += 2
            while i + 1 < n and not (text[i] == "*" and text[i + 1] == "/"):
                i += 1
            i += 2
            continue
        out.append(ch)
        i += 1
    cleaned = "".join(out)
    return re.sub(r",\s*([}\]])", r"\1", cleaned)


def load_jsonc(path: Path):
    return json.loads(strip_jsonc(path.read_text(encoding="utf-8")))


def sig(text: str) -> tuple[str, ...]:
    text = re.sub(r"\*+", "", text or "")
    return tuple(re.findall(r"\d+(?:[.,]\d+)?", text))


def q(value: str) -> str:
    value = value.replace("\r", " ").replace("\n", " ").replace("'", "''")
    if len(value) > 1800:
        value = value[:1797] + "..."
    return "'" + value + "'"


def read_csv(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as handle:
        return list(csv.DictReader(handle))


def main() -> None:
    if not BDD.exists():
        raise SystemExit(f"BDDFr introuvable : {BDD}")

    weapons_fr = load_jsonc(BDD / "armes" / "armes.jsonc")
    gear_fr = load_jsonc(BDD / "equipements" / "equipements.jsonc")
    sets_fr = load_jsonc(BDD / "equipements" / "ensembles.jsonc")
    wtal = load_jsonc(BDD / "armes" / "talents-armes.jsonc")
    gtal = load_jsonc(BDD / "equipements" / "talents-equipements.jsonc")
    other_tal = load_jsonc(BDD / "talents-autres.jsonc")
    wmods = load_jsonc(BDD / "armes" / "mods-armes.jsonc")
    skills = load_jsonc(BDD / "competences.jsonc")

    lines: list[str] = [
        "/* Noms français. Source : joint-task-french/BDDFr (branche dev),",
        "   compilation communautaire des noms du client français, complétée par",
        "   tools/french_aliases.py. Une chaîne vide laisse le nom anglais.",
        "   Rejouable : on vide d'abord les colonnes françaises. */",
        "UPDATE ref_weapons SET name_fr = '';",
        "UPDATE ref_gear SET name_fr = '';",
        "UPDATE ref_brands SET name_fr = '';",
        "UPDATE ref_gear_sets SET name_fr = '';",
        "UPDATE ref_talents SET name_fr = '', description_loc_fr = '';",
    ]
    stats = defaultdict(lambda: [0, 0])

    def upd(table: str, where: str, column: str, value: str, bucket: str) -> None:
        stats[bucket][0] += 1
        value = A.FIXES.get((value or "").strip(), (value or "").strip())
        if not value or norm(value) == "":
            return
        stats[bucket][1] += 1
        lines.append(f"UPDATE {table} SET {column} = {q(value)} WHERE {where};")

    # Weapons: French key, French display name, then unique base stats.
    fr_type = {
        "assault-rifle": "fusil_assaut",
        "rifle": "fusil",
        "marksman-rifle": "fusil_precision",
        "smg": "pistolet_mitrailleur",
        "lmg": "fusil_mitrailleur",
        "shotgun": "calibre_12",
        "pistol": "pistolet",
    }
    by_key = {norm(k): v for k, v in weapons_fr.items()}
    by_nom = {}
    unmatched_weapons: list[tuple] = []
    by_stats: dict[tuple, list] = defaultdict(list)
    for item in weapons_fr.values():
        by_nom.setdefault(norm(item.get("nom", "")), item)
        try:
            key = (
                item.get("type"),
                int(item.get("rpm") or 0),
                int(item.get("chargeur") or 0),
                int(round(float(item.get("degatsBase") or 0))),
            )
        except (TypeError, ValueError):
            continue
        by_stats[key].append(item)
    for filename, wclass in WCLASS.items():
        for row in read_csv(REF / "weapons" / filename):
            name = row["name"].strip()
            if name in A.WEAPONS:
                upd("ref_weapons", f"name = {q(name)} AND weapon_class = {q(wclass)}",
                    "name_fr", A.WEAPONS[name], "weapons")
                continue
            found = by_key.get(norm(name)) or by_nom.get(norm(name))
            if found is None:
                try:
                    key = (
                        fr_type[wclass],
                        int(round(float(row["base_rpm"]))),
                        int(round(float(row["base_mag_size"]))),
                        int(round(float(row["base_damage"]))),
                    )
                except (TypeError, ValueError, KeyError):
                    key = None
                hits = by_stats.get(key, []) if key else []
                if len(hits) == 1:
                    found = hits[0]
            fr = found.get("nom", "") if found else ""
            where = f"name = {q(name)} AND weapon_class = {q(wclass)}"
            if fr:
                upd("ref_weapons", where, "name_fr", fr, "weapons")
            else:
                stats["weapons"][0] += 1
                unmatched_weapons.append((name, wclass, row.get("talent_slot", "")))

    # Brands and gear sets.
    for row in read_csv(REF / "gear" / "brand_sets.csv"):
        name = row["name"].strip()
        found = sets_fr.get(A.BRAND_KEYS.get(name, ""))
        for key, item in ([] if found else sets_fr.items()):
            if item.get("type") == "marque" and norm(key) == norm(name):
                found = item
                break
            if item.get("type") == "marque" and norm(item.get("nom", "")) == norm(name):
                found = item
                break
        fr = found.get("nom", "") if found else ""
        fr = A.BRANDS.get(name, fr)
        upd("ref_brands", f"name = {q(name)}", "name_fr", fr, "brands")

    set_alias = dict(A.SET_KEYS)
    for row in read_csv(REF / "gear" / "gear_sets.csv"):
        name = row["name"].strip()
        found = sets_fr.get(set_alias.get(name, ""))
        if found is None:
            for key, item in sets_fr.items():
                if item.get("type") != "gear_set":
                    continue
                if norm(key) == norm(name) or norm(item.get("nom", "")) == norm(name):
                    found = item
                    break
        fr = found.get("nom", "") if found else ""
        fr = A.SETS.get(name, fr)
        upd("ref_gear_sets", f"name = {q(name)}", "name_fr", fr, "sets")

    # Gear pieces: unique (brand, slot, named, exotic), else slug/name.
    groups: dict[tuple, list] = defaultdict(list)
    by_gear_key = {norm(k): v for k, v in gear_fr.items()}
    by_gear_nom = {}
    for item in gear_fr.values():
        by_gear_nom.setdefault(norm(item.get("nom", "")), []).append(item)
        slot = item.get("emplacement", "")
        brand = norm(item.get("marque", "") or "")
        named = bool(item.get("estNomme")) or item.get("type") == "nomme"
        exotic = item.get("type") == "exotique" or bool(item.get("estExotique"))
        groups[(brand, slot, named, exotic)].append(item)

    gear_files = [
        ("masks.csv", "mask"),
        ("chests.csv", "chest"),
        ("backpacks.csv", "backpack"),
        ("gloves.csv", "gloves"),
        ("holsters.csv", "holster"),
        ("knees.csv", "knees"),
    ]
    def owner_key(row) -> str:
        brand = row["brand_set"].strip()
        if brand and brand != "N/A":
            return norm(A.BRAND_KEYS.get(brand, brand))
        gear_set = row.get("gear_set", "").strip()
        if gear_set and gear_set != "N/A":
            return norm(set_alias.get(gear_set, gear_set))
        return ""

    our_groups: dict[tuple, list] = defaultdict(list)
    unmatched_gear: list[tuple] = []
    our_rows = []
    for filename, slot in gear_files:
        for row in read_csv(REF / "gear" / filename):
            brand = row["brand_set"].strip()
            if brand == "N/A":
                brand = ""
            named = row["is_named"].strip().upper() == "TRUE"
            exotic = row["is_exotic"].strip().upper() == "TRUE"
            our_groups[(owner_key(row), SLOT[slot], named, exotic)].append(row)
            our_rows.append((row, slot))

    for row, slot in our_rows:
        name = row["name"].strip()
        brand = row["brand_set"].strip()
        if brand == "N/A":
            brand = ""
        named = row["is_named"].strip().upper() == "TRUE"
        exotic = row["is_exotic"].strip().upper() == "TRUE"
        if name in A.GEAR:
            upd("ref_gear", f"name = {q(name)} AND slot = {q(slot)}", "name_fr", A.GEAR[name], "gear")
            continue
        found = by_gear_key.get(norm(name))
        if found is None:
            same = by_gear_nom.get(norm(name), [])
            if len(same) == 1:
                found = same[0]
        if found is None:
            key = (owner_key(row), SLOT[slot], named, exotic)
            theirs = groups.get(key, [])
            ours = our_groups.get(key, [])
            if len(theirs) == 1 and len(ours) == 1:
                found = theirs[0]
        fr = found.get("nom", "") if found else ""
        where = f"name = {q(name)} AND slot = {q(slot)}"
        if fr:
            upd("ref_gear", where, "name_fr", fr, "gear")
        else:
            stats["gear"][0] += 1
            unmatched_gear.append((name, slot, row.get("talent_slot", "")))

    # Talents: unique numeric signature of the description.
    fr_talents = []
    by_talent_key = {}
    for source in (wtal, gtal, other_tal):
        by_talent_key.update(source)
        for key, item in source.items():
            item["_key"] = key
            fr_talents.append(item)
    by_sig: dict[tuple, list] = defaultdict(list)
    by_perfect: dict[tuple, list] = defaultdict(list)
    for item in fr_talents:
        by_sig[sig(item.get("description", ""))].append(item)
        if item.get("perfectDescription"):
            by_perfect[sig(item.get("perfectDescription", ""))].append(item)

    def talent_rows():
        for path in (REF / "gear" / "gear_talents.csv", REF / "weapons" / "weapon_talents.csv"):
            for row in read_csv(path):
                yield row

    en_talent_key: dict[str, str] = {}
    seen = set()
    for row in talent_rows():
        name = row["name"].strip()
        if name in seen:
            continue
        seen.add(name)
        desc = row["description"]
        signature = sig(desc)
        found = None
        fr_name = ""
        fr_desc = ""
        perfect = name.lower().startswith("perfect ")
        base = name[8:] if perfect else name
        alias = A.TALENTS.get(base, "")
        if alias == "-":
            stats["talents"][0] += 1
            continue
        items = [by_talent_key.get(k) for k in alias.split("+")] if alias else []
        if items and all(items):
            found = items[0]
            fr_name = " / ".join(i.get("nom", "") for i in items)
            if perfect:
                fr_name += " parfait"
                fr_desc = " ".join(i.get("perfectDescription") or i.get("description", "") for i in items)
            else:
                fr_desc = " ".join(i.get("description", "") for i in items)
        if found is None and name.lower().startswith("perfect "):
            hits = by_perfect.get(signature, [])
            if len(hits) == 1:
                found = hits[0]
                fr_name = found.get("nom", "") + " parfait"
                fr_desc = found.get("perfectDescription", "")
        if found is None and signature:
            hits = by_sig.get(signature, [])
            if len(hits) == 1:
                found = hits[0]
                fr_name = found.get("nom", "")
                fr_desc = found.get("description", "")
        fr_name = A.FIXES.get(fr_name.strip(), fr_name.strip())
        stats["talents"][0] += 1
        if fr_name:
            stats["talents"][1] += 1
            en_talent_key[name] = found.get("_key", "")
            lines.append(
                f"UPDATE ref_talents SET name_fr = {q(fr_name)}, "
                f"description_loc_fr = {q(fr_desc)} WHERE name = {q(name)};"
            )

    # Named and exotic pieces often exist only under their French title.
    # Pair them when the fixed talent was matched and belongs to one piece.
    gear_by_talent: dict[str, list] = defaultdict(list)
    for item in gear_fr.values():
        for talent_key in item.get("talents") or []:
            if isinstance(talent_key, str):
                gear_by_talent[talent_key].append(item)
    weapon_by_talent: dict[str, list] = defaultdict(list)
    for item in weapons_fr.values():
        for talent_key in item.get("talents") or []:
            if isinstance(talent_key, str):
                weapon_by_talent[talent_key].append(item)
    for name, slot, talent_slot in unmatched_gear:
        talent_name = talent_slot.split(":", 1)[1].strip() if talent_slot.lower().startswith("fixed:") else ""
        key = en_talent_key.get(talent_name, "")
        hits = gear_by_talent.get(key, []) if key else []
        if len(hits) == 1 and hits[0].get("nom"):
            stats["gear"][1] += 1
            lines.append(
                f"UPDATE ref_gear SET name_fr = {q(hits[0]['nom'])} "
                f"WHERE name = {q(name)} AND slot = {q(slot)};"
            )
    for name, wclass, talent_slot in unmatched_weapons:
        talent_name = talent_slot.split(":", 1)[1].strip() if str(talent_slot).lower().startswith("fixed:") else ""
        key = en_talent_key.get(talent_name, "")
        hits = weapon_by_talent.get(key, []) if key else []
        if len(hits) == 1 and hits[0].get("nom"):
            stats["weapons"][1] += 1
            lines.append(
                f"UPDATE ref_weapons SET name_fr = {q(hits[0]['nom'])} "
                f"WHERE name = {q(name)} AND weapon_class = {q(wclass)};"
            )

    by_mod = {norm(k): v for k, v in wmods.items()}
    by_mod_nom = {norm(v.get("nom", "")): v for v in wmods.values()}
    for row in read_csv(REF / "weapons" / "weapon_mods.csv"):
        name = row["name"].strip()
        found = by_mod.get(norm(name)) or by_mod_nom.get(norm(name))
        fr = ""
        if isinstance(found, dict):
            fr = found.get("nom", "")
        upd("ref_weapon_mods", f"name = {q(name)}", "name_fr", fr, "weapon_mods")

    # Variant order in the French file does not follow the English file, so the
    # pairing is explicit. Wording is the community file's family + variant.
    skill_fr = {
        "Precision Smart Cover": "Abri intelligent (Précision)",
        "Fortified Smart Cover": "Abri intelligent (Fortifié)",
        "Burn Sticky Bomb": "Bombe adhésive (Brûlure)",
        "EMP Sticky Bomb": "Bombe adhésive (IEM)",
        "Explosive Sticky Bomb": "Bombe adhésive (Explosive)",
        "Repair Trap": "Piège (Réparation)",
        "Shock Trap": "Piège (Électrique)",
        "Shrapnel Trap": "Piège (Shrapnel)",
        "Decoy": "Leurre",
        "Scanner Pulse": "Impulsion (Scanner)",
        "Remote Pulse": "Impulsion (Capteur distant)",
        "Jammer Pulse": "Impulsion (Brouilleur)",
        "Banshee Pulse": "Impulsion (Banshee)",
        "Achilles Pulse": "Impulsion (Achille)",
        "Assault Turret": "Tourelle (Assaut)",
        "Incinerator Turret": "Tourelle (Incinératrice)",
        "Sniper Turret": "Tourelle (Sniper)",
        "Artillery Turret": "Tourelle (Artillerie)",
        "Restorer Hive": "Ruche (Reconstituante)",
        "Stinger Hive": "Ruche (Aiguillon)",
        "Reviver Hive": "Ruche (Réanimation)",
        "Booster Hive": "Ruche (Booster)",
        "Artificer Hive": "Ruche (Artificier)",
        "Reinforcer Chem Launcher": "Lanceur chimique (Renforceur)",
        "Firestarter Chem Launcher": "Lanceur chimique (Allume-feu)",
        "Riot Foam Chem Launcher": "Lanceur chimique (Mousse anti-émeute)",
        "Oxidizer Chem Launcher": "Lanceur chimique (Oxydation)",
        "Blinder Firefly": "Luciole (Aveuglante)",
        "Burster Firefly": "Luciole (Explosive)",
        "Demolisher Firefly": "Luciole (Démolisseuse)",
        "Explosive Seeker Mine": "Mine téléguidée (Explosive)",
        "Airburst Seeker Mine": "Mine téléguidée (Explosion aérienne)",
        "Cluster Seeker Mine": "Mine téléguidée (Sous-munitions)",
        "Mender Seeker Mine": "Mine téléguidée (Réparatrice)",
        "Striker Drone": "Drone (Frappeur)",
        "Defender Drone": "Drone (Défenseur)",
        "Bombardier Drone": "Drone (Bombardier)",
        "Fixer Drone": "Drone (Réparateur)",
        "Tactician Drone": "Drone (Tacticien)",
        "Bulwark Shield": "Bouclier (Rempart)",
        "Crusader Shield": "Bouclier (Croisé)",
        "Deflector Shield": "Bouclier (Déflecteur)",
        "Striker Shield": "Bouclier (Striker)",
    }
    for row in read_csv(REF / "skills" / "skills.csv"):
        name = row["name"].strip()
        upd("ref_skills", f"name = {q(name)}", "name_fr", skill_fr.get(name, ""), "skills")

    lines.append(
        "UPDATE ref_meta SET meta_value = 'bddfr-dev-4' WHERE meta_key = 'french_names_rev';"
    )
    lines.append(
        "INSERT INTO ref_meta (meta_key, meta_value) "
        "SELECT 'french_names_rev', 'bddfr-dev-4' FROM rdb$database "
        "WHERE NOT EXISTS (SELECT 1 FROM ref_meta WHERE meta_key = 'french_names_rev');"
    )
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"écrit {OUT} ({OUT.stat().st_size} octets)")
    for key, (total, hit) in sorted(stats.items()):
        print(f"  {key}: {hit}/{total}")


if __name__ == "__main__":
    main()

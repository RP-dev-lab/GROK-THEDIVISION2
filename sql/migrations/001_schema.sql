/* Division 2 — schéma initial (Firebird 5, UTF8, dialecte 3).
   Les identifiants de référence sont des slugs stables, pas des numéros
   d’auto-incrément, pour que l’inventaire survive à un rechargement des seeds. */

CREATE TABLE schema_migrations (
  version INTEGER NOT NULL PRIMARY KEY,
  script_name VARCHAR(200) NOT NULL,
  applied_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE ref_meta (
  meta_key VARCHAR(40) NOT NULL PRIMARY KEY,
  meta_value VARCHAR(500) NOT NULL
);

CREATE TABLE ref_stats (
  id VARCHAR(80) NOT NULL PRIMARY KEY,
  name_en VARCHAR(120) NOT NULL,
  name_fr VARCHAR(160) NOT NULL,
  value_formats VARCHAR(40) NOT NULL
);

CREATE TABLE ref_attributes (
  id VARCHAR(140) NOT NULL PRIMARY KEY,
  stat_id VARCHAR(80) NOT NULL,
  range_min DOUBLE PRECISION NOT NULL,
  range_max DOUBLE PRECISION NOT NULL,
  proto_max DOUBLE PRECISION,
  is_percent BOOLEAN NOT NULL,
  compatibility VARCHAR(240) NOT NULL,
  category VARCHAR(40) NOT NULL,
  fidelity VARCHAR(20) NOT NULL
);

CREATE TABLE ref_brands (
  id VARCHAR(140) NOT NULL PRIMARY KEY,
  name VARCHAR(180) NOT NULL,
  default_core VARCHAR(80) NOT NULL
);

CREATE TABLE ref_gear_sets (
  id VARCHAR(140) NOT NULL PRIMARY KEY,
  name VARCHAR(180) NOT NULL,
  default_core VARCHAR(80) NOT NULL,
  talent_4pc VARCHAR(200) NOT NULL
);

CREATE TABLE ref_bonuses (
  id INTEGER NOT NULL PRIMARY KEY,
  owner_kind VARCHAR(12) NOT NULL,
  owner_id VARCHAR(140) NOT NULL,
  pieces SMALLINT NOT NULL,
  stat_id VARCHAR(80),
  amount DOUBLE PRECISION,
  is_percent BOOLEAN,
  talent_name VARCHAR(200)
);

CREATE INDEX ix_bonus_owner ON ref_bonuses (owner_kind, owner_id);

CREATE TABLE ref_talents (
  id VARCHAR(180) NOT NULL PRIMARY KEY,
  name VARCHAR(200) NOT NULL,
  kind VARCHAR(12) NOT NULL,
  compatibility VARCHAR(320) NOT NULL,
  description_en VARCHAR(2000) NOT NULL,
  description_fr VARCHAR(2000) NOT NULL
);

CREATE INDEX ix_talent_name ON ref_talents (name);

CREATE TABLE ref_talent_effects (
  talent_name VARCHAR(200) NOT NULL,
  effect_id VARCHAR(80) NOT NULL,
  bucket VARCHAR(16) NOT NULL,
  stat_id VARCHAR(80) NOT NULL,
  amount DOUBLE PRECISION NOT NULL,
  uptime DOUBLE PRECISION DEFAULT 1 NOT NULL,
  requires_ally BOOLEAN DEFAULT FALSE NOT NULL,
  PRIMARY KEY (talent_name, effect_id)
);

CREATE TABLE ref_talent_modifiers (
  source_talent VARCHAR(200) NOT NULL,
  target_effect_id VARCHAR(80) NOT NULL,
  scale_amount DOUBLE PRECISION DEFAULT 1 NOT NULL,
  scale_uptime DOUBLE PRECISION DEFAULT 1 NOT NULL,
  PRIMARY KEY (source_talent, target_effect_id)
);

CREATE TABLE ref_gear (
  id VARCHAR(180) NOT NULL PRIMARY KEY,
  name VARCHAR(200) NOT NULL,
  slot VARCHAR(20) NOT NULL,
  brand_id VARCHAR(140),
  gear_set_id VARCHAR(140),
  is_named BOOLEAN NOT NULL,
  is_exotic BOOLEAN NOT NULL
);

CREATE INDEX ix_gear_slot ON ref_gear (slot);
CREATE INDEX ix_gear_brand ON ref_gear (brand_id);
CREATE INDEX ix_gear_set ON ref_gear (gear_set_id);

CREATE TABLE ref_weapons (
  id VARCHAR(180) NOT NULL PRIMARY KEY,
  name VARCHAR(200) NOT NULL,
  weapon_class VARCHAR(30) NOT NULL,
  family VARCHAR(80) NOT NULL,
  slot_type VARCHAR(20) NOT NULL,
  is_named BOOLEAN NOT NULL,
  is_exotic BOOLEAN NOT NULL,
  base_damage DOUBLE PRECISION NOT NULL,
  base_rpm DOUBLE PRECISION NOT NULL,
  base_mag DOUBLE PRECISION NOT NULL,
  base_reload DOUBLE PRECISION NOT NULL,
  optimal_range DOUBLE PRECISION NOT NULL,
  base_hsd DOUBLE PRECISION NOT NULL
);

CREATE INDEX ix_weapon_class ON ref_weapons (weapon_class);

CREATE TABLE ref_item_slots (
  item_id VARCHAR(180) NOT NULL,
  slot_kind VARCHAR(20) NOT NULL,
  slot_index SMALLINT NOT NULL,
  spec VARCHAR(400) NOT NULL,
  PRIMARY KEY (item_id, slot_kind, slot_index)
);

CREATE TABLE ref_weapon_mods (
  id VARCHAR(180) NOT NULL PRIMARY KEY,
  name VARCHAR(200) NOT NULL,
  category VARCHAR(40) NOT NULL,
  compatibility VARCHAR(240) NOT NULL,
  stat_id VARCHAR(80) NOT NULL,
  amount DOUBLE PRECISION NOT NULL,
  is_percent BOOLEAN NOT NULL
);

CREATE TABLE ref_gear_mods (
  id VARCHAR(140) NOT NULL PRIMARY KEY,
  stat_id VARCHAR(80) NOT NULL,
  range_min DOUBLE PRECISION NOT NULL,
  range_max DOUBLE PRECISION NOT NULL,
  is_percent BOOLEAN NOT NULL,
  category VARCHAR(40) NOT NULL
);

CREATE TABLE ref_skills (
  id VARCHAR(180) NOT NULL PRIMARY KEY,
  name VARCHAR(180) NOT NULL,
  family VARCHAR(80) NOT NULL
);

CREATE TABLE ref_specializations (
  id VARCHAR(40) NOT NULL PRIMARY KEY,
  name VARCHAR(80) NOT NULL,
  passive_note VARCHAR(400) NOT NULL
);

CREATE TABLE ref_spec_nodes (
  spec_id VARCHAR(40) NOT NULL,
  name VARCHAR(180) NOT NULL,
  node_type VARCHAR(40) NOT NULL,
  parent_name VARCHAR(180) NOT NULL,
  description_en VARCHAR(800) NOT NULL,
  max_tier SMALLINT NOT NULL,
  PRIMARY KEY (spec_id, name)
);

CREATE TABLE ref_spec_passives (
  spec_id VARCHAR(40) NOT NULL,
  stat_id VARCHAR(80) NOT NULL,
  amount DOUBLE PRECISION NOT NULL,
  is_percent BOOLEAN NOT NULL,
  PRIMARY KEY (spec_id, stat_id)
);

CREATE TABLE ref_augments (
  id VARCHAR(80) NOT NULL PRIMARY KEY,
  name VARCHAR(80) NOT NULL,
  description_en VARCHAR(600) NOT NULL,
  min_value DOUBLE PRECISION NOT NULL,
  max_value DOUBLE PRECISION NOT NULL,
  is_percent BOOLEAN NOT NULL
);

CREATE TABLE owned_items (
  id INTEGER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  ref_id VARCHAR(180) NOT NULL,
  item_kind VARCHAR(12) NOT NULL,
  quantity INTEGER DEFAULT 1 NOT NULL,
  favourite BOOLEAN DEFAULT FALSE NOT NULL,
  notes VARCHAR(500) DEFAULT '' NOT NULL,
  talent_name VARCHAR(200) DEFAULT '' NOT NULL,
  recal_slot VARCHAR(40) DEFAULT '' NOT NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE INDEX ix_owned_ref ON owned_items (ref_id);
CREATE INDEX ix_owned_kind ON owned_items (item_kind);

CREATE TABLE owned_rolls (
  id INTEGER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  owned_id INTEGER NOT NULL,
  slot_kind VARCHAR(20) NOT NULL,
  slot_index SMALLINT NOT NULL,
  attribute_id VARCHAR(140) NOT NULL,
  value_num DOUBLE PRECISION NOT NULL,
  CONSTRAINT fk_rolls_item FOREIGN KEY (owned_id) REFERENCES owned_items (id) ON DELETE CASCADE
);

CREATE INDEX ix_rolls_owned ON owned_rolls (owned_id);

CREATE TABLE saved_builds (
  id INTEGER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY,
  name VARCHAR(160) NOT NULL,
  objective VARCHAR(40) NOT NULL,
  score DOUBLE PRECISION DEFAULT 0 NOT NULL,
  dps_part DOUBLE PRECISION DEFAULT 0 NOT NULL,
  tank_part DOUBLE PRECISION DEFAULT 0 NOT NULL,
  skill_part DOUBLE PRECISION DEFAULT 0 NOT NULL,
  util_part DOUBLE PRECISION DEFAULT 0 NOT NULL,
  notes VARCHAR(1000) DEFAULT '' NOT NULL,
  favourite BOOLEAN DEFAULT FALSE NOT NULL,
  source_mode VARCHAR(20) NOT NULL,
  specialization VARCHAR(40) DEFAULT '' NOT NULL,
  skill_1 VARCHAR(180) DEFAULT '' NOT NULL,
  skill_2 VARCHAR(180) DEFAULT '' NOT NULL,
  use_watch BOOLEAN DEFAULT TRUE NOT NULL,
  in_group BOOLEAN DEFAULT FALSE NOT NULL,
  w_dps DOUBLE PRECISION DEFAULT 1 NOT NULL,
  w_tank DOUBLE PRECISION DEFAULT 0 NOT NULL,
  w_skill DOUBLE PRECISION DEFAULT 0 NOT NULL,
  w_util DOUBLE PRECISION DEFAULT 0 NOT NULL,
  summary_text BLOB SUB_TYPE TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE TABLE saved_build_slots (
  build_id INTEGER NOT NULL,
  slot VARCHAR(20) NOT NULL,
  owned_id INTEGER,
  ref_id VARCHAR(180) DEFAULT '' NOT NULL,
  talent_name VARCHAR(200) DEFAULT '' NOT NULL,
  label VARCHAR(200) DEFAULT '' NOT NULL,
  PRIMARY KEY (build_id, slot),
  CONSTRAINT fk_bslots FOREIGN KEY (build_id) REFERENCES saved_builds (id) ON DELETE CASCADE
);

CREATE TABLE saved_build_rolls (
  build_id INTEGER NOT NULL,
  slot VARCHAR(20) NOT NULL,
  slot_kind VARCHAR(20) NOT NULL,
  slot_index SMALLINT NOT NULL,
  attribute_id VARCHAR(140) NOT NULL,
  value_num DOUBLE PRECISION NOT NULL,
  PRIMARY KEY (build_id, slot, slot_kind, slot_index),
  CONSTRAINT fk_brolls FOREIGN KEY (build_id) REFERENCES saved_builds (id) ON DELETE CASCADE
);

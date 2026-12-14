/* Colonnes de noms français. ALTER seulement : le DML est dans
   sql/seeds/french_names.sql, exécuté après validation de ce script.
   Une base déjà créée par l'assistant reçoit ces colonnes au démarrage. */
ALTER TABLE ref_weapons ADD name_fr VARCHAR(200) DEFAULT '' NOT NULL;
ALTER TABLE ref_gear ADD name_fr VARCHAR(200) DEFAULT '' NOT NULL;
ALTER TABLE ref_brands ADD name_fr VARCHAR(200) DEFAULT '' NOT NULL;
ALTER TABLE ref_gear_sets ADD name_fr VARCHAR(200) DEFAULT '' NOT NULL;
ALTER TABLE ref_talents ADD name_fr VARCHAR(200) DEFAULT '' NOT NULL;
ALTER TABLE ref_talents ADD description_loc_fr VARCHAR(2000) DEFAULT '' NOT NULL;
ALTER TABLE ref_weapon_mods ADD name_fr VARCHAR(200) DEFAULT '' NOT NULL;
ALTER TABLE ref_skills ADD name_fr VARCHAR(200) DEFAULT '' NOT NULL;

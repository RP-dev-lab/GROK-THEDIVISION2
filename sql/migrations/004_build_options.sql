/* Version 1.1 : mémorise l'option « meilleurs mods d'arme » avec chaque build. */

ALTER TABLE saved_builds ADD use_best_mods BOOLEAN DEFAULT TRUE NOT NULL;

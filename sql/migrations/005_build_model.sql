/* Version 1.2 : mémorise avec chaque build les hypothèses qui changent son score. */

ALTER TABLE saved_builds ADD hs_cap SMALLINT DEFAULT 0 NOT NULL, ADD no_synergy BOOLEAN DEFAULT FALSE NOT NULL;

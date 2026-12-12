/* ============================================================
   Sports Engagement Project — Build + ETL + CRUD
   Ownership:
     - Sahej      → schema (league, player, play), some staging + ETL, CRUD create/read
     - Yashoneel  → schema (team, game), some staging + ETL, CRUD update/delete, analytics
   ============================================================ */

USE sports_engagement_proj;

-- Sahej
CREATE TABLE IF NOT EXISTS league (
  league_id INT AUTO_INCREMENT PRIMARY KEY,
  code VARCHAR(16) NOT NULL UNIQUE,
  name VARCHAR(128) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS team (
  team_id INT AUTO_INCREMENT PRIMARY KEY,
  league_id INT NOT NULL,
  code VARCHAR(4)  NOT NULL,
  name VARCHAR(128) NOT NULL,
  city VARCHAR(128) DEFAULT '',
  UNIQUE KEY uq_team (league_id, code),
  FOREIGN KEY (league_id) REFERENCES league(league_id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS player (
  player_id BIGINT PRIMARY KEY,
  team_id INT NULL,
  name VARCHAR(128) NOT NULL,
  position VARCHAR(8) DEFAULT NULL,
  FOREIGN KEY (team_id) REFERENCES team(team_id)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS game (
  game_id BIGINT PRIMARY KEY,
  league_id INT NOT NULL,
  season VARCHAR(16) NOT NULL,
  date_utc DATE NOT NULL,
  home_team_id INT NOT NULL,
  away_team_id INT NOT NULL,
  venue VARCHAR(128) DEFAULT '',
  FOREIGN KEY (league_id) REFERENCES league(league_id),
  FOREIGN KEY (home_team_id) REFERENCES team(team_id),
  FOREIGN KEY (away_team_id) REFERENCES team(team_id),
  INDEX ix_game_date (date_utc)
) ENGINE=InnoDB;

CREATE TABLE IF NOT EXISTS play (
  play_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  game_id BIGINT NOT NULL,
  event_idx INT    NULL,       
  clock_text VARCHAR(16) NULL,
  team_id INT NOT NULL,
  play_type VARCHAR(48) NOT NULL,
  home_score INT NOT NULL,
  away_score INT NOT NULL,
  score_diff_post INT NOT NULL,
  notes VARCHAR(255) DEFAULT NULL,
  FOREIGN KEY (game_id) REFERENCES game(game_id) ON DELETE CASCADE,
  FOREIGN KEY (team_id) REFERENCES team(team_id),
  INDEX ix_play_game (game_id),
  INDEX ix_play_team (team_id)
) ENGINE=InnoDB;


-- Yashoneel
DROP VIEW IF EXISTS stg_teams;
CREATE VIEW stg_teams AS
SELECT
  UPPER(LEFT(TRIM(id),8)) AS code,
  TRIM(full_name) AS name,
  TRIM(COALESCE(city,'')) AS city
FROM teams;

DROP VIEW IF EXISTS stg_players;
CREATE VIEW stg_players AS
SELECT
  p.id,
  TRIM(p.full_name) AS name
FROM players p;

DROP VIEW IF EXISTS stg_games;
CREATE VIEW stg_games AS
SELECT
  game_id,
  season_id,
  game_date,
  UPPER(LEFT(TRIM(team_abbreviation_home),8)) AS home_abbr,
  UPPER(LEFT(TRIM(team_abbreviation_away),8)) AS away_abbr,
  NULL             AS arena
FROM games;

DROP VIEW IF EXISTS stg_pbp;
CREATE VIEW stg_pbp AS
SELECT
  CAST(gameid AS UNSIGNED) AS game_id,
  CAST(NULLIF(REGEXP_REPLACE(COALESCE(period,''), '[^0-9]', ''), '') AS UNSIGNED) AS period,
  clock AS clock_text,
  UPPER(LEFT(TRIM(team),16)) AS team_abbr,
  CAST(ROUND(CAST(COALESCE(NULLIF(h_pts,''),'0') AS DECIMAL(10,3))) AS SIGNED) AS home_score,
  CAST(ROUND(CAST(COALESCE(NULLIF(a_pts,''),'0') AS DECIMAL(10,3))) AS SIGNED) AS away_score,

  LOWER(TRIM(type)) AS play_type
FROM pbp2023
WHERE TRIM(COALESCE(team,'')) <> '';

-- Sahej
INSERT INTO league(code, name)
VALUES ('NBA','National Basketball Association')
ON DUPLICATE KEY UPDATE name = VALUES(name);

ALTER TABLE team MODIFY code VARCHAR(32) NOT NULL;

INSERT INTO team(league_id, code, name, city)
SELECT l.league_id, x.code, x.code, ''
FROM (
  SELECT DISTINCT UPPER(TRIM(home_abbr)) AS code FROM stg_games
  UNION
  SELECT DISTINCT UPPER(TRIM(away_abbr)) FROM stg_games
) x
JOIN league l ON l.code='NBA'
LEFT JOIN team t ON t.league_id=l.league_id AND t.code=x.code
WHERE t.team_id IS NULL;

INSERT INTO team(league_id, code, name, city)
SELECT l.league_id, 'TEST', 'Test Team', 'Nowhere'
FROM league l WHERE l.code='NBA'
ON DUPLICATE KEY UPDATE
  league_id = VALUES(league_id),
  name = VALUES(name),
  city = VALUES(city);

INSERT INTO game (game_id, league_id, season, date_utc, home_team_id, away_team_id, venue)
SELECT src.game_id, src.league_id, src.season, src.date_utc, src.home_team_id, src.away_team_id, src.venue
FROM (
  SELECT
    g.game_id,
    l.league_id,
    g.season_id AS season,
    g.game_date AS date_utc,
    th.team_id AS home_team_id,
    ta.team_id AS away_team_id,
    g.arena AS venue
  FROM stg_games g
  JOIN league l ON l.code='NBA'
  JOIN team th ON th.league_id=l.league_id AND th.code = UPPER(TRIM(g.home_abbr))
  JOIN team ta ON ta.league_id=l.league_id AND ta.code = UPPER(TRIM(g.away_abbr))
) AS src
ON DUPLICATE KEY UPDATE
  season       = src.season,
  date_utc     = src.date_utc,
  home_team_id = src.home_team_id,
  away_team_id = src.away_team_id,
  venue        = src.venue;
  
  
-- Yashoneel
INSERT INTO player(player_id, team_id, name, position)
SELECT sp.id, NULL, sp.name, NULL
FROM stg_players sp
ON DUPLICATE KEY UPDATE name = VALUES(name);


INSERT INTO play(game_id, event_idx, clock_text, team_id, play_type, home_score, away_score, score_diff_post)
SELECT s.game_id,
       NULL,
       s.clock_text,
       t.team_id,
       s.play_type,
       s.home_score,
       s.away_score,
       s.home_score - s.away_score
FROM stg_pbp s
JOIN game g  ON g.game_id = s.game_id
JOIN team th ON th.team_id = g.home_team_id
JOIN team ta ON ta.team_id = g.away_team_id
JOIN team t  ON t.code = s.team_abbr
WHERE s.team_abbr IN (th.code, ta.code);

/* ===========================
   CRUD DEMO (Create/Read/Update/Delete)
   =========================== */
   
-- Sahej
INSERT INTO game (game_id, league_id, season, date_utc, home_team_id, away_team_id, venue)
SELECT src.game_id, src.league_id, src.season, src.date_utc, src.home_team_id, src.away_team_id, src.venue
FROM (
  SELECT
    999001 AS game_id,
    l.league_id AS league_id,
    '2024' AS season,
    DATE('2024-11-01') AS date_utc,
    th.team_id AS home_team_id, 
    ta.team_id AS away_team_id, 
    'Demo Venue' AS venue
  FROM league l
  JOIN team th ON th.league_id=l.league_id AND th.code='TEST'
  JOIN team ta ON ta.league_id=l.league_id AND ta.code='1610'
  WHERE l.code='NBA'
) AS src
ON DUPLICATE KEY UPDATE
  date_utc = src.date_utc,
  home_team_id = src.home_team_id,
  away_team_id = src.away_team_id,
  venue = src.venue;
  
INSERT INTO player(player_id, team_id, name, position)
VALUES (99990001, (SELECT team_id FROM team WHERE code='TEST'), 'Demo Scorer', NULL)
ON DUPLICATE KEY UPDATE team_id=VALUES(team_id), name=VALUES(name);

INSERT INTO play(game_id, event_idx, clock_text, team_id, play_type, home_score, away_score, score_diff_post, notes)
SELECT 999001, 1, '12:00', (SELECT team_id FROM team WHERE code='TEST'), 'two_pt_made', 2, 0, 2, 'First bucket';

-- Yashoneel
SELECT g.game_id, g.date_utc, ht.code AS home, at.code AS away,
       COUNT(p.play_id) AS total_plays,
       MAX(p.home_score) AS final_home, MAX(p.away_score) AS final_away
FROM game g
LEFT JOIN play p ON p.game_id=g.game_id
JOIN team ht ON ht.team_id=g.home_team_id
JOIN team at ON at.team_id=g.away_team_id
WHERE g.game_id=999001
GROUP BY g.game_id;

SELECT p.game_id, p.clock_text, t.code AS team, p.play_type, p.home_score, p.away_score, p.notes
FROM play p
JOIN team t ON t.team_id=p.team_id
WHERE p.game_id=999001
ORDER BY p.play_id
LIMIT 10;

UPDATE player SET name='Demo Scorer Jr.' WHERE player_id=99990001;
UPDATE play   SET notes='Marked as clutch example' WHERE game_id=999001 AND event_idx=1;

DELETE FROM play WHERE game_id=999001 AND event_idx=1;


/* ===========================
	Analysis queries
   =========================== */

-- Sahej
-- Top 10 games by play count
SELECT g.game_id, g.date_utc, ht.code AS home, at.code AS away, COUNT(*) AS play_count
FROM play p
JOIN game g ON g.game_id=p.game_id
JOIN team ht ON ht.team_id=g.home_team_id
JOIN team at ON at.team_id=g.away_team_id
GROUP BY g.game_id
ORDER BY play_count DESC
LIMIT 10;

-- Yashoneel
-- Teams with most 'made' events (naive scoring proxy)
SELECT t.code, COUNT(*) AS scoring_like_events
FROM play p
JOIN team t ON t.team_id=p.team_id
WHERE p.play_type LIKE '%made%'
GROUP BY t.code
ORDER BY scoring_like_events DESC
LIMIT 10;



-- Games with team labels
CREATE OR REPLACE VIEW v_games AS
SELECT
  g.game_id, g.season, g.date_utc,
  ht.code AS home_code, ht.name AS home_name,
  at.code AS away_code, at.name AS away_name,
  g.venue
FROM game g
JOIN team ht ON ht.team_id = g.home_team_id
JOIN team at ON at.team_id = g.away_team_id;

-- Play-by-play fact with team label and simple period from clock
CREATE OR REPLACE VIEW v_plays AS
SELECT
  p.play_id, p.game_id, p.clock_text, p.play_type,
  p.home_score, p.away_score, p.score_diff_post,
  t.code AS team_code, t.name AS team_name
FROM play p
JOIN team t ON t.team_id = p.team_id;

-- Team lookup (small dimension)
CREATE OR REPLACE VIEW v_teams AS
SELECT t.team_id, t.code, t.name, t.city
FROM team t;

-- Game-level aggregates (quick viz starter)
CREATE OR REPLACE VIEW v_game_summary AS
SELECT
  g.game_id, g.date_utc,
  ht.code AS home_code, at.code AS away_code,
  COUNT(p.play_id)          AS plays_total,
  MAX(p.home_score)         AS final_home_score,
  MAX(p.away_score)         AS final_away_score,
  MAX(p.score_diff_post)    AS max_lead_home
FROM game g
JOIN team ht ON ht.team_id=g.home_team_id
JOIN team at ON at.team_id=g.away_team_id
LEFT JOIN play p ON p.game_id=g.game_id
GROUP BY g.game_id;

USE sports_engagement_proj;

CREATE OR REPLACE VIEW v_game_summary AS
WITH last_play AS (
  SELECT *
       , ROW_NUMBER() OVER (
           PARTITION BY game_id
           ORDER BY 
             -- prefer explicit sequence if you have it
             COALESCE(event_idx, play_id) DESC, play_id DESC
         ) AS rn
  FROM play
)
SELECT
  g.game_id,
  g.date_utc,
  ht.code AS home_code,
  at.code AS away_code,
  COUNT(p.play_id)                               AS plays_total,
  -- final scores from the last play row (rn = 1)
  COALESCE(MAX(CASE WHEN lp.rn = 1 THEN lp.home_score END), 0) AS final_home_score,
  COALESCE(MAX(CASE WHEN lp.rn = 1 THEN lp.away_score END), 0) AS final_away_score,
  -- simple home max lead across the game (fallback 0 if no plays)
  COALESCE(MAX(p.score_diff_post), 0)            AS max_lead_home
FROM game g
JOIN team ht ON ht.team_id = g.home_team_id
JOIN team at ON at.team_id = g.away_team_id
LEFT JOIN play p  ON p.game_id  = g.game_id
LEFT JOIN last_play lp ON lp.game_id = g.game_id AND lp.rn = 1
GROUP BY g.game_id, g.date_utc, home_code, away_code;

CREATE OR REPLACE VIEW v_game_summary AS
WITH
plays_norm AS (
  SELECT
    CAST(p.game_id AS UNSIGNED) AS game_id,
    p.play_id,
    p.home_score,
    p.away_score,
    p.score_diff_post,
    COALESCE(p.event_idx, p.play_id) AS seq
  FROM play p
),
last_play AS (
  SELECT pn.*
       , ROW_NUMBER() OVER (PARTITION BY pn.game_id ORDER BY pn.seq DESC, pn.play_id DESC) AS rn
  FROM plays_norm pn
)
SELECT
  g.game_id,
  g.date_utc,
  ht.code AS home_code,
  at.code AS away_code,
  COALESCE(COUNT(pn.play_id), 0)                                        AS plays_total,
  COALESCE(MAX(CASE WHEN lp.rn=1 THEN lp.home_score END), 0)            AS final_home_score,
  COALESCE(MAX(CASE WHEN lp.rn=1 THEN lp.away_score END), 0)            AS final_away_score,
  COALESCE(MAX(pn.score_diff_post), 0)                                   AS max_lead_home
FROM game g
JOIN team ht ON ht.team_id=g.home_team_id
JOIN team at ON at.team_id=g.away_team_id
LEFT JOIN plays_norm pn ON pn.game_id = g.game_id
LEFT JOIN last_play lp  ON lp.game_id = g.game_id AND lp.rn = 1
GROUP BY g.game_id, g.date_utc, home_code, away_code;



-- 1) Games with team labels
SELECT * FROM v_games;

-- 2) Play-by-play (analysis-ready)
SELECT * FROM v_plays;

-- 3) Game-level aggregates / KPIs
SELECT * FROM v_game_summary;

-- 4) Team lookup (dimension)
SELECT * FROM v_teams;

CREATE OR REPLACE VIEW v_game_summary AS
SELECT
  g.game_id,
  g.date_utc,
  ht.code AS home_code,
  at.code AS away_code,
  COUNT(p.play_id) AS plays_total
FROM game g
JOIN team ht ON ht.team_id = g.home_team_id
JOIN team at ON at.team_id = g.away_team_id
LEFT JOIN play p ON p.game_id = g.game_id
GROUP BY g.game_id, g.date_utc, home_code, away_code;

SELECT * FROM v_game_summary WHERE game_id = 22200168;

CREATE OR REPLACE VIEW v_game_summary AS
SELECT
  g.game_id,
  g.date_utc,
  ht.code AS home_code,
  at.code AS away_code,
  COUNT(p.play_id) AS plays_total,

  COALESCE((
    SELECT lp.home_score
    FROM play lp
    WHERE lp.game_id = g.game_id
    ORDER BY COALESCE(lp.event_idx, lp.play_id) DESC, lp.play_id DESC
    LIMIT 1
  ),0) AS final_home_score,

  COALESCE((
    SELECT lp.away_score
    FROM play lp
    WHERE lp.game_id = g.game_id
    ORDER BY COALESCE(lp.event_idx, lp.play_id) DESC, lp.play_id DESC
    LIMIT 1
  ),0) AS final_away_score,

  COALESCE(MAX(p.score_diff_post),0) AS max_lead_home
FROM game g
JOIN team ht ON ht.team_id = g.home_team_id
JOIN team at ON at.team_id = g.away_team_id
LEFT JOIN play p ON p.game_id = g.game_id
GROUP BY g.game_id, g.date_utc, home_code, away_code;

SELECT * FROM v_game_summary WHERE game_id = 22200168;


select * from players;



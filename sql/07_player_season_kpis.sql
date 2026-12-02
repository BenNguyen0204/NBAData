-- TS%, eFG%, Usage %, Percentile Rank (+ Per-36)

DROP VIEW IF EXISTS player_season_kpis;

CREATE VIEW player_season_kpis AS
WITH totals AS (
    SELECT
        player_id,
        player_name,
        (ARRAY_AGG(team ORDER BY game_date DESC))[1] AS team, -- latest team if traded
        COUNT(*) AS games,
        SUM(min) AS min,
        SUM(pts) AS pts,
        SUM(reb) AS reb,
        SUM(ast) AS ast,
        SUM(fgm) AS fgm,
        SUM(fga) AS fga,
        SUM(fg3m) AS fg3m,
        SUM(fta) AS fta,
        SUM(tov) AS tov,
        SUM(game_score) AS game_score,
        SUM(tm_min) AS tm_min,
        SUM(tm_fga) AS tm_fga,
        SUM(tm_fta) AS tm_fta,
        SUM(tm_tov) AS tm_tov
    FROM player_game_base
    GROUP BY player_id, player_name
),

kpis AS (
    SELECT
        player_id,
        player_name,
        team,
        games,
        min AS total_min,
        ROUND(min::numeric / games, 1) AS mpg,
        ROUND(game_score / games, 1) AS game_score_avg,

        -- Shooting
        ROUND(pts / NULLIF(2 * (fga + 0.44 * fta), 0), 3) AS ts_pct,
        ROUND((fgm + 0.5 * fg3m) / NULLIF(fga, 0), 3) AS efg_pct,

        -- Usage
        ROUND(100 * (fga + 0.44 * fta + tov) * (tm_min / 5.0) / NULLIF(min * (tm_fga + 0.44 * tm_fta + tm_tov), 0), 1) AS usg_pct,

        -- Per 36 (only players with 300+ minutes)
        CASE WHEN min >= 300 THEN ROUND(36.0 * pts / min, 1) END AS pts_per36,
        CASE WHEN min >= 300 THEN ROUND(36.0 * reb / min, 1) END AS reb_per36,
        CASE WHEN min >= 300 THEN ROUND(36.0 * ast / min, 1) END AS ast_per36,

        -- Percentile rank group: 20+ games and 15+ MPG
        games >= 20 AND min::numeric / games >= 15 AS is_qualified
    FROM totals
)

-- Percentile Rank (0-100) among qualified players, league-wide (no position yet)
SELECT
    *,
    CASE WHEN is_qualified THEN ROUND(100 * PERCENT_RANK() OVER (PARTITION BY is_qualified ORDER BY ts_pct)) END AS ts_pct_pctile,
    CASE WHEN is_qualified THEN ROUND(100 * PERCENT_RANK() OVER (PARTITION BY is_qualified ORDER BY usg_pct)) END AS usg_pct_pctile,
    CASE WHEN is_qualified THEN ROUND(100 * PERCENT_RANK() OVER (PARTITION BY is_qualified ORDER BY game_score_avg)) END AS game_score_pctile
FROM kpis;
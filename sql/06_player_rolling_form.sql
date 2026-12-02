-- Rolling form, Form trend, Minutes load (7-day)

DROP VIEW IF EXISTS player_rolling_form CASCADE;

CREATE VIEW player_rolling_form AS
SELECT
    player_id,
    player_name,
    team,
    game_date,
    min,
    pts,
    game_score,
    ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY game_date) AS game_num,

    -- Last 10 games
    ROUND(AVG(game_score) OVER last_10, 1) AS rolling_10_game_score,
    ROUND(SUM(pts) OVER last_10 / NULLIF(2 * (SUM(fga) OVER last_10 + 0.44 * SUM(fta) OVER last_10), 0), 3) AS rolling_10_ts_pct,

    -- Season average
    ROUND(AVG(game_score) OVER season, 1) AS season_avg_game_score,

    -- Form trend (positive = in form)
    ROUND(AVG(game_score) OVER last_10 - AVG(game_score) OVER season, 1) AS form_trend,

    -- Minutes in the last 7 calendar days
    SUM(min) OVER last_7_days AS min_last_7_days

FROM player_game_base
WINDOW
    last_10 AS (PARTITION BY player_id ORDER BY game_date ROWS BETWEEN 9 PRECEDING AND CURRENT ROW),
    last_7_days AS (PARTITION BY player_id ORDER BY game_date RANGE BETWEEN INTERVAL '6 days' PRECEDING AND CURRENT ROW),
    season AS (PARTITION BY player_id);

-- One row per player, form as of their last game (for top 5 / bottom 5)
CREATE VIEW player_form_latest AS
WITH ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (PARTITION BY player_id ORDER BY game_date DESC) AS recent_rank
    FROM player_rolling_form
)

SELECT
    player_id,
    player_name,
    team,
    game_date AS last_game_date,
    game_num AS games_played,
    rolling_10_game_score,
    rolling_10_ts_pct,
    season_avg_game_score,
    form_trend,
    min_last_7_days,
    RANK() OVER (PARTITION BY team ORDER BY form_trend DESC) AS team_form_rank
FROM ranked
WHERE recent_rank = 1
AND game_num >= 10;
-- ============================================================
-- GOLD LAYER: analytics mart with the opportunity score
--
-- Idea: districts where population and built-up surface grow fast
-- while grocery retail density stays low are under-served
-- ("gold mines" for retail expansion / development).
--
-- opportunity_score =
--     0.4 * population_growth (normalized)
--   + 0.3 * built-up_growth   (normalized)
--   + 0.3 * (1 - shop_density (normalized))   -- low saturation pulls the score UP
-- ============================================================

CREATE SCHEMA IF NOT EXISTS gold;

CREATE OR REPLACE TABLE gold.district_opportunity AS
WITH growth AS (
    -- pivot years into columns and compute 2015 -> 2025 growth rates
    SELECT
        district,
        MAX(CASE WHEN year = 2025 THEN population END) AS pop_2025,
        (MAX(CASE WHEN year = 2025 THEN population END)::DOUBLE
       / MAX(CASE WHEN year = 2015 THEN population END) - 1) * 100 AS pop_growth_pct,
        (MAX(CASE WHEN year = 2025 THEN built_km2 END)
       / MAX(CASE WHEN year = 2015 THEN built_km2 END) - 1) * 100 AS built_growth_pct
    FROM silver.district_metrics
    GROUP BY district
),
joined AS (
    SELECT
        g.*,
        s.shops_total,
        s.shops_total * 1000.0 / g.pop_2025 AS shops_per_1000
    FROM growth g
    JOIN silver.shops_by_district s USING (district)
),
scored AS (
    -- min-max normalization to 0..1 via window functions
    SELECT *,
        (pop_growth_pct   - MIN(pop_growth_pct)   OVER ()) / (MAX(pop_growth_pct)   OVER () - MIN(pop_growth_pct)   OVER ()) AS pop_n,
        (built_growth_pct - MIN(built_growth_pct) OVER ()) / (MAX(built_growth_pct) OVER () - MIN(built_growth_pct) OVER ()) AS built_n,
        (shops_per_1000   - MIN(shops_per_1000)   OVER ()) / (MAX(shops_per_1000)   OVER () - MIN(shops_per_1000)   OVER ()) AS shops_n
    FROM joined
)
SELECT
    district,
    pop_2025,
    ROUND(pop_growth_pct, 2)   AS pop_growth_pct,
    ROUND(built_growth_pct, 2) AS built_growth_pct,
    shops_total,
    ROUND(shops_per_1000, 2)   AS shops_per_1000,
    -- growth pulls the score up, retail saturation pulls it down
    ROUND(0.4 * pop_n + 0.3 * built_n + 0.3 * (1 - shops_n), 3) AS opportunity_score,
    RANK() OVER (ORDER BY 0.4 * pop_n + 0.3 * built_n + 0.3 * (1 - shops_n) DESC) AS rank
FROM scored
ORDER BY rank;

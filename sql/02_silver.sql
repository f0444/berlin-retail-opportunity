-- ============================================================
-- SILVER LAYER: cleaned & conformed tables
-- ============================================================

CREATE SCHEMA IF NOT EXISTS silver;

-- District metrics: typed fact table, built-up surface converted to km2
CREATE OR REPLACE TABLE silver.district_metrics AS
SELECT
    district,
    year,
    built_m2 / 1e6 AS built_km2,
    population
FROM bronze.district_year;

-- Shops: one aggregated row per district
CREATE OR REPLACE TABLE silver.shops_by_district AS
SELECT
    district,
    COUNT(*)                                    AS shops_total,
    COUNT(*) FILTER (shop_type = 'supermarket') AS supermarkets,
    COUNT(*) FILTER (shop_type = 'convenience') AS convenience
FROM bronze.shops
GROUP BY district;

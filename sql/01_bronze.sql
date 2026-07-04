-- ============================================================
-- BRONZE LAYER: raw data as-is
-- Sources:
--   * bronze_district_year.csv  – zonal statistics of GHSL rasters
--     (built-up surface m2 + population) per district per year,
--     produced by the Python pipeline (notebooks/berlin_retail.ipynb)
--   * bronze_shops.csv – grocery shops (supermarket / convenience)
--     from OpenStreetMap via Overpass API, spatially joined to districts
-- ============================================================

CREATE SCHEMA IF NOT EXISTS bronze;

CREATE OR REPLACE TABLE bronze.district_year AS
SELECT * FROM read_csv_auto('data/bronze_district_year.csv');

CREATE OR REPLACE TABLE bronze.shops AS
SELECT * FROM read_csv_auto('data/bronze_shops.csv');

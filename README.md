# Berlin Retail Opportunity Analysis

Geospatial analytics project: finding Berlin districts where **population and construction are growing fast while grocery retail density stays low** — under-served areas that represent expansion opportunities for retailers and developers.

**[→ Interactive dashboard on Tableau Public](https://public.tableau.com/app/profile/data.da8675/viz/berlin_retail/BerlinRetailOpportunityAnalysis)**

![Dashboard](img/dashboard.png)

## Key findings

| Rank | District | Pop. growth 2015→25 | Shops per 1,000 | Opportunity score |
|------|----------|--------------------:|----------------:|------------------:|
| 1 | Spandau | +7.4% | 0.42 | 0.973 |
| 2 | Treptow-Köpenick | +7.2% | 0.46 | 0.949 |
| 3 | Reinickendorf | +7.5% | 0.44 | 0.947 |
| … | | | | |
| 11 | Mitte | +4.8% | 1.21 | 0.189 |
| 12 | Friedrichshain-Kreuzberg | +4.4% | 1.65 | 0.000 |

Berlin's outer districts grew ~1.5× faster than the center over 2015–2025 while having **3–4× fewer grocery shops per capita**. The ranking passes an external sanity check: Spandau, the top district, is in fact where Berlin's largest current developments are located (Siemensstadt Square, Wasserstadt).

## Pipeline

```
GHSL rasters (built-up + population, 100 m)      OpenStreetMap (Overpass API)
        │                                                 │
        ▼  Python: zonal statistics                       ▼  Python: spatial join
  district × year table                          shops table (2,462 points)
        └────────────────────┬────────────────────────────┘
                             ▼
              DuckDB warehouse (medallion)
        bronze (raw) → silver (clean) → gold (mart)
                             │
                             ▼
              opportunity score + ranking
                             │
                             ▼
                  Tableau Public dashboard
```

## Data sources

* **[GHSL](https://human-settlement.emergency.copernicus.eu/)** (Global Human Settlement Layer, European Commission) — satellite-derived rasters built on Sentinel-2/Landsat imagery, 100 m resolution, Mollweide projection, tile R3_C20, epochs 2015/2020/2025:
  * `GHS-BUILT-S` — built-up surface (m² per cell)
  * `GHS-POP` — population estimates disaggregated onto the built-up grid
* **[Berlin geoportal](https://gdi.berlin.de/)** — official boundaries of the 12 districts (WFS → GeoJSON)
* **[OpenStreetMap](https://www.openstreetmap.org/)** via Overpass API — all `shop=supermarket` and `shop=convenience` objects in Berlin

## Method

1. **Zonal statistics** (`rasterstats`): district polygons reprojected to Mollweide and overlaid on each raster; pixel values summed per polygon → `district × year × built_m2 × population`. Sanity check: total 2025 population = 3.63 M, matching official Berlin figures.
2. **Spatial join** (`geopandas`): each OSM shop assigned to a district by point-in-polygon.
3. **SQL warehouse** (DuckDB, medallion architecture — see [`sql/`](sql/)): CTEs pivot years into growth rates, window functions min-max normalize the metrics, and the gold mart computes:

   ```
   opportunity_score = 0.4 · pop_growth + 0.3 · built_growth + 0.3 · (1 − shop_density)
   ```

   High growth pulls the score up; existing retail saturation pulls it down.
4. **Dashboard** (Tableau): choropleth map (GeoJSON spatial layer joined to the gold mart), ranking bar chart and a growth-vs-saturation scatter.

## Limitations

* OSM coverage is likely less complete in outer districts, which may slightly inflate their scores.
* Low shop density on the periphery partly reflects low-rise morphology rather than pure under-supply.
* GHS-POP 2025 is a model estimate (census disaggregated onto built-up surface), not a census count.
* Score weights (0.4/0.3/0.3) are an expert assumption; the SQL makes them trivial to re-tune.

## Repository structure

```
├── data/                  # bronze inputs + gold output (CSV), district boundaries (GeoJSON)
├── notebooks/
│   └── berlin_retail.ipynb   # full pipeline: rasters → tables → SQL → export
├── sql/
│   ├── 01_bronze.sql
│   ├── 02_silver.sql
│   └── 03_gold.sql
├── img/
└── requirements.txt
```

## Reproducing

```bash
pip install -r requirements.txt
```

Download the GHSL tile R3_C20 (GHS-BUILT-S and GHS-POP, epochs 2015/2020/2025, 100 m, Mollweide) into `~/Downloads`, then run `notebooks/berlin_retail.ipynb` top to bottom. The SQL layers can also be executed standalone against the CSVs in `data/`:

```python
import duckdb
con = duckdb.connect()
for f in ["sql/01_bronze.sql", "sql/02_silver.sql", "sql/03_gold.sql"]:
    con.execute(open(f).read())
```

## Tools

Python (geopandas, rasterio, rasterstats, shapely) · DuckDB (SQL) · Tableau Public

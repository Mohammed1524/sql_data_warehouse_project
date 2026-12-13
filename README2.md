# ASHRAE Energy Prediction – Data Warehouse Project

A 3-layer data warehouse (**Bronze → Silver → Gold**) built in **SQL Server** for the
[ASHRAE – Great Energy Predictor III](https://www.kaggle.com/competitions/ashrae-energy-prediction) dataset
(1,449 buildings, 16 sites, hourly meter readings and weather), followed by an **EDA** and a
**machine-learning model** (Python) built on top of the Gold layer.

<!-- Team: add member names here -->
**Course:** Data Mining – New Mansoura University (NMU)

---

## 1. Architecture and lineage

```mermaid
flowchart LR
    A["Kaggle CSV files<br/>train / weather_train / building_metadata"] -->|BULK INSERT| B[("Bronze<br/>schema raw")]
    B -->|"types, duplicates,<br/>air_temperature imputation"| C[("Silver<br/>schema silver")]
    C -->|"hourly to daily,<br/>weather per site/day"| D[("Gold<br/>schema gold")]
    D -->|"export CSV"| E["Python notebook<br/>EDA + ML model"]
    M[("metadata.source_registry<br/>metadata.data_lineage")] -.-> B
    M -.-> C
    M -.-> D
```

| Layer | Schema | Tables | Script |
|---|---|---|---|
| Bronze (raw, unchanged) | `raw` | `raw.building_metadata`, `raw.weather_train`, `raw.train` | `sql/ddl/01_init_database.sql` |
| Silver (clean, typed) | `silver` | `silver.building_metadata`, `silver.weather_train`, `silver.train` | `sql/ddl/02_init_silver_layer.sql`, `sql/dml/01_populate_silver_layer.sql` |
| Gold (analytics-ready) | `gold` | `gold.dim_building`, `gold.fact_energy_daily`, view `gold.vw_energy_daily_full` | `sql/ddl/03_init_gold_layer.sql`, `sql/dml/02_populate_gold_layer.sql`, `sql/ddl/05_semantic_view.sql` |
| Metadata / lineage | `metadata`, `quality` | `metadata.source_registry`, `metadata.data_lineage` | `sql/ddl/01_init_database.sql`, `sql/ddl/04_lineage_tracking.sql` |

> The Bronze layer is the schema **`raw`** (naming convention: `raw` = Bronze, see `docs/bronze/naming_conventions.md`).

Row counts recorded in the audit reports (SQL Server, 2026-11-15):

| Object | Rows |
|---|---|
| `raw.building_metadata` / `silver.building_metadata` / `gold.dim_building` | 1,449 |
| `raw.weather_train` / `silver.weather_train` | 139,773 |
| `raw.train` / `silver.train` | 20,216,100 |
| `gold.fact_energy_daily` | 845,701 |

---

## 2. Gold layer, semantic layer and rules

```mermaid
erDiagram
    DIM_BUILDING ||--o{ FACT_ENERGY_DAILY : "building_id"
    DIM_BUILDING {
        int building_id PK
        int site_id
        varchar primary_use
        int square_feet
        int year_built
        int floor_count
    }
    FACT_ENERGY_DAILY {
        int building_id PK,FK
        tinyint meter PK
        date reading_date PK
        int site_id
        float daily_energy_consumption
        float average_hourly_reading
        float maximum_hourly_reading
        float minimum_hourly_reading
        int reading_count
        float average_air_temperature
        float average_cloud_coverage
        float average_dew_temperature
        float total_precipitation
        float average_sea_level_pressure
        float average_wind_speed
    }
```

| Item | Definition |
|---|---|
| Grain of `fact_energy_daily` | one row per `building_id` + `meter` + `reading_date` |
| Grain of `dim_building` | one row per `building_id` |
| Fact → dimension join | `building_id`, many-to-one (INNER JOIN; no orphan facts are loaded) |
| Weather join | Silver weather is aggregated to **site + day first**, then joined by `site_id` + `reading_date`, so energy totals are never multiplied |
| Meter types | `0` Electricity, `1` Chilled Water, `2` Steam, `3` Hot Water – never summed together |
| Semantic view | `gold.vw_energy_daily_full` (fact + building attributes in one flat view) |

Business rules: `daily_energy_consumption >= 0`; `reading_count` between 1 and 24 (a day with fewer than 24 readings has an under-stated sum);
weather values are identical for all buildings of the same site and date.

Full column descriptions: [`docs/gold_layer_data_dictionary.md`](docs/gold_layer_data_dictionary.md).

---

## 3. Repository structure

```
.
├── README.md
├── LICENSE
├── data/raw/                      # local only – raw Kaggle CSVs (git-ignored)
├── docs/
│   ├── project_idea_and_questions.md
│   ├── bronze/                    # ingestion audit report, data dictionary, naming conventions
│   ├── silver/                    # silver README, audit report, data dictionary
│   ├── README_GOLD_LAYER.md
│   ├── gold_layer_data_dictionary.md
│   └── gold_layer_audit_report.md
├── sql/
│   ├── ddl/                       # 01 database + bronze, 02 silver, 03 gold, 04 lineage, 05 semantic view
│   ├── dml/                       # 01 populate silver, 02 populate gold
│   ├── quality/                   # 01 bronze, 02 silver, 03 gold data-quality checks
│   ├── eda/                       # 04 exploratory data analysis (SQL)
│   └── export/                    # 06 export Gold tables to CSV for the notebook
├── python/
│   ├── energy_analysis.ipynb      # EDA + ML model
│   └── requirements.txt
└── tests/
```

---

## 4. How to run

**Requirements:** Microsoft SQL Server, SQL Server Management Studio (SSMS), Python 3.9+ (or Google Colab).

### 4.1 Data
1. Download `train.csv`, `weather_train.csv` and `building_metadata.csv` from the
   [Kaggle competition page](https://www.kaggle.com/competitions/ashrae-energy-prediction/data).
2. Put them in `data/raw/` (they are git-ignored).
3. In `sql/ddl/01_init_database.sql`, change the three `BULK INSERT ... FROM '<path>'` lines to the location of the files on your machine.

### 4.2 SQL Server (run in this order, in SSMS connected to `localhost`)

| # | Script | Purpose |
|---|---|---|
| 1 | `sql/ddl/01_init_database.sql` | Create database `dm_course`, schemas, source registry, **Bronze** tables, load CSVs |
| 2 | `sql/quality/01_data_quality_checks.sql` | Bronze data-quality report |
| 3 | `sql/ddl/02_init_silver_layer.sql` | Create **Silver** tables |
| 4 | `sql/dml/01_populate_silver_layer.sql` | Bronze → Silver (long running: about 20 million rows) |
| 5 | `sql/quality/02_silver_data_quality_checks.sql` | Silver checks |
| 6 | `sql/ddl/03_init_gold_layer.sql` | Create **Gold** tables |
| 7 | `sql/dml/02_populate_gold_layer.sql` | Silver → Gold (full rebuild in one transaction) |
| 8 | `sql/quality/03_gold_data_quality_checks.sql` | Gold checks (keys, orphans, totals vs Silver) |
| 9 | `sql/ddl/04_lineage_tracking.sql` | Row-level lineage columns + `metadata.data_lineage` |
| 10 | `sql/ddl/05_semantic_view.sql` | Semantic view `gold.vw_energy_daily_full` |
| 11 | `sql/eda/04_exploratory_data_analysis.sql` | EDA queries on Gold |
| 12 | `sql/export/06_export_gold_for_ml.sql` | Export `fact_energy_daily.csv` and `dim_building.csv` |

### 4.3 Python notebook (EDA + ML)
1. Put `fact_energy_daily.csv` and `dim_building.csv` (from step 12) next to the notebook, in `python/` (git-ignored).
2. `pip install -r python/requirements.txt` (not needed in Colab).
3. Open `python/energy_analysis.ipynb` and use **Restart & Run all**. The Random Forest and cross-validation cells take a few minutes.
4. Outputs created next to the notebook: `best_energy_model.pkl` (local, git-ignored) and `model_metrics.json` (small – can be committed).

---

## 5. Data quality (Bronze, from the ingestion audit)

| Check | Result |
|---|---|
| `air_temperature` completeness | 99.96% (55 missing values) |
| `cloud_coverage` completeness | 50.51% |
| `year_built` completeness | 46.58% |
| Negative `meter_reading` values | 0 |
| Duplicate `(building_id, meter, timestamp)` | 0 (in 20.2 million rows) |

Silver and Gold results are in `docs/silver/silver_layer_audit_report.md` and `docs/gold_layer_audit_report.md`.

---

## 6. Exploratory data analysis

* **SQL EDA:** `sql/eda/04_exploratory_data_analysis.sql` – dataset overview, missing values, incomplete days, descriptive statistics and IQR outliers per meter, monthly trend, consumption by building use, top buildings, and consumption by temperature band.
* **Python EDA:** first cells of `python/energy_analysis.ipynb` – data quality, zero readings by site, extreme values, seasonality per meter, temperature vs. consumption, Spearman correlation.
* **Analytical questions answered on Gold:** `docs/project_idea_and_questions.md`.

---

## 7. Machine-learning model

**Task:** predict `daily_energy_consumption` (regression) for a building and meter on a given day, from building attributes, daily site weather and calendar features.

| Design choice | Detail |
|---|---|
| Input | `gold.fact_energy_daily` + `gold.dim_building` (exported to CSV) |
| Rows used | complete days only (`reading_count = 24`) |
| Target | `log1p(daily_energy_consumption)` – the target is highly skewed |
| Split | **chronological by date** (first 80% of dates for training, last 20% for testing) – no random split |
| Outlier handling | trimming limits are computed from the **training period only**; the test set is never trimmed |
| Features | `square_feet`, `primary_use`, `site_id`, `meter`, daily weather (temperature, dew point, cloud cover, precipitation, pressure, wind), month (sin/cos), day of week, weekend flag, and a building+meter historical mean (computed on training rows only, out-of-fold) |
| Excluded on purpose | `energy_per_sqft` and the hourly reading range (computed from the target → leakage); `year_built` and `floor_count` (too many NULLs) |
| Models | Ridge, Random Forest, Histogram Gradient Boosting |
| Baselines | global median, and the building's own historical mean |
| Metrics | RMSLE and R² on the log scale (primary); MAE, RMSE, R² on the raw scale (secondary) |
| Validation | `TimeSeriesSplit` cross-validation on the training period, same log scale as the test metrics |
| Diagnostics | permutation importance, residuals by meter and by month |

**Results** – run the notebook and copy the numbers from its *Final model report* cell (also saved in `model_metrics.json`):

| Model | Test RMSLE | Test R² (log) | CV R² (log), mean ± std |
|---|---|---|---|
| Building historical-mean baseline | TBD | TBD | – |
| Best model (name from the notebook) | TBD | TBD | TBD |

### Known limitations
* The data covers a single calendar year, so the test period is a season the model has not seen.
* The four meter types have different physical units and are modelled in one target (the `meter` column is a feature; errors are reported per meter).
* Zero-consumption rows (possible meter outages) are kept; their share per site is reported in the EDA.
* Model comparison and selection use the same test period and no hyper-parameter tuning was done.

---

## 8. Documentation index

| Topic | File |
|---|---|
| Project idea, sources, analytical questions | `docs/project_idea_and_questions.md` |
| Bronze: ingestion audit, data dictionary, naming conventions | `docs/bronze/` |
| Silver: README, audit report, data dictionary | `docs/silver/` |
| Gold: README, audit report, data dictionary | `docs/README_GOLD_LAYER.md`, `docs/gold_layer_audit_report.md`, `docs/gold_layer_data_dictionary.md` |

## 9. License
MIT – see [`LICENSE`](LICENSE).

-- ============================================================
-- 06_export_gold_for_ml.sql
-- Exports the two Gold tables that the Python notebook reads.
-- Run AFTER 04_lineage_tracking.sql (it adds source_layer / loaded_at).
--
-- The notebook (python/energy_analysis.ipynb) names the CSV columns BY POSITION,
-- so keep EXACTLY this column order:
--   fact_energy_daily.csv -> 17 columns
--   dim_building.csv      -> 8 columns
-- A header row is allowed (the notebook detects and skips it).
-- ============================================================
USE dm_course;
GO

-- 1) fact_energy_daily.csv  (17 columns)
SELECT
    building_id, meter, reading_date, site_id,
    daily_energy_consumption, average_hourly_reading,
    maximum_hourly_reading, minimum_hourly_reading, reading_count,
    average_air_temperature, average_cloud_coverage,
    average_dew_temperature, total_precipitation,
    average_sea_level_pressure, average_wind_speed,
    source_layer, loaded_at
FROM gold.fact_energy_daily
ORDER BY building_id, meter, reading_date;
GO

-- 2) dim_building.csv  (8 columns)
SELECT
    building_id, site_id, primary_use, square_feet,
    year_built, floor_count, source_layer, loaded_at
FROM gold.dim_building
ORDER BY building_id;
GO

/* ---- Faster alternative for the 845k-row fact table: bcp (run in a normal terminal, not in SSMS) ----
bcp "SELECT building_id,meter,reading_date,site_id,daily_energy_consumption,average_hourly_reading,maximum_hourly_reading,minimum_hourly_reading,reading_count,average_air_temperature,average_cloud_coverage,average_dew_temperature,total_precipitation,average_sea_level_pressure,average_wind_speed,source_layer,loaded_at FROM dm_course.gold.fact_energy_daily ORDER BY building_id,meter,reading_date" queryout fact_energy_daily.csv -c -t, -S localhost -T

bcp "SELECT building_id,site_id,primary_use,square_feet,year_built,floor_count,source_layer,loaded_at FROM dm_course.gold.dim_building ORDER BY building_id" queryout dim_building.csv -c -t, -S localhost -T

(bcp writes no header row and writes NULL as an empty field - both are handled by the notebook.)
Put the two CSV files next to the notebook in python/ . They are git-ignored on purpose (large data).
*/

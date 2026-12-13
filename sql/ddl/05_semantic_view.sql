-- ============================================================
-- 05_semantic_view.sql   (was: SQLQuery13.sql in the repo root)
-- Semantic layer: one denormalized view joining the fact with dim_building.
-- Run AFTER: 02_populate_gold_layer.sql
-- ============================================================
USE dm_course;
GO

CREATE OR ALTER VIEW gold.vw_energy_daily_full AS
SELECT
    f.building_id,
    f.site_id,
    b.primary_use,
    b.square_feet,
    b.year_built,
    b.floor_count,
    f.meter,
    f.reading_date,
    f.daily_energy_consumption,
    f.average_hourly_reading,
    f.maximum_hourly_reading,
    f.minimum_hourly_reading,
    f.reading_count,
    f.average_air_temperature,
    f.average_cloud_coverage,
    f.average_dew_temperature,
    f.total_precipitation,
    f.average_sea_level_pressure,
    f.average_wind_speed
FROM gold.fact_energy_daily AS f
INNER JOIN gold.dim_building AS b
    ON b.building_id = f.building_id;
GO

SELECT TOP 20 *
FROM gold.vw_energy_daily_full
WHERE daily_energy_consumption > 0;
GO
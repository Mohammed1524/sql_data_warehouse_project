USE dm_course;
GO

-- 1. Dataset overview
SELECT COUNT_BIG(*) AS daily_records, COUNT(DISTINCT building_id) AS buildings,
       COUNT(DISTINCT site_id) AS sites, MIN(reading_date) AS first_date,
       MAX(reading_date) AS last_date
FROM gold.fact_energy_daily;

-- 2. Missing values and incomplete days
SELECT COUNT_BIG(*) AS total_rows,
       COUNT_BIG(*) - COUNT_BIG(average_air_temperature) AS missing_temperature,
       COUNT_BIG(*) - COUNT_BIG(site_id) AS missing_site,
       SUM(CASE WHEN reading_count < 24 THEN 1 ELSE 0 END) AS days_under_24_readings
FROM gold.fact_energy_daily;

-- 3. Duplicate keys
SELECT building_id, meter, reading_date, COUNT(*) AS records
FROM gold.fact_energy_daily
GROUP BY building_id, meter, reading_date HAVING COUNT(*) > 1;

-- 4. Distribution and descriptive statistics by meter
SELECT DISTINCT meter, COUNT(*) OVER (PARTITION BY meter) AS records,
       MIN(daily_energy_consumption) OVER (PARTITION BY meter) AS minimum,
       AVG(daily_energy_consumption) OVER (PARTITION BY meter) AS mean,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY daily_energy_consumption) OVER (PARTITION BY meter) AS median,
       PERCENTILE_CONT(0.95) WITHIN GROUP (ORDER BY daily_energy_consumption) OVER (PARTITION BY meter) AS p95,
       MAX(daily_energy_consumption) OVER (PARTITION BY meter) AS maximum,
       STDEV(daily_energy_consumption) OVER (PARTITION BY meter) AS standard_deviation
FROM gold.fact_energy_daily;

-- 5. Monthly consumption trend (keep meter types separate)
SELECT DATEFROMPARTS(YEAR(reading_date), MONTH(reading_date), 1) AS month_start,
       meter, SUM(daily_energy_consumption) AS total_consumption,
       AVG(daily_energy_consumption) AS average_daily_building_consumption,
       COUNT(*) AS observed_building_days
FROM gold.fact_energy_daily GROUP BY DATEFROMPARTS(YEAR(reading_date), MONTH(reading_date), 1), meter
ORDER BY month_start, meter;

-- 6. Consumption by building use
SELECT b.primary_use, f.meter, COUNT(DISTINCT f.building_id) AS buildings,
       AVG(f.daily_energy_consumption) AS average_daily_consumption,
       AVG(f.daily_energy_consumption / NULLIF(b.square_feet, 0)) AS average_daily_consumption_per_sqft
FROM gold.fact_energy_daily f JOIN gold.dim_building b ON f.building_id = b.building_id
GROUP BY b.primary_use, f.meter ORDER BY f.meter, average_daily_consumption DESC;

-- 7. Highest-consuming buildings within each meter type
WITH totals AS (
 SELECT building_id, meter, SUM(daily_energy_consumption) AS total_consumption, COUNT(*) AS observed_days
 FROM gold.fact_energy_daily GROUP BY building_id, meter
), ranked AS (
 SELECT *, ROW_NUMBER() OVER (PARTITION BY meter ORDER BY total_consumption DESC, building_id) AS ranking FROM totals
)
SELECT * FROM ranked WHERE ranking <= 10 ORDER BY meter, ranking;

-- 8. Temperature relationship (complete observed days only)
SELECT meter, FLOOR(average_air_temperature / 5.0) * 5 AS temperature_band_start,
       AVG(daily_energy_consumption) AS average_daily_consumption, COUNT(*) AS observations
FROM gold.fact_energy_daily WHERE average_air_temperature IS NOT NULL AND reading_count = 24
GROUP BY meter, FLOOR(average_air_temperature / 5.0) * 5 ORDER BY meter, temperature_band_start;

-- 9. Potential outliers using the interquartile range (IQR)
WITH quartiles AS (
 SELECT DISTINCT meter,
 PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY daily_energy_consumption) OVER (PARTITION BY meter) AS q1,
 PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY daily_energy_consumption) OVER (PARTITION BY meter) AS q3
 FROM gold.fact_energy_daily
)
SELECT f.meter, COUNT(*) AS potential_outliers
FROM gold.fact_energy_daily f JOIN quartiles q ON f.meter=q.meter
WHERE f.daily_energy_consumption > q.q3 + 1.5*(q.q3-q.q1)
   OR f.daily_energy_consumption < q.q1 - 1.5*(q.q3-q.q1)
GROUP BY f.meter;

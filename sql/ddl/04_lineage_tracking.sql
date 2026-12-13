-- ============================================================
-- 04_lineage_tracking.sql   (was: sql/ddl/SQLQuery8.sql)
-- Adds row-level lineage columns (source_layer, loaded_at) to the Gold tables
-- and creates + fills metadata.data_lineage (table-level lineage).
-- Run AFTER: 03_init_gold_layer.sql and 02_populate_gold_layer.sql
-- Safe to re-run.
-- ============================================================
USE dm_course;
GO

/* 1) Add row-level lineage columns to Gold tables safely */
IF COL_LENGTH('gold.dim_building', 'source_layer') IS NULL
BEGIN
    ALTER TABLE gold.dim_building
    ADD source_layer VARCHAR(100) NOT NULL
            CONSTRAINT DF_gold_dim_building_source DEFAULT 'silver.building_metadata' WITH VALUES,
        loaded_at DATETIME2(0) NOT NULL
            CONSTRAINT DF_gold_dim_building_loaded DEFAULT SYSDATETIME() WITH VALUES;
END;
GO

IF COL_LENGTH('gold.fact_energy_daily', 'source_layer') IS NULL
BEGIN
    ALTER TABLE gold.fact_energy_daily
    ADD source_layer VARCHAR(100) NOT NULL
            CONSTRAINT DF_gold_fact_energy_source DEFAULT 'silver.train + silver.weather_train' WITH VALUES,
        loaded_at DATETIME2(0) NOT NULL
            CONSTRAINT DF_gold_fact_energy_loaded DEFAULT SYSDATETIME() WITH VALUES;
END;
GO

/* 2) Create end-to-end lineage tracking table in metadata schema */
IF OBJECT_ID(N'metadata.data_lineage', N'U') IS NULL
BEGIN
    CREATE TABLE metadata.data_lineage
    (
        lineage_id    INT IDENTITY(1,1) PRIMARY KEY,
        layer_name    VARCHAR(20)  NOT NULL,
        source_object VARCHAR(150) NOT NULL,
        target_object VARCHAR(150) NOT NULL,
        script_name   VARCHAR(150) NOT NULL,
        row_count     BIGINT       NULL,
        recorded_at   DATETIME2(0) NOT NULL DEFAULT SYSDATETIME()
    );
END;
GO

/* 3) Populate lineage records (rerunnable) */
DELETE FROM metadata.data_lineage;

INSERT INTO metadata.data_lineage (layer_name, source_object, target_object, script_name, row_count)
VALUES
('Bronze', 'building_metadata.csv', 'raw.building_metadata', 'sql/ddl/01_init_database.sql', (SELECT COUNT_BIG(*) FROM raw.building_metadata)),
('Bronze', 'weather_train.csv',     'raw.weather_train',     'sql/ddl/01_init_database.sql', (SELECT COUNT_BIG(*) FROM raw.weather_train)),
('Bronze', 'train.csv',             'raw.train',             'sql/ddl/01_init_database.sql', (SELECT COUNT_BIG(*) FROM raw.train)),
('Silver', 'raw.building_metadata', 'silver.building_metadata', 'sql/dml/01_populate_silver_layer.sql', (SELECT COUNT_BIG(*) FROM silver.building_metadata)),
('Silver', 'raw.weather_train',     'silver.weather_train',     'sql/dml/01_populate_silver_layer.sql', (SELECT COUNT_BIG(*) FROM silver.weather_train)),
('Silver', 'raw.train + silver.building_metadata', 'silver.train', 'sql/dml/01_populate_silver_layer.sql', (SELECT COUNT_BIG(*) FROM silver.train)),
('Gold',   'silver.building_metadata', 'gold.dim_building',     'sql/dml/02_populate_gold_layer.sql', (SELECT COUNT_BIG(*) FROM gold.dim_building)),
('Gold',   'silver.train + silver.weather_train + gold.dim_building', 'gold.fact_energy_daily', 'sql/dml/02_populate_gold_layer.sql', (SELECT COUNT_BIG(*) FROM gold.fact_energy_daily));
GO

SELECT * FROM metadata.data_lineage;
GO
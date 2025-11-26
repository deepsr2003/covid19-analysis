-- COVID-19 Data Import Script
-- Automated data import from CSV files with validation and error handling
-- Run this script after setup.sql to import all data

-- ====================================================================
-- DATA IMPORT CONFIGURATION
-- ====================================================================

USE covid19_analysis;

-- Disable foreign key checks temporarily for faster import
SET FOREIGN_KEY_CHECKS = 0;

-- Set session variables for import optimization
SET SESSION unique_checks = 0;
SET SESSION sql_log_bin = 0;
SET SESSION autocommit = 0;

-- ====================================================================
-- COUNTRY POPULATION DATA IMPORT
-- ====================================================================

SELECT 'Starting country population data import...' AS import_status;

-- Create temporary table for population data validation
CREATE TEMPORARY TABLE temp_population_import (
    country VARCHAR(100),
    population BIGINT,
    continent VARCHAR(50),
    gdp_per_capita DECIMAL(10,2),
    life_expectancy DECIMAL(4,1),
    import_status VARCHAR(20)
) ENGINE=InnoDB;

-- Import country population data
-- Note: Adjust the file path according to your MySQL secure_file_priv setting
LOAD DATA LOCAL INFILE 'data/country_population.csv'
INTO TABLE temp_population_import
FIELDS TERMINATED BY ',' 
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(country, population, continent, gdp_per_capita, life_expectancy)
SET import_status = 'imported';

-- Validate and clean population data
UPDATE temp_population_import 
SET import_status = 'validated'
WHERE 
    country IS NOT NULL 
    AND country != ''
    AND population > 0
    AND continent IS NOT NULL
    AND continent != '';

-- Remove invalid records
DELETE FROM temp_population_import WHERE import_status != 'validated';

-- Import validated data into main table
INSERT INTO country_population (country, population, continent, gdp_per_capita, life_expectancy)
SELECT country, population, continent, gdp_per_capita, life_expectancy
FROM temp_population_import
ON DUPLICATE KEY UPDATE
    population = VALUES(population),
    continent = VALUES(continent),
    gdp_per_capita = VALUES(gdp_per_capita),
    life_expectancy = VALUES(life_expectancy),
    updated_at = CURRENT_TIMESTAMP;

-- Get import statistics
SELECT 
    COUNT(*) AS countries_imported,
    SUM(population) AS total_population_imported,
    COUNT(DISTINCT continent) AS continents_covered
FROM temp_population_import;

SELECT 'Country population data import completed.' AS import_status;

-- ====================================================================
-- COVID CASES DATA IMPORT
-- ====================================================================

SELECT 'Starting COVID cases data import...' AS import_status;

-- Create temporary table for cases data validation
CREATE TEMPORARY TABLE temp_cases_import (
    country VARCHAR(100),
    date DATE,
    total_cases BIGINT,
    new_cases INT,
    total_deaths BIGINT,
    new_deaths INT,
    import_status VARCHAR(20)
) ENGINE=InnoDB;

-- Import COVID cases data
LOAD DATA LOCAL INFILE 'data/covid_cases_expanded.csv'
INTO TABLE temp_cases_import
FIELDS TERMINATED BY ',' 
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(country, date, total_cases, new_cases, total_deaths, new_deaths)
SET import_status = 'imported';

-- Validate and clean cases data
UPDATE temp_cases_import 
SET import_status = 'validated'
WHERE 
    country IS NOT NULL 
    AND country != ''
    AND date IS NOT NULL
    AND date >= '2020-01-01'
    AND total_cases >= 0
    AND new_cases >= 0
    AND total_deaths >= 0
    AND new_deaths >= 0;

-- Remove invalid records
DELETE FROM temp_cases_import WHERE import_status != 'validated';

-- Additional data validation and correction
UPDATE temp_cases_import 
SET 
    total_cases = 0,
    new_cases = 0,
    total_deaths = 0,
    new_deaths = 0
WHERE total_cases IS NULL OR total_cases < 0;

-- Import validated data into main table using prepared statement
INSERT INTO covid_cases (country, date, total_cases, new_cases, total_deaths, new_deaths)
SELECT country, date, total_cases, new_cases, total_deaths, new_deaths
FROM temp_cases_import
ON DUPLICATE KEY UPDATE
    total_cases = VALUES(total_cases),
    new_cases = VALUES(new_cases),
    total_deaths = VALUES(total_deaths),
    new_deaths = VALUES(new_deaths),
    updated_at = CURRENT_TIMESTAMP;

-- Get import statistics
SELECT 
    COUNT(*) AS case_records_imported,
    COUNT(DISTINCT country) AS countries_with_cases,
    MIN(date) AS earliest_case_date,
    MAX(date) AS latest_case_date,
    SUM(total_cases) AS total_cases_imported,
    SUM(total_deaths) AS total_deaths_imported
FROM temp_cases_import;

SELECT 'COVID cases data import completed.' AS import_status;

-- ====================================================================
-- COVID VACCINATIONS DATA IMPORT
-- ====================================================================

SELECT 'Starting COVID vaccinations data import...' AS import_status;

-- Create temporary table for vaccination data validation
CREATE TEMPORARY TABLE temp_vaccinations_import (
    country VARCHAR(100),
    date DATE,
    people_vaccinated BIGINT,
    people_fully_vaccinated BIGINT,
    total_vaccinations BIGINT,
    daily_vaccinations INT,
    import_status VARCHAR(20)
) ENGINE=InnoDB;

-- Import COVID vaccination data
LOAD DATA LOCAL INFILE 'data/covid_vaccinations_expanded.csv'
INTO TABLE temp_vaccinations_import
FIELDS TERMINATED BY ',' 
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(country, date, people_vaccinated, people_fully_vaccinated, total_vaccinations, daily_vaccinations)
SET import_status = 'imported';

-- Validate and clean vaccination data
UPDATE temp_vaccinations_import 
SET import_status = 'validated'
WHERE 
    country IS NOT NULL 
    AND country != ''
    AND date IS NOT NULL
    AND date >= '2020-01-01'
    AND people_vaccinated >= 0
    AND people_fully_vaccinated >= 0
    AND total_vaccinations >= 0
    AND daily_vaccinations >= 0;

-- Remove invalid records
DELETE FROM temp_vaccinations_import WHERE import_status != 'validated';

-- Additional data validation and correction
UPDATE temp_vaccinations_import 
SET 
    people_vaccinated = 0,
    people_fully_vaccinated = 0,
    total_vaccinations = 0,
    daily_vaccinations = 0
WHERE people_vaccinated IS NULL OR people_vaccinated < 0;

-- Import validated data into main table
INSERT INTO covid_vaccinations (country, date, people_vaccinated, people_fully_vaccinated, total_vaccinations, daily_vaccinations)
SELECT country, date, people_vaccinated, people_fully_vaccinated, total_vaccinations, daily_vaccinations
FROM temp_vaccinations_import
ON DUPLICATE KEY UPDATE
    people_vaccinated = VALUES(people_vaccinated),
    people_fully_vaccinated = VALUES(people_fully_vaccinated),
    total_vaccinations = VALUES(total_vaccinations),
    daily_vaccinations = VALUES(daily_vaccinations),
    updated_at = CURRENT_TIMESTAMP;

-- Get import statistics
SELECT 
    COUNT(*) AS vaccination_records_imported,
    COUNT(DISTINCT country) AS countries_with_vaccinations,
    MIN(date) AS earliest_vaccination_date,
    MAX(date) AS latest_vaccination_date,
    SUM(people_vaccinated) AS total_people_vaccinated,
    SUM(total_vaccinations) AS total_vaccinations_administered
FROM temp_vaccinations_import;

SELECT 'COVID vaccination data import completed.' AS import_status;

-- ====================================================================
-- DATA INTEGRITY VALIDATION
-- ====================================================================

SELECT 'Starting data integrity validation...' AS validation_status;

-- Check for orphaned records (countries without population data)
SELECT 
    'Orphaned case records' AS issue_type,
    COUNT(*) AS record_count,
    COUNT(DISTINCT cc.country) AS affected_countries
FROM covid_cases cc
LEFT JOIN country_population cp ON cc.country = cp.country
WHERE cp.country IS NULL

UNION ALL

SELECT 
    'Orphaned vaccination records' AS issue_type,
    COUNT(*) AS record_count,
    COUNT(DISTINCT cv.country) AS affected_countries
FROM covid_vaccinations cv
LEFT JOIN country_population cp ON cv.country = cp.country
WHERE cp.country IS NULL;

-- Data quality checks
SELECT 
    'Data Quality Summary' AS metric_type,
    COUNT(*) AS total_records,
    COUNT(DISTINCT country) AS unique_countries,
    MIN(date) AS earliest_date,
    MAX(date) AS latest_date
FROM covid_cases

UNION ALL

SELECT 
    'Cases Data Quality' AS metric_type,
    COUNT(*) AS total_records,
    COUNT(DISTINCT country) AS unique_countries,
    MIN(date) AS earliest_date,
    MAX(date) AS latest_date
FROM covid_vaccinations;

-- ====================================================================
-- FINALIZE IMPORT
-- ====================================================================

-- Re-enable constraints and checks
SET FOREIGN_KEY_CHECKS = 1;
SET SESSION unique_checks = 1;
-- SET SESSION sql_log_bin = 1; -- Commented out as it causes issues in transactions

-- Commit all changes
COMMIT;

-- Update summary view
CREATE OR REPLACE VIEW covid_summary AS
SELECT 
    'Data Import Complete' AS status,
    (SELECT COUNT(*) FROM country_population) AS total_countries,
    (SELECT SUM(total_cases) FROM covid_cases ORDER BY date DESC LIMIT 1) AS total_cases,
    (SELECT SUM(total_deaths) FROM covid_cases ORDER BY date DESC LIMIT 1) AS total_deaths,
    (SELECT SUM(people_vaccinated) FROM covid_vaccinations ORDER BY date DESC LIMIT 1) AS total_vaccinations;

-- ====================================================================
-- IMPORT COMPLETION REPORT
-- ====================================================================

SELECT 'COVID-19 Data Import Process Completed Successfully!' AS final_status,
       NOW() AS import_completed_at;

-- Final statistics report
SELECT 'Final Import Statistics' AS report_section,
       DATABASE() AS database_name;

SELECT 
    'Population Data' AS data_type,
    COUNT(*) AS records_imported,
    SUM(population) AS total_population,
    COUNT(DISTINCT continent) AS continents_covered
FROM country_population

UNION ALL

SELECT 
    'Cases Data' AS data_type,
    COUNT(*) AS records_imported,
    SUM(total_cases) AS total_cases,
    COUNT(DISTINCT country) AS countries_covered
FROM covid_cases

UNION ALL

SELECT 
    'Vaccination Data' AS data_type,
    COUNT(*) AS records_imported,
    SUM(people_vaccinated) AS total_vaccinated,
    COUNT(DISTINCT country) AS countries_covered
FROM covid_vaccinations;

-- Show table sizes for verification
SELECT 
    TABLE_NAME,
    ROUND(((DATA_LENGTH + INDEX_LENGTH) / 1024 / 1024), 2) AS table_size_mb,
    TABLE_ROWS AS estimated_rows
FROM information_schema.TABLES 
WHERE TABLE_SCHEMA = 'covid19_analysis'
ORDER BY (DATA_LENGTH + INDEX_LENGTH) DESC;
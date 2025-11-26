-- COVID-19 Analysis Database Setup Script
-- Complete database initialization and configuration
-- Run this script first to set up the entire analysis environment

-- ====================================================================
-- DATABASE CREATION AND CONFIGURATION
-- ====================================================================

-- Create the main database if it doesn't exist
CREATE DATABASE IF NOT EXISTS covid19_analysis 
CHARACTER SET utf8mb4 
COLLATE utf8mb4_unicode_ci;

-- Switch to the covid19_analysis database
USE covid19_analysis;

-- ====================================================================
-- TABLE CREATION
-- ====================================================================

-- Drop existing tables to ensure clean setup
DROP TABLE IF EXISTS covid_vaccinations;
DROP TABLE IF EXISTS covid_cases;
DROP TABLE IF EXISTS country_population;

-- Create country_population table
CREATE TABLE country_population (
    country VARCHAR(100) PRIMARY KEY,
    population BIGINT NOT NULL,
    continent VARCHAR(50) NOT NULL,
    gdp_per_capita DECIMAL(10,2),
    life_expectancy DECIMAL(4,1),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    -- Indexes for performance
    INDEX idx_continent (continent),
    INDEX idx_population (population),
    INDEX idx_gdp_per_capita (gdp_per_capita),
    INDEX idx_life_expectancy (life_expectancy)
) ENGINE=InnoDB;

-- Create covid_cases table
CREATE TABLE covid_cases (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    country VARCHAR(100) NOT NULL,
    date DATE NOT NULL,
    total_cases BIGINT DEFAULT 0,
    new_cases INT DEFAULT 0,
    total_deaths BIGINT DEFAULT 0,
    new_deaths INT DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    -- Unique constraint to prevent duplicate entries
    UNIQUE KEY unique_country_date (country, date),
    
    -- Indexes for performance optimization
    INDEX idx_country_date (country, date),
    INDEX idx_date (date),
    INDEX idx_total_cases (total_cases),
    INDEX idx_total_deaths (total_deaths),
    INDEX idx_new_cases (new_cases),
    INDEX idx_new_deaths (new_deaths),
    
    -- Foreign key constraint
    FOREIGN KEY (country) REFERENCES country_population(country) 
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Create covid_vaccinations table
CREATE TABLE covid_vaccinations (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    country VARCHAR(100) NOT NULL,
    date DATE NOT NULL,
    people_vaccinated BIGINT DEFAULT 0,
    people_fully_vaccinated BIGINT DEFAULT 0,
    total_vaccinations BIGINT DEFAULT 0,
    daily_vaccinations INT DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    
    -- Unique constraint to prevent duplicate entries
    UNIQUE KEY unique_country_date (country, date),
    
    -- Indexes for performance optimization
    INDEX idx_country_date (country, date),
    INDEX idx_date (date),
    INDEX idx_people_vaccinated (people_vaccinated),
    INDEX idx_people_fully_vaccinated (people_fully_vaccinated),
    INDEX idx_total_vaccinations (total_vaccinations),
    INDEX idx_daily_vaccinations (daily_vaccinations),
    
    -- Foreign key constraint
    FOREIGN KEY (country) REFERENCES country_population(country) 
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- ====================================================================
-- ADDITIONAL PERFORMANCE INDEXES
-- ====================================================================

-- Composite indexes for common query patterns
CREATE INDEX idx_cases_country_total ON covid_cases(country, total_cases);
CREATE INDEX idx_cases_country_deaths ON covid_cases(country, total_deaths);
CREATE INDEX idx_vaccinations_country_total ON covid_vaccinations(country, people_vaccinated);
CREATE INDEX idx_vaccinations_country_fully ON covid_vaccinations(country, people_fully_vaccinated);
CREATE INDEX idx_population_continent_gdp ON country_population(continent, gdp_per_capita);

-- ====================================================================
-- DATABASE CONFIGURATION AND OPTIMIZATION
-- ====================================================================

-- Set MySQL engine settings for better performance with large datasets
-- Note: Some settings may require SUPER privileges
-- SET GLOBAL innodb_buffer_pool_size = 1073741824; -- 1GB
-- SET GLOBAL innodb_log_file_size = 268435456; -- 256MB (may not be available in all MySQL versions)
-- SET GLOBAL query_cache_size = 67108864; -- 64MB (deprecated in newer MySQL versions)

-- Configure session settings for analytical queries
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,NO_ZERO_DATE,NO_ZERO_IN_DATE,ERROR_FOR_DIVISION_BY_ZERO';
SET SESSION optimizer_switch = 'derived_merge=on';
SET SESSION tmp_table_size = 67108864; -- 64MB
SET SESSION max_heap_table_size = 67108864; -- 64MB

-- ====================================================================
-- PREPARED STATEMENTS FOR COMMON OPERATIONS
-- ====================================================================

-- Prepare statement for upserting case data
DELIMITER //
CREATE PROCEDURE upsert_covid_cases(
    IN p_country VARCHAR(100),
    IN p_date DATE,
    IN p_total_cases BIGINT,
    IN p_new_cases INT,
    IN p_total_deaths BIGINT,
    IN p_new_deaths INT
)
BEGIN
    INSERT INTO covid_cases (country, date, total_cases, new_cases, total_deaths, new_deaths)
    VALUES (p_country, p_date, p_total_cases, p_new_cases, p_total_deaths, p_new_deaths)
    ON DUPLICATE KEY UPDATE
        total_cases = VALUES(total_cases),
        new_cases = VALUES(new_cases),
        total_deaths = VALUES(total_deaths),
        new_deaths = VALUES(new_deaths),
        updated_at = CURRENT_TIMESTAMP;
END //
DELIMITER ;

-- Prepare statement for upserting vaccination data
DELIMITER //
CREATE PROCEDURE upsert_covid_vaccinations(
    IN p_country VARCHAR(100),
    IN p_date DATE,
    IN p_people_vaccinated BIGINT,
    IN p_people_fully_vaccinated BIGINT,
    IN p_total_vaccinations BIGINT,
    IN p_daily_vaccinations INT
)
BEGIN
    INSERT INTO covid_vaccinations (country, date, people_vaccinated, people_fully_vaccinated, total_vaccinations, daily_vaccinations)
    VALUES (p_country, p_date, p_people_vaccinated, p_people_fully_vaccinated, p_total_vaccinations, p_daily_vaccinations)
    ON DUPLICATE KEY UPDATE
        people_vaccinated = VALUES(people_vaccinated),
        people_fully_vaccinated = VALUES(people_fully_vaccinated),
        total_vaccinations = VALUES(total_vaccinations),
        daily_vaccinations = VALUES(daily_vaccinations),
        updated_at = CURRENT_TIMESTAMP;
END //
DELIMITER ;

-- ====================================================================
-- VIEWS CREATION
-- ====================================================================

-- Create optimized views for BI and analysis
-- (These will be populated after data import)

-- Placeholder views that will be populated with data
CREATE OR REPLACE VIEW covid_summary AS
SELECT 
    'No Data Available' AS status,
    0 AS total_countries,
    0 AS total_cases,
    0 AS total_deaths,
    0 AS total_vaccinations;

-- ====================================================================
-- SETUP COMPLETION MESSAGE
-- ====================================================================

SELECT 'COVID-19 Analysis Database Setup Complete!' AS status,
       NOW() AS setup_completed_at,
       DATABASE() AS database_name;

-- Show table structure verification
SHOW TABLES;

-- Show indexes verification
SELECT 
    TABLE_NAME,
    INDEX_NAME,
    COLUMN_NAME,
    SEQ_IN_INDEX
FROM information_schema.STATISTICS 
WHERE TABLE_SCHEMA = 'covid19_analysis'
ORDER BY TABLE_NAME, INDEX_NAME, SEQ_IN_INDEX;
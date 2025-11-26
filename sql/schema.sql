-- COVID-19 Analysis Database Schema
-- MySQL 8.0+ compatible

-- Create database if not exists
CREATE DATABASE IF NOT EXISTS covid19_analysis;
USE covid19_analysis;

-- Drop tables if they exist (for clean re-creation)
DROP TABLE IF EXISTS covid_vaccinations;
DROP TABLE IF EXISTS covid_cases;
DROP TABLE IF EXISTS country_population;

-- Country Population Table
CREATE TABLE country_population (
    country VARCHAR(100) PRIMARY KEY,
    population BIGINT,
    continent VARCHAR(50),
    gdp_per_capita DECIMAL(10,2),
    life_expectancy DECIMAL(4,1),
    INDEX idx_continent (continent),
    INDEX idx_population (population)
);

-- COVID Cases Table
CREATE TABLE covid_cases (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    country VARCHAR(100),
    date DATE,
    total_cases BIGINT DEFAULT 0,
    new_cases INT DEFAULT 0,
    total_deaths BIGINT DEFAULT 0,
    new_deaths INT DEFAULT 0,
    INDEX idx_country_date (country, date),
    INDEX idx_date (date),
    INDEX idx_total_cases (total_cases),
    FOREIGN KEY (country) REFERENCES country_population(country) ON DELETE CASCADE
);

-- COVID Vaccinations Table  
CREATE TABLE covid_vaccinations (
    id BIGINT AUTO_INCREMENT PRIMARY KEY,
    country VARCHAR(100),
    date DATE,
    people_vaccinated BIGINT DEFAULT 0,
    people_fully_vaccinated BIGINT DEFAULT 0,
    total_vaccinations BIGINT DEFAULT 0,
    daily_vaccinations INT DEFAULT 0,
    INDEX idx_country_date (country, date),
    INDEX idx_date (date),
    INDEX idx_people_vaccinated (people_vaccinated),
    FOREIGN KEY (country) REFERENCES country_population(country) ON DELETE CASCADE
);

-- Create indexes for performance optimization
CREATE INDEX idx_cases_country_total ON covid_cases(country, total_cases);
CREATE INDEX idx_vaccinations_country_total ON covid_vaccinations(country, people_vaccinated);
CREATE INDEX idx_population_continent_gdp ON country_population(continent, gdp_per_capita);
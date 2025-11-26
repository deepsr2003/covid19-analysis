-- COVID-19 Analysis Runner Script
-- Complete analytical workflow execution
-- Run this script after data import to perform all analyses

-- ====================================================================
-- ANALYSIS EXECUTION CONFIGURATION
-- ====================================================================

USE covid19_analysis;

-- Set session for analytical queries
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,NO_ZERO_DATE,NO_ZERO_IN_DATE,ERROR_FOR_DIVISION_BY_ZERO';
SET SESSION optimizer_switch = 'derived_merge=on';
SET SESSION tmp_table_size = 134217728; -- 128MB
SET SESSION max_heap_table_size = 134217728; -- 128MB

SELECT 'Starting COVID-19 Analysis Execution...' AS analysis_status;

-- ====================================================================
-- STEP 1: CREATE OPTIMIZED VIEWS
-- ====================================================================

SELECT 'Creating optimized views for BI visualization...' AS step_status;

-- View 1: Percent Population Vaccinated
CREATE OR REPLACE VIEW percentpopulationvaccinated AS
SELECT 
    cv.country,
    cp.continent,
    cp.population,
    MAX(cv.people_vaccinated) AS max_people_vaccinated,
    (MAX(cv.people_vaccinated) / cp.population) * 100 AS percent_population_vaccinated,
    MAX(cv.people_fully_vaccinated) AS max_people_fully_vaccinated,
    (MAX(cv.people_fully_vaccinated) / cp.population) * 100 AS percent_fully_vaccinated,
    MAX(cv.total_vaccinations) AS total_vaccinations_administered
FROM covid_vaccinations cv
JOIN country_population cp ON cv.country = cp.country
GROUP BY cv.country, cp.continent, cp.population
HAVING MAX(cv.people_vaccinated) > 0;

-- View 2: Death Rate Analysis by Country
CREATE OR REPLACE VIEW deathrate_analysis AS
SELECT 
    cc.country,
    cp.continent,
    cp.population,
    MAX(cc.total_cases) AS max_total_cases,
    MAX(cc.total_deaths) AS max_total_deaths,
    (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 AS death_percentage,
    (MAX(cc.total_cases) / cp.population) * 100 AS percent_population_infected,
    (MAX(cc.total_deaths) / cp.population) * 100 AS death_rate_per_population
FROM covid_cases cc
JOIN country_population cp ON cc.country = cp.country
GROUP BY cc.country, cp.continent, cp.population
HAVING MAX(cc.total_cases) > 0;

-- View 3: Infection Trends with Rolling Metrics
CREATE OR REPLACE VIEW infection_trends AS
SELECT 
    cc.country,
    cc.date,
    cc.total_cases,
    cc.new_cases,
    cc.total_deaths,
    cc.new_deaths,
    cp.population,
    (cc.total_cases / cp.population) * 100 AS percent_population_infected,
    (cc.total_deaths / NULLIF(cc.total_cases, 0)) * 100 AS death_percentage,
    AVG(cc.new_cases) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_7day_avg_new_cases,
    AVG(cc.new_deaths) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_7day_avg_new_deaths
FROM covid_cases cc
JOIN country_population cp ON cc.country = cp.country;

-- View 4: Vaccination Progress Dashboard
CREATE OR REPLACE VIEW vaccination_progress_dashboard AS
SELECT 
    cv.country,
    cv.date,
    cv.people_vaccinated,
    cv.people_fully_vaccinated,
    cv.total_vaccinations,
    cv.daily_vaccinations,
    cp.population,
    (cv.people_vaccinated / cp.population) * 100 AS percent_vaccinated,
    (cv.people_fully_vaccinated / cp.population) * 100 AS percent_fully_vaccinated,
    SUM(cv.daily_vaccinations) OVER (
        PARTITION BY cv.country 
        ORDER BY cv.date 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_daily_vaccinations,
    LAG(cv.people_vaccinated, 30) OVER (
        PARTITION BY cv.country 
        ORDER BY cv.date
    ) AS people_vaccinated_30_days_ago
FROM covid_vaccinations cv
JOIN country_population cp ON cv.country = cp.country;

-- View 5: Country Comparison Metrics
CREATE OR REPLACE VIEW country_comparison_metrics AS
SELECT 
    cp.country,
    cp.continent,
    cp.population,
    cp.gdp_per_capita,
    cp.life_expectancy,
    latest_cases.max_total_cases,
    latest_cases.max_total_deaths,
    latest_cases.death_percentage,
    latest_cases.percent_population_infected,
    latest_vacc.max_people_vaccinated,
    latest_vacc.percent_population_vaccinated,
    latest_vacc.percent_fully_vaccinated,
    CASE 
        WHEN latest_cases.death_percentage > 3.0 THEN 'High Risk'
        WHEN latest_cases.death_percentage > 1.5 THEN 'Medium Risk'
        ELSE 'Low Risk'
    END AS risk_category
FROM country_population cp
LEFT JOIN deathrate_analysis latest_cases ON cp.country = latest_cases.country
LEFT JOIN percentpopulationvaccinated latest_vacc ON cp.country = latest_vacc.country;

SELECT 'Optimized views created successfully.' AS step_status;

-- ====================================================================
-- STEP 2: CREATE TEMPORARY TABLES FOR PERFORMANCE
-- ====================================================================

SELECT 'Creating temporary tables for performance optimization...' AS step_status;

-- Temporary Table 1: Rolling Vaccination Totals
CREATE TEMPORARY TABLE temp_rolling_vaccinations AS
SELECT 
    country,
    date,
    people_vaccinated,
    people_fully_vaccinated,
    total_vaccinations,
    daily_vaccinations,
    SUM(people_vaccinated) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS rolling_people_vaccinated,
    SUM(people_fully_vaccinated) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS rolling_people_fully_vaccinated,
    SUM(total_vaccinations) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS rolling_total_vaccinations,
    CASE 
        WHEN SUM(people_vaccinated) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) >= 1000000 THEN '1M+ Vaccinated'
        WHEN SUM(people_vaccinated) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) >= 100000 THEN '100K+ Vaccinated'
        ELSE 'Early Stage'
    END AS vaccination_milestone
FROM covid_vaccinations;

-- Temporary Table 2: Daily Case Growth Rates
CREATE TEMPORARY TABLE temp_case_growth_rates AS
SELECT 
    country,
    date,
    total_cases,
    new_cases,
    total_deaths,
    new_deaths,
    (new_cases - LAG(new_cases, 1) OVER (
        PARTITION BY country ORDER BY date
    )) / NULLIF(LAG(new_cases, 1) OVER (
        PARTITION BY country ORDER BY date
    ), 0) * 100 AS daily_new_cases_growth_rate,
    (total_cases - LAG(total_cases, 7) OVER (
        PARTITION BY country ORDER BY date
    )) / NULLIF(LAG(total_cases, 7) OVER (
        PARTITION BY country ORDER BY date
    ), 0) * 100 AS weekly_cases_growth_rate,
    AVG(new_cases) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_7day_avg_new_cases,
    AVG(new_deaths) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_7day_avg_new_deaths
FROM covid_cases;

-- Temporary Table 3: Country-Level Summary Statistics
CREATE TEMPORARY TABLE temp_country_summary AS
SELECT 
    cc.country,
    cp.continent,
    cp.population,
    cp.gdp_per_capita,
    MAX(cc.total_cases) AS peak_total_cases,
    MAX(cc.total_deaths) AS peak_total_deaths,
    (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 AS overall_death_rate,
    (MAX(cc.total_cases) / cp.population) * 100 AS infection_rate_per_population,
    MAX(cv.people_vaccinated) AS peak_people_vaccinated,
    MAX(cv.people_fully_vaccinated) AS peak_people_fully_vaccinated,
    (MAX(cv.people_vaccinated) / cp.population) * 100 AS vaccination_coverage_rate,
    MIN(cc.date) AS first_case_date,
    MIN(cv.date) AS first_vaccination_date,
    DATEDIFF(MIN(cv.date), MIN(cc.date)) AS days_from_first_case_to_first_vaccine
FROM covid_cases cc
JOIN country_population cp ON cc.country = cp.country
LEFT JOIN covid_vaccinations cv ON cc.country = cv.country
GROUP BY cc.country, cp.continent, cp.population, cp.gdp_per_capita;

SELECT 'Temporary tables created successfully.' AS step_status;

-- ====================================================================
-- STEP 3: EXECUTE KEY METRICS ANALYSIS
-- ====================================================================

SELECT 'Executing key metrics analysis...' AS step_status;

-- Create summary table with key metrics
CREATE TEMPORARY TABLE temp_key_metrics_summary AS
SELECT 
    'Death Percentage Analysis' AS metric_category,
    COUNT(*) AS countries_analyzed,
    AVG(death_percentage) AS avg_death_rate,
    MAX(death_percentage) AS max_death_rate,
    MIN(death_percentage) AS min_death_rate,
    STDDEV(death_percentage) AS stddev_death_rate
FROM deathrate_analysis

UNION ALL

SELECT 
    'Infection Rate Analysis' AS metric_category,
    COUNT(*) AS countries_analyzed,
    AVG(percent_population_infected) AS avg_death_rate,
    MAX(percent_population_infected) AS max_death_rate,
    MIN(percent_population_infected) AS min_death_rate,
    STDDEV(percent_population_infected) AS stddev_death_rate
FROM deathrate_analysis

UNION ALL

SELECT 
    'Vaccination Coverage Analysis' AS metric_category,
    COUNT(*) AS countries_analyzed,
    AVG(percent_population_vaccinated) AS avg_death_rate,
    MAX(percent_population_vaccinated) AS max_death_rate,
    MIN(percent_population_vaccinated) AS min_death_rate,
    STDDEV(percent_population_vaccinated) AS stddev_death_rate
FROM percentpopulationvaccinated;

SELECT 'Key metrics analysis completed.' AS step_status;

-- ====================================================================
-- STEP 4: EXECUTE ROLLING AGGREGATIONS
-- ====================================================================

SELECT 'Executing rolling aggregations analysis...' AS step_status;

-- Create rolling aggregation summary
CREATE TEMPORARY TABLE temp_rolling_summary AS
SELECT 
    '7-Day Case Averages' AS aggregation_type,
    COUNT(DISTINCT country) AS countries_with_data,
    COUNT(*) AS total_records,
    AVG(rolling_7day_avg_new_cases) AS avg_rolling_cases,
    MAX(rolling_7day_avg_new_cases) AS max_rolling_cases
FROM temp_case_growth_rates
WHERE rolling_7day_avg_new_cases > 0

UNION ALL

SELECT 
    'Vaccination Milestones' AS aggregation_type,
    COUNT(DISTINCT country) AS countries_with_data,
    COUNT(*) AS total_records,
    COUNT(CASE WHEN vaccination_milestone = '1M+ Vaccinated' THEN 1 END) AS avg_rolling_cases,
    COUNT(CASE WHEN vaccination_milestone = '100K+ Vaccinated' THEN 1 END) AS max_rolling_cases
FROM temp_rolling_vaccinations;

SELECT 'Rolling aggregations analysis completed.' AS step_status;

-- ====================================================================
-- STEP 5: EXECUTE COUNTRY-SPECIFIC ANALYSIS
-- ====================================================================

SELECT 'Executing country-specific analysis...' AS step_status;

-- Create country performance ranking
CREATE TEMPORARY TABLE temp_country_performance AS
SELECT 
    country,
    continent,
    population,
    peak_total_cases,
    peak_total_deaths,
    overall_death_rate,
    infection_rate_per_population,
    vaccination_coverage_rate,
    -- Performance scoring (0-100)
    CASE 
        WHEN overall_death_rate <= 1.0 THEN 40
        WHEN overall_death_rate <= 2.0 THEN 30
        WHEN overall_death_rate <= 3.0 THEN 20
        ELSE 10
    END +
    CASE 
        WHEN infection_rate_per_population <= 5.0 THEN 30
        WHEN infection_rate_per_population <= 10.0 THEN 20
        WHEN infection_rate_per_population <= 20.0 THEN 10
        ELSE 5
    END +
    CASE 
        WHEN vaccination_coverage_rate >= 70.0 THEN 30
        WHEN vaccination_coverage_rate >= 50.0 THEN 25
        WHEN vaccination_coverage_rate >= 25.0 THEN 15
        WHEN vaccination_coverage_rate >= 10.0 THEN 10
        ELSE 5
    END AS overall_health_score,
    RANK() OVER (ORDER BY (
        CASE 
            WHEN overall_death_rate <= 1.0 THEN 40
            WHEN overall_death_rate <= 2.0 THEN 30
            WHEN overall_death_rate <= 3.0 THEN 20
            ELSE 10
        END +
        CASE 
            WHEN infection_rate_per_population <= 5.0 THEN 30
            WHEN infection_rate_per_population <= 10.0 THEN 20
            WHEN infection_rate_per_population <= 20.0 THEN 10
            ELSE 5
        END +
        CASE 
            WHEN vaccination_coverage_rate >= 70.0 THEN 30
            WHEN vaccination_coverage_rate >= 50.0 THEN 25
            WHEN vaccination_coverage_rate >= 25.0 THEN 15
            WHEN vaccination_coverage_rate >= 10.0 THEN 10
            ELSE 5
        END
    ) DESC) AS global_rank
FROM temp_country_summary;

SELECT 'Country-specific analysis completed.' AS step_status;

-- ====================================================================
-- STEP 6: GENERATE FINAL REPORTS
-- ====================================================================

SELECT 'Generating final analysis reports...' AS step_status;

-- Global Summary Report
SELECT 
    '=== GLOBAL COVID-19 ANALYSIS SUMMARY ===' AS report_section,
    '' AS metric_value,
    '' AS additional_info

UNION ALL

SELECT 
    'Total Countries Analyzed' AS report_section,
    CAST(COUNT(*) AS CHAR) AS metric_value,
    'Countries with available data' AS additional_info
FROM country_population

UNION ALL

SELECT 
    'Total Population Covered' AS report_section,
    FORMAT(SUM(population), 0) AS metric_value,
    'Sum of all country populations' AS additional_info
FROM country_population

UNION ALL

SELECT 
    'Peak Global Cases' AS report_section,
    FORMAT(MAX(peak_total_cases), 0) AS metric_value,
    'Highest cumulative cases globally' AS additional_info
FROM temp_country_summary

UNION ALL

SELECT 
    'Peak Global Deaths' AS report_section,
    FORMAT(MAX(peak_total_deaths), 0) AS metric_value,
    'Highest cumulative deaths globally' AS additional_info
FROM temp_country_summary

UNION ALL

SELECT 
    'Average Global Death Rate' AS report_section,
    CONCAT(ROUND(AVG(overall_death_rate), 2), '%') AS metric_value,
    'Average death rate across all countries' AS additional_info
FROM temp_country_summary
WHERE overall_death_rate IS NOT NULL

UNION ALL

SELECT 
    'Average Vaccination Coverage' AS report_section,
    CONCAT(ROUND(AVG(vaccination_coverage_rate), 2), '%') AS metric_value,
    'Average vaccination coverage globally' AS additional_info
FROM temp_country_summary
WHERE vaccination_coverage_rate IS NOT NULL;

-- Top Performing Countries Report
SELECT 
    '=== TOP 10 PERFORMING COUNTRIES ===' AS report_section,
    '' AS metric_value,
    '' AS additional_info

UNION ALL

SELECT 
    CONCAT('#', global_rank, ' ', country) AS report_section,
    CONCAT(ROUND(overall_health_score, 1), ' points') AS metric_value,
    CONCAT('Death Rate: ', ROUND(overall_death_rate, 2), '%, Vaccination: ', ROUND(vaccination_coverage_rate, 1), '%') AS additional_info
FROM temp_country_performance
WHERE global_rank <= 10
ORDER BY global_rank;

-- Continental Analysis Report
SELECT 
    '=== CONTINENTAL ANALYSIS ===' AS report_section,
    '' AS metric_value,
    '' AS additional_info

UNION ALL

SELECT 
    continent AS report_section,
    COUNT(*) AS metric_value,
    CONCAT('Avg Death Rate: ', ROUND(AVG(overall_death_rate), 2), '%') AS additional_info
FROM temp_country_summary
GROUP BY continent
ORDER BY COUNT(*) DESC;

SELECT 'Final analysis reports generated successfully.' AS step_status;

-- ====================================================================
-- ANALYSIS COMPLETION
-- ====================================================================

-- Update main summary view with latest analysis results
CREATE OR REPLACE VIEW covid_summary AS
SELECT 
    'Analysis Complete' AS status,
    (SELECT COUNT(*) FROM country_population) AS total_countries,
    (SELECT MAX(peak_total_cases) FROM temp_country_summary) AS total_cases,
    (SELECT MAX(peak_total_deaths) FROM temp_country_summary) AS total_deaths,
    (SELECT SUM(peak_people_vaccinated) FROM temp_country_summary) AS total_vaccinations;

SELECT 
    'COVID-19 Analysis Execution Completed Successfully!' AS final_status,
    NOW() AS analysis_completed_at,
    ROUND((UNIX_TIMESTAMP(NOW()) - UNIX_TIMESTAMP(@start_time)) / 60, 2) AS analysis_duration_minutes;

-- Performance metrics
SELECT 
    'Performance Metrics' AS metric_type,
    '' AS value,
    '' AS unit

UNION ALL

SELECT 
    'Temporary Tables Created' AS metric_type,
    '3' AS value,
    'tables' AS unit

UNION ALL

SELECT 
    'Views Created/Updated' AS metric_type,
    '5' AS value,
    'views' AS unit

UNION ALL

SELECT 
    'Countries Analyzed' AS metric_type,
    CAST(COUNT(*) AS CHAR) AS value,
    'countries' AS unit
FROM temp_country_performance;

-- Clean up temporary tables (optional - comment out if you want to keep them)
DROP TEMPORARY TABLE IF EXISTS temp_rolling_vaccinations;
DROP TEMPORARY TABLE IF EXISTS temp_case_growth_rates;
DROP TEMPORARY TABLE IF EXISTS temp_country_summary;
DROP TEMPORARY TABLE IF EXISTS temp_key_metrics_summary;
DROP TEMPORARY TABLE IF EXISTS temp_rolling_summary;
DROP TEMPORARY TABLE IF EXISTS temp_country_performance;

SELECT 'COVID-19 Analysis Runner Script - All operations completed!' AS completion_message;
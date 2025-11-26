-- Temporary Tables for Performance Optimization
-- Pre-calculate expensive aggregations for downstream queries

-- Temporary Table 1: Rolling Vaccination Totals by Country
CREATE TEMPORARY TABLE temp_rolling_vaccinations AS
SELECT 
    country,
    date,
    people_vaccinated,
    people_fully_vaccinated,
    total_vaccinations,
    daily_vaccinations,
    -- Calculate rolling totals using window functions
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
    -- Calculate vaccination milestones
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
    -- Calculate day-over-day growth rates
    (new_cases - LAG(new_cases, 1) OVER (
        PARTITION BY country ORDER BY date
    )) / NULLIF(LAG(new_cases, 1) OVER (
        PARTITION BY country ORDER BY date
    ), 0) * 100 AS daily_new_cases_growth_rate,
    -- Calculate week-over-week growth rates
    (total_cases - LAG(total_cases, 7) OVER (
        PARTITION BY country ORDER BY date
    )) / NULLIF(LAG(total_cases, 7) OVER (
        PARTITION BY country ORDER BY date
    ), 0) * 100 AS weekly_cases_growth_rate,
    -- Rolling averages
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
    -- Case statistics
    MAX(cc.total_cases) AS peak_total_cases,
    MAX(cc.total_deaths) AS peak_total_deaths,
    (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 AS overall_death_rate,
    (MAX(cc.total_cases) / cp.population) * 100 AS infection_rate_per_population,
    -- Vaccination statistics
    MAX(cv.people_vaccinated) AS peak_people_vaccinated,
    MAX(cv.people_fully_vaccinated) AS peak_people_fully_vaccinated,
    (MAX(cv.people_vaccinated) / cp.population) * 100 AS vaccination_coverage_rate,
    -- Timeline metrics
    MIN(cc.date) AS first_case_date,
    MIN(cv.date) AS first_vaccination_date,
    DATEDIFF(MIN(cv.date), MIN(cc.date)) AS days_from_first_case_to_first_vaccine
FROM covid_cases cc
JOIN country_population cp ON cc.country = cp.country
LEFT JOIN covid_vaccinations cv ON cc.country = cv.country
GROUP BY cc.country, cp.continent, cp.population, cp.gdp_per_capita;

-- Temporary Table 4: Continent-Level Aggregations
CREATE TEMPORARY TABLE temp_continent_aggregates AS
SELECT 
    cp.continent,
    COUNT(DISTINCT cp.country) AS total_countries,
    SUM(cp.population) AS total_population,
    -- Aggregate case metrics
    SUM(MAX(cc.total_cases)) AS total_continent_cases,
    SUM(MAX(cc.total_deaths)) AS total_continent_deaths,
    (SUM(MAX(cc.total_deaths)) / NULLIF(SUM(MAX(cc.total_cases)), 0)) * 100 AS continent_death_rate,
    -- Aggregate vaccination metrics
    SUM(MAX(cv.people_vaccinated)) AS total_continent_vaccinated,
    (SUM(MAX(cv.people_vaccinated)) / SUM(cp.population)) * 100 AS continent_vaccination_rate,
    -- Calculate averages per country
    AVG(MAX(cc.total_cases) / cp.population * 100) AS avg_infection_rate_per_country,
    AVG(MAX(cv.people_vaccinated) / cp.population * 100) AS avg_vaccination_rate_per_country
FROM country_population cp
LEFT JOIN covid_cases cc ON cp.country = cc.country
LEFT JOIN covid_vaccinations cv ON cp.country = cv.country
GROUP BY cp.continent;

-- Temporary Table 5: Time Series Analysis Data
CREATE TEMPORARY TABLE temp_time_series_analysis AS
SELECT 
    date,
    -- Global daily totals
    SUM(new_cases) AS global_new_cases,
    SUM(new_deaths) AS global_new_deaths,
    SUM(daily_vaccinations) AS global_daily_vaccinations,
    -- Global cumulative totals
    SUM(total_cases) AS global_total_cases,
    SUM(total_deaths) AS global_total_deaths,
    SUM(people_vaccinated) AS global_people_vaccinated,
    -- Rolling global averages (7-day)
    AVG(SUM(new_cases)) OVER (
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS global_rolling_7day_avg_cases,
    AVG(SUM(new_deaths)) OVER (
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS global_rolling_7day_avg_deaths,
    -- Count of countries reporting data
    COUNT(DISTINCT CASE WHEN new_cases > 0 THEN country END) AS countries_reporting_cases,
    COUNT(DISTINCT CASE WHEN daily_vaccinations > 0 THEN country END) AS countries_reporting_vaccinations
FROM (
    SELECT country, date, new_cases, new_deaths, total_cases, total_deaths, 0 AS daily_vaccinations, 0 AS people_vaccinated
    FROM covid_cases
    UNION ALL
    SELECT country, date, 0 AS new_cases, 0 AS new_deaths, 0 AS total_cases, 0 AS total_deaths, daily_vaccinations, people_vaccinated
    FROM covid_vaccinations
) combined_data
GROUP BY date
ORDER BY date;
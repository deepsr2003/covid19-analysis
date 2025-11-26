-- Optimized Views for BI Visualization
-- Pre-calculated metrics for dashboard performance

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
    -- Rolling 7-day average of new cases
    AVG(cc.new_cases) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_7day_avg_new_cases,
    -- Rolling 7-day average of new deaths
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
    -- Rolling vaccination total
    SUM(cv.daily_vaccinations) OVER (
        PARTITION BY cv.country 
        ORDER BY cv.date 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_daily_vaccinations,
    -- Month-over-month vaccination growth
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
    -- Latest COVID metrics
    latest_cases.max_total_cases,
    latest_cases.max_total_deaths,
    latest_cases.death_percentage,
    latest_cases.percent_population_infected,
    -- Latest vaccination metrics
    latest_vacc.max_people_vaccinated,
    latest_vacc.percent_population_vaccinated,
    latest_vacc.percent_fully_vaccinated,
    -- Risk categorization based on death rate
    CASE 
        WHEN latest_cases.death_percentage > 3.0 THEN 'High Risk'
        WHEN latest_cases.death_percentage > 1.5 THEN 'Medium Risk'
        ELSE 'Low Risk'
    END AS risk_category
FROM country_population cp
LEFT JOIN (
    SELECT * FROM deathrate_analysis
) latest_cases ON cp.country = latest_cases.country
LEFT JOIN (
    SELECT * FROM percentpopulationvaccinated
) latest_vacc ON cp.country = latest_vacc.country;
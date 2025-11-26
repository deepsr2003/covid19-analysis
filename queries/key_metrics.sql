-- Key Metrics Calculation Queries
-- Core analytical metrics for COVID-19 analysis

-- Metric 1: Death Percentage by Country and Date
-- Calculates the death rate as percentage of total cases
SELECT 
    country,
    date,
    total_cases,
    total_deaths,
    CASE 
        WHEN total_cases > 0 THEN (total_deaths / total_cases) * 100
        ELSE 0
    END AS death_percentage,
    -- Additional death metrics
    new_deaths,
    CASE 
        WHEN new_cases > 0 THEN (new_deaths / new_cases) * 100
        ELSE 0
    END AS daily_death_percentage,
    -- Cumulative death ranking
    RANK() OVER (PARTITION BY date ORDER BY total_deaths DESC) AS death_rank
FROM covid_cases
WHERE total_cases > 0
ORDER BY country, date;

-- Metric 2: Percent Population Infected
-- Calculates what percentage of each country's population has been infected
SELECT 
    cc.country,
    cp.continent,
    cp.population,
    cc.date,
    cc.total_cases,
    cc.new_cases,
    -- Population infection metrics
    (cc.total_cases / cp.population) * 100 AS percent_population_infected,
    (cc.new_cases / cp.population) * 100 AS daily_percent_population_infected,
    -- Infection milestones
    CASE 
        WHEN (cc.total_cases / cp.population) * 100 >= 50 THEN '50%+ Infected'
        WHEN (cc.total_cases / cp.population) * 100 >= 25 THEN '25%+ Infected'
        WHEN (cc.total_cases / cp.population) * 100 >= 10 THEN '10%+ Infected'
        WHEN (cc.total_cases / cp.population) * 100 >= 1 THEN '1%+ Infected'
        ELSE '< 1% Infected'
    END AS infection_milestone,
    -- Infection rate ranking within continent
    RANK() OVER (
        PARTITION BY cp.continent, cc.date 
        ORDER BY (cc.total_cases / cp.population) DESC
    ) AS infection_rank_continent
FROM covid_cases cc
JOIN country_population cp ON cc.country = cp.country
WHERE cc.total_cases > 0
ORDER BY cp.continent, (cc.total_cases / cp.population) DESC;

-- Metric 3: Rolling People Vaccinated
-- Calculates cumulative vaccination progress using window functions
SELECT 
    country,
    date,
    people_vaccinated,
    people_fully_vaccinated,
    total_vaccinations,
    daily_vaccinations,
    -- Rolling cumulative calculations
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
    -- Vaccination velocity metrics
    daily_vaccinations - LAG(daily_vaccinations, 1) OVER (
        PARTITION BY country ORDER BY date
    ) AS daily_vaccination_acceleration,
    -- Vaccination coverage milestones
    CASE 
        WHEN (SUM(people_vaccinated) OVER (
            PARTITION BY country ORDER BY date 
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) / (SELECT population FROM country_population WHERE country = cv.country)) * 100 >= 70 THEN '70%+ Coverage'
        WHEN (SUM(people_vaccinated) OVER (
            PARTITION BY country ORDER BY date 
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) / (SELECT population FROM country_population WHERE country = cv.country)) * 100 >= 50 THEN '50%+ Coverage'
        WHEN (SUM(people_vaccinated) OVER (
            PARTITION BY country ORDER BY date 
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) / (SELECT population FROM country_population WHERE country = cv.country)) * 100 >= 25 THEN '25%+ Coverage'
        ELSE 'Early Stage'
    END AS coverage_milestone
FROM covid_vaccinations cv
WHERE people_vaccinated > 0
ORDER BY country, date;

-- Metric 4: Percent Population Vaccinated
-- Calculates vaccination coverage as percentage of total population
SELECT 
    cv.country,
    cp.continent,
    cp.population,
    cv.date,
    cv.people_vaccinated,
    cv.people_fully_vaccinated,
    -- Vaccination coverage percentages
    (cv.people_vaccinated / cp.population) * 100 AS percent_population_vaccinated,
    (cv.people_fully_vaccinated / cp.population) * 100 AS percent_fully_vaccinated,
    (cv.total_vaccinations / cp.population) * 100 AS total_vaccinations_per_population,
    -- Global and continental rankings
    RANK() OVER (
        PARTITION BY cv.date 
        ORDER BY (cv.people_vaccinated / cp.population) DESC
    ) AS global_vaccination_rank,
    RANK() OVER (
        PARTITION BY cp.continent, cv.date 
        ORDER BY (cv.people_vaccinated / cp.population) DESC
    ) AS continental_vaccination_rank,
    -- Herd immunity progress
    CASE 
        WHEN (cv.people_vaccinated / cp.population) * 100 >= 70 THEN 'Herd Immunity Target Reached'
        WHEN (cv.people_vaccinated / cp.population) * 100 >= 50 THEN 'Halfway to Herd Immunity'
        WHEN (cv.people_vaccinated / cp.population) * 100 >= 25 THEN 'Quarter Coverage'
        ELSE 'Early Vaccination'
    END AS herd_immunity_status
FROM covid_vaccinations cv
JOIN country_population cp ON cv.country = cp.country
WHERE cv.people_vaccinated > 0
ORDER BY cv.date, (cv.people_vaccinated / cp.population) DESC;

-- Metric 5: Comprehensive Country Health Score
-- Combines multiple metrics into a single health score
WITH country_metrics AS (
    SELECT 
        cc.country,
        cc.date,
        cp.population,
        cp.gdp_per_capita,
        -- Case metrics
        cc.total_cases,
        cc.total_deaths,
        (cc.total_deaths / NULLIF(cc.total_cases, 0)) * 100 AS death_rate,
        (cc.total_cases / cp.population) * 100 AS infection_rate,
        -- Vaccination metrics (latest available)
        cv.people_vaccinated,
        (cv.people_vaccinated / cp.population) * 100 AS vaccination_rate
    FROM covid_cases cc
    JOIN country_population cp ON cc.country = cp.country
    LEFT JOIN covid_vaccinations cv ON cc.country = cv.country AND cc.date = cv.date
)
SELECT 
    country,
    date,
    population,
    gdp_per_capita,
    death_rate,
    infection_rate,
    vaccination_rate,
    -- Health score calculation (0-100 scale)
    CASE 
        WHEN death_rate <= 1.0 THEN 40
        WHEN death_rate <= 2.0 THEN 30
        WHEN death_rate <= 3.0 THEN 20
        ELSE 10
    END +
    CASE 
        WHEN infection_rate <= 5.0 THEN 30
        WHEN infection_rate <= 10.0 THEN 20
        WHEN infection_rate <= 20.0 THEN 10
        ELSE 5
    END +
    CASE 
        WHEN vaccination_rate >= 70.0 THEN 30
        WHEN vaccination_rate >= 50.0 THEN 25
        WHEN vaccination_rate >= 25.0 THEN 15
        WHEN vaccination_rate >= 10.0 THEN 10
        ELSE 5
    END AS overall_health_score,
    -- Risk categorization
    CASE 
        WHEN death_rate > 3.0 AND vaccination_rate < 25.0 THEN 'Critical Risk'
        WHEN death_rate > 2.0 AND vaccination_rate < 50.0 THEN 'High Risk'
        WHEN death_rate > 1.0 OR vaccination_rate < 70.0 THEN 'Medium Risk'
        ELSE 'Low Risk'
    END AS risk_category,
    -- Performance tier
    NTILE(5) OVER (ORDER BY (
        CASE 
            WHEN death_rate <= 1.0 THEN 40
            WHEN death_rate <= 2.0 THEN 30
            WHEN death_rate <= 3.0 THEN 20
            ELSE 10
        END +
        CASE 
            WHEN infection_rate <= 5.0 THEN 30
            WHEN infection_rate <= 10.0 THEN 20
            WHEN infection_rate <= 20.0 THEN 10
            ELSE 5
        END +
        CASE 
            WHEN vaccination_rate >= 70.0 THEN 30
            WHEN vaccination_rate >= 50.0 THEN 25
            WHEN vaccination_rate >= 25.0 THEN 15
            WHEN vaccination_rate >= 10.0 THEN 10
            ELSE 5
        END
    ) DESC) AS performance_tier
FROM country_metrics
WHERE date = (SELECT MAX(date) FROM covid_cases)
ORDER BY overall_health_score DESC;
-- Country-Specific Analysis Queries
-- Deep dive analysis for individual countries and comparative studies

-- Country Analysis 1: Comprehensive Country Profile
-- Complete pandemic profile for any given country
SELECT 
    cc.country,
    cp.continent,
    cp.population,
    cp.gdp_per_capita,
    cp.life_expectancy,
    -- Timeline metrics
    MIN(cc.date) AS first_case_date,
    MIN(cv.date) AS first_vaccination_date,
    DATEDIFF(MIN(cv.date), MIN(cc.date)) AS days_from_first_case_to_vaccine,
    -- Peak case metrics
    MAX(cc.total_cases) AS peak_total_cases,
    MAX(cc.total_deaths) AS peak_total_deaths,
    (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 AS peak_death_rate,
    -- Latest metrics
    (SELECT total_cases FROM covid_cases WHERE country = cc.country ORDER BY date DESC LIMIT 1) AS latest_total_cases,
    (SELECT total_deaths FROM covid_cases WHERE country = cc.country ORDER BY date DESC LIMIT 1) AS latest_total_deaths,
    (SELECT people_vaccinated FROM covid_vaccinations WHERE country = cc.country ORDER BY date DESC LIMIT 1) AS latest_people_vaccinated,
    -- Population impact metrics
    (MAX(cc.total_cases) / cp.population) * 100 AS percent_population_ever_infected,
    (MAX(cc.total_deaths) / cp.population) * 100 AS percent_population_died,
    ((SELECT people_vaccinated FROM covid_vaccinations WHERE country = cc.country ORDER BY date DESC LIMIT 1) / cp.population) * 100 AS percent_population_vaccinated,
    -- Performance categorization
    CASE 
        WHEN (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 <= 1.0 THEN 'Excellent Death Rate Control'
        WHEN (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 <= 2.0 THEN 'Good Death Rate Control'
        WHEN (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 <= 3.0 THEN 'Moderate Death Rate Control'
        ELSE 'Poor Death Rate Control'
    END AS death_rate_performance,
    -- Vaccination success
    CASE 
        WHEN ((SELECT people_vaccinated FROM covid_vaccinations WHERE country = cc.country ORDER BY date DESC LIMIT 1) / cp.population) * 100 >= 70 THEN 'Herd Immunity Achieved'
        WHEN ((SELECT people_vaccinated FROM covid_vaccinations WHERE country = cc.country ORDER BY date DESC LIMIT 1) / cp.population) * 100 >= 50 THEN 'Good Vaccination Coverage'
        WHEN ((SELECT people_vaccinated FROM covid_vaccinations WHERE country = cc.country ORDER BY date DESC LIMIT 1) / cp.population) * 100 >= 25 THEN 'Moderate Vaccination Coverage'
        ELSE 'Low Vaccination Coverage'
    END AS vaccination_success
FROM covid_cases cc
JOIN country_population cp ON cc.country = cp.country
LEFT JOIN covid_vaccinations cv ON cc.country = cv.country
GROUP BY cc.country, cp.continent, cp.population, cp.gdp_per_capita, cp.life_expectancy
ORDER BY cc.country;

-- Country Analysis 2: Top 10 Countries by Multiple Metrics
-- Comparative analysis across different performance dimensions
-- Top 10 by Total Cases
SELECT 
    'Total Cases' AS metric_category,
    country,
    continent,
    population,
    peak_total_cases AS metric_value,
    (peak_total_cases / population) * 100 AS percent_of_population,
    RANK() OVER (ORDER BY peak_total_cases DESC) AS global_rank
FROM (
    SELECT 
        cc.country,
        cp.continent,
        cp.population,
        MAX(cc.total_cases) AS peak_total_cases
    FROM covid_cases cc
    JOIN country_population cp ON cc.country = cp.country
    GROUP BY cc.country, cp.continent, cp.population
) country_cases
ORDER BY peak_total_cases DESC
LIMIT 10

UNION ALL

-- Top 10 by Death Rate
SELECT 
    'Death Rate' AS metric_category,
    country,
    continent,
    population,
    peak_death_rate AS metric_value,
    peak_death_rate AS percent_of_population,
    RANK() OVER (ORDER BY peak_death_rate DESC) AS global_rank
FROM (
    SELECT 
        cc.country,
        cp.continent,
        cp.population,
        (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 AS peak_death_rate
    FROM covid_cases cc
    JOIN country_population cp ON cc.country = cp.country
    WHERE MAX(cc.total_cases) > 0
    GROUP BY cc.country, cp.continent, cp.population
    HAVING peak_death_rate IS NOT NULL
) country_deaths
ORDER BY peak_death_rate DESC
LIMIT 10

UNION ALL

-- Top 10 by Vaccination Rate
SELECT 
    'Vaccination Rate' AS metric_category,
    country,
    continent,
    population,
    latest_vaccination_rate AS metric_value,
    latest_vaccination_rate AS percent_of_population,
    RANK() OVER (ORDER BY latest_vaccination_rate DESC) AS global_rank
FROM (
    SELECT 
        cv.country,
        cp.continent,
        cp.population,
        (MAX(cv.people_vaccinated) / cp.population) * 100 AS latest_vaccination_rate
    FROM covid_vaccinations cv
    JOIN country_population cp ON cv.country = cp.country
    GROUP BY cv.country, cp.continent, cp.population
) country_vaccines
ORDER BY latest_vaccination_rate DESC
LIMIT 10;

-- Country Analysis 3: Country Performance Over Time
-- Tracks how individual countries perform relative to global averages
WITH country_daily_metrics AS (
    SELECT 
        cc.country,
        cc.date,
        cc.total_cases,
        cc.new_cases,
        cc.total_deaths,
        cc.new_deaths,
        cp.population,
        -- Daily metrics
        (cc.total_cases / cp.population) * 100 AS infection_rate,
        (cc.total_deaths / NULLIF(cc.total_cases, 0)) * 100 AS death_rate,
        -- Global averages for comparison
        (SELECT AVG(total_cases / population * 100) 
         FROM covid_cases cc2 
         JOIN country_population cp2 ON cc2.country = cp2.country 
         WHERE cc2.date = cc.date) AS global_avg_infection_rate,
        (SELECT AVG(total_deaths / NULLIF(total_cases, 0) * 100) 
         FROM covid_cases cc3 
         WHERE cc3.date = cc.date AND cc3.total_cases > 0) AS global_avg_death_rate
    FROM covid_cases cc
    JOIN country_population cp ON cc.country = cp.country
),
performance_comparison AS (
    SELECT 
        country,
        date,
        infection_rate,
        death_rate,
        global_avg_infection_rate,
        global_avg_death_rate,
        -- Performance vs global averages
        infection_rate - global_avg_infection_rate AS infection_rate_vs_global,
        death_rate - global_avg_death_rate AS death_rate_vs_global,
        -- Performance classification
        CASE 
            WHEN infection_rate < global_avg_infection_rate * 0.5 AND death_rate < global_avg_death_rate * 0.5 THEN 'Excellent Performance'
            WHEN infection_rate < global_avg_infection_rate AND death_rate < global_avg_death_rate THEN 'Good Performance'
            WHEN infection_rate > global_avg_infection_rate * 1.5 OR death_rate > global_avg_death_rate * 1.5 THEN 'Poor Performance'
            ELSE 'Average Performance'
        END AS performance_category
    FROM country_daily_metrics
)
SELECT 
    country,
    date,
    infection_rate,
    death_rate,
    global_avg_infection_rate,
    global_avg_death_rate,
    infection_rate_vs_global,
    death_rate_vs_global,
    performance_category,
    -- Rolling performance summary
    COUNT(CASE WHEN performance_category = 'Excellent Performance' THEN 1 END) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 30 PRECEDING AND CURRENT ROW
    ) AS excellent_days_30,
    COUNT(CASE WHEN performance_category = 'Poor Performance' THEN 1 END) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 30 PRECEDING AND CURRENT ROW
    ) AS poor_days_30
FROM performance_comparison
ORDER BY country, date;

-- Country Analysis 4: Regional Peer Comparison
-- Compares countries within the same continent/region
SELECT 
    cp.continent,
    cc.country,
    cp.population,
    cp.gdp_per_capita,
    -- Country metrics
    MAX(cc.total_cases) AS total_cases,
    MAX(cc.total_deaths) AS total_deaths,
    (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 AS death_rate,
    (MAX(cc.total_cases) / cp.population) * 100 AS infection_rate,
    MAX(cv.people_vaccinated) AS people_vaccinated,
    (MAX(cv.people_vaccinated) / cp.population) * 100 AS vaccination_rate,
    -- Regional rankings
    RANK() OVER (PARTITION BY cp.continent ORDER BY (MAX(cc.total_cases) / cp.population) DESC) AS infection_rank_region,
    RANK() OVER (PARTITION BY cp.continent ORDER BY (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) ASC) AS death_rate_rank_region,
    RANK() OVER (PARTITION BY cp.continent ORDER BY (MAX(cv.people_vaccinated) / cp.population) DESC) AS vaccination_rank_region,
    -- Regional averages for comparison
    AVG(MAX(cc.total_cases) / cp.population * 100) OVER (PARTITION BY cp.continent) AS avg_infection_rate_region,
    AVG(MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) OVER (PARTITION BY cp.continent) AS avg_death_rate_region,
    AVG(MAX(cv.people_vaccinated) / cp.population * 100) OVER (PARTITION BY cp.continent) AS avg_vaccination_rate_region,
    -- Performance vs regional peers
    (MAX(cc.total_cases) / cp.population * 100) - AVG(MAX(cc.total_cases) / cp.population * 100) OVER (PARTITION BY cp.continent) AS infection_vs_region_avg,
    (MAX(cv.people_vaccinated) / cp.population * 100) - AVG(MAX(cv.people_vaccinated) / cp.population * 100) OVER (PARTITION BY cp.continent) AS vaccination_vs_region_avg
FROM covid_cases cc
JOIN country_population cp ON cc.country = cp.country
LEFT JOIN covid_vaccinations cv ON cc.country = cv.country
GROUP BY cp.continent, cc.country, cp.population, cp.gdp_per_capita
ORDER BY cp.continent, infection_rank_region;

-- Country Analysis 5: COVID-19 Impact vs Economic Factors
-- Analyzes relationship between pandemic outcomes and economic indicators
SELECT 
    country,
    continent,
    population,
    gdp_per_capita,
    life_expectancy,
    -- Pandemic impact metrics
    peak_death_rate,
    peak_infection_rate,
    final_vaccination_rate,
    -- Economic impact classification
    CASE 
        WHEN gdp_per_capita >= 50000 THEN 'High Income'
        WHEN gdp_per_capita >= 20000 THEN 'Upper Middle Income'
        WHEN gdp_per_capita >= 5000 THEN 'Lower Middle Income'
        ELSE 'Low Income'
    END AS income_category,
    -- Performance correlation analysis
    CASE 
        WHEN gdp_per_capita >= 50000 AND peak_death_rate <= 1.0 THEN 'High Income - Good Outcome'
        WHEN gdp_per_capita >= 50000 AND peak_death_rate > 2.0 THEN 'High Income - Poor Outcome'
        WHEN gdp_per_capita < 5000 AND peak_death_rate <= 1.0 THEN 'Low Income - Good Outcome'
        WHEN gdp_per_capita < 5000 AND peak_death_rate > 2.0 THEN 'Low Income - Poor Outcome'
        ELSE 'Average Performance'
    END AS economic_performance_correlation,
    -- Outlier detection
    CASE 
        WHEN peak_death_rate > 3.0 AND gdp_per_capita > 40000 THEN 'High Income Outlier (Poor)'
        WHEN peak_death_rate < 0.5 AND gdp_per_capita < 10000 THEN 'Low Income Outlier (Good)'
        ELSE 'Within Expected Range'
    END AS outlier_status
FROM (
    SELECT 
        cp.country,
        cp.continent,
        cp.population,
        cp.gdp_per_capita,
        cp.life_expectancy,
        (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 AS peak_death_rate,
        (MAX(cc.total_cases) / cp.population) * 100 AS peak_infection_rate,
        (MAX(cv.people_vaccinated) / cp.population) * 100 AS final_vaccination_rate
    FROM country_population cp
    LEFT JOIN covid_cases cc ON cp.country = cc.country
    LEFT JOIN covid_vaccinations cv ON cp.country = cv.country
    GROUP BY cp.country, cp.continent, cp.population, cp.gdp_per_capita, cp.life_expectancy
) country_economic_analysis
WHERE peak_death_rate IS NOT NULL
ORDER BY gdp_per_capita DESC, peak_death_rate ASC;
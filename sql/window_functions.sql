-- Advanced Window Functions for COVID-19 Analysis
-- Complex analytical queries using SQL window functions

-- Query 1: Rolling People Vaccinated with Growth Analysis
SELECT 
    country,
    date,
    people_vaccinated,
    daily_vaccinations,
    -- Rolling cumulative total
    SUM(people_vaccinated) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS rolling_people_vaccinated,
    -- Rolling 7-day average of daily vaccinations
    AVG(daily_vaccinations) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_7day_avg_daily_vaccinations,
    -- Month-over-month vaccination growth
    (people_vaccinated - LAG(people_vaccinated, 30) OVER (
        PARTITION BY country 
        ORDER BY date
    )) / NULLIF(LAG(people_vaccinated, 30) OVER (
        PARTITION BY country 
        ORDER BY date
    ), 0) * 100 AS monthly_vaccination_growth_rate,
    -- Vaccination velocity (daily change in cumulative total)
    people_vaccinated - LAG(people_vaccinated, 1) OVER (
        PARTITION BY country 
        ORDER BY date
    ) AS daily_vaccination_velocity,
    -- Country ranking by vaccination progress
    RANK() OVER (
        PARTITION BY date 
        ORDER BY people_vaccinated DESC
    ) AS vaccination_rank_by_date
FROM covid_vaccinations
WHERE people_vaccinated > 0;

-- Query 2: Death Percentage with Statistical Analysis
SELECT 
    country,
    date,
    total_cases,
    total_deaths,
    new_cases,
    new_deaths,
    -- Death percentage calculation
    (total_deaths / NULLIF(total_cases, 0)) * 100 AS death_percentage,
    -- Rolling death rate (7-day average)
    AVG((total_deaths / NULLIF(total_cases, 0)) * 100) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_7day_avg_death_rate,
    -- Case fatality rate trend
    (total_deaths / NULLIF(total_cases, 0)) * 100 - 
    LAG((total_deaths / NULLIF(total_cases, 0)) * 100, 7) OVER (
        PARTITION BY country 
        ORDER BY date
    ) AS death_rate_trend_7day,
    -- Percentile ranking of death rates
    PERCENT_RANK() OVER (
        PARTITION BY date 
        ORDER BY (total_deaths / NULLIF(total_cases, 0)) * 100
    ) AS death_rate_percentile,
    -- Countries with similar death rates
    NTILE(10) OVER (
        PARTITION BY date 
        ORDER BY (total_deaths / NULLIF(total_cases, 0)) * 100
    ) AS death_rate_decile
FROM covid_cases
WHERE total_cases > 0;

-- Query 3: Percent Population Infected with Moving Windows
SELECT 
    cc.country,
    cc.date,
    cc.total_cases,
    cc.new_cases,
    cp.population,
    -- Population infection rate
    (cc.total_cases / cp.population) * 100 AS percent_population_infected,
    -- 14-day infection rate (biweekly trend)
    SUM(cc.new_cases) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date 
        ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
    ) / cp.population * 100 AS biweekly_infection_rate,
    -- Peak infection detection
    MAX(cc.total_cases) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date 
        ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
    ) AS peak_total_cases,
    -- Days since peak infection
    DATEDIFF(cc.date, 
        FIRST_VALUE(cc.date) OVER (
            PARTITION BY cc.country 
            ORDER BY cc.total_cases DESC, cc.date
        )
    ) AS days_since_peak_infection,
    -- Infection acceleration (second derivative)
    (cc.new_cases - LAG(cc.new_cases, 1) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date
    )) - LAG(cc.new_cases - LAG(cc.new_cases, 1) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date
    ), 1) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date
    ) AS infection_acceleration
FROM covid_cases cc
JOIN country_population cp ON cc.country = cp.country;

-- Query 4: Cross-Country Comparative Analysis
WITH country_metrics AS (
    SELECT 
        country,
        date,
        total_cases,
        total_deaths,
        people_vaccinated,
        population,
        -- Calculate key metrics
        (total_deaths / NULLIF(total_cases, 0)) * 100 AS death_rate,
        (total_cases / population) * 100 AS infection_rate,
        (people_vaccinated / population) * 100 AS vaccination_rate
    FROM covid_cases cc
    JOIN country_population cp ON cc.country = cp.country
    LEFT JOIN covid_vaccinations cv ON cc.country = cv.country AND cc.date = cv.date
)
SELECT 
    date,
    country,
    death_rate,
    infection_rate,
    vaccination_rate,
    -- Global rankings for each metric
    RANK() OVER (PARTITION BY date ORDER BY death_rate DESC) AS global_death_rate_rank,
    RANK() OVER (PARTITION BY date ORDER BY infection_rate DESC) AS global_infection_rate_rank,
    RANK() OVER (PARTITION BY date ORDER BY vaccination_rate DESC) AS global_vaccination_rate_rank,
    -- Continental rankings
    RANK() OVER (
        PARTITION BY date, continent 
        ORDER BY death_rate DESC
    ) AS continental_death_rate_rank,
    -- Performance vs continental average
    death_rate - AVG(death_rate) OVER (
        PARTITION BY date, continent
    ) AS death_rate_vs_continent_avg,
    infection_rate - AVG(infection_rate) OVER (
        PARTITION BY date, continent
    ) AS infection_rate_vs_continent_avg
FROM country_metrics cm
JOIN country_population cp ON cm.country = cp.country
WHERE cm.date IS NOT NULL;

-- Query 5: Time Series Pattern Detection
SELECT 
    date,
    global_new_cases,
    global_new_deaths,
    global_daily_vaccinations,
    -- 7-day moving averages
    AVG(global_new_cases) OVER (
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS ma7_cases,
    AVG(global_new_deaths) OVER (
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS ma7_deaths,
    -- 14-day moving averages
    AVG(global_new_cases) OVER (
        ORDER BY date 
        ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
    ) AS ma14_cases,
    -- Week-over-week change
    (global_new_cases - LAG(global_new_cases, 7) OVER (ORDER BY date)) / 
    NULLIF(LAG(global_new_cases, 7) OVER (ORDER BY date), 0) * 100 AS wow_case_change,
    -- Detect outliers (values > 2 standard deviations from 30-day mean)
    CASE 
        WHEN ABS(global_new_cases - AVG(global_new_cases) OVER (
            ORDER BY date 
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        )) > (2 * STDDEV(global_new_cases) OVER (
            ORDER BY date 
            ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
        )) THEN 'Outlier'
        ELSE 'Normal'
    END AS case_anomaly_flag,
    -- Trend direction
    CASE 
        WHEN global_new_cases > LAG(global_new_cases, 7) OVER (ORDER BY date) THEN 'Increasing'
        WHEN global_new_cases < LAG(global_new_cases, 7) OVER (ORDER BY date) THEN 'Decreasing'
        ELSE 'Stable'
    END AS trend_direction
FROM (
    SELECT 
        date,
        SUM(new_cases) AS global_new_cases,
        SUM(new_deaths) AS global_new_deaths,
        SUM(daily_vaccinations) AS global_daily_vaccinations
    FROM (
        SELECT country, date, new_cases, new_deaths, 0 AS daily_vaccinations
        FROM covid_cases
        UNION ALL
        SELECT country, date, 0 AS new_cases, 0 AS new_deaths, daily_vaccinations
        FROM covid_vaccinations
    ) combined
    GROUP BY date
) global_stats
ORDER BY date;
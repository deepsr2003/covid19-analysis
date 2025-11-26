-- Rolling Aggregation Queries
-- Advanced window function queries for time-series analysis

-- Rolling Aggregation 1: 7-Day Moving Averages for Cases and Deaths
-- Calculates rolling averages to smooth out daily fluctuations
SELECT 
    country,
    date,
    total_cases,
    new_cases,
    total_deaths,
    new_deaths,
    -- 7-day rolling averages
    AVG(new_cases) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_7day_avg_new_cases,
    AVG(new_deaths) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_7day_avg_new_deaths,
    -- 14-day rolling averages for trend analysis
    AVG(new_cases) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
    ) AS rolling_14day_avg_new_cases,
    AVG(new_deaths) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
    ) AS rolling_14day_avg_new_deaths,
    -- Volatility metrics (standard deviation over 7 days)
    STDDEV(new_cases) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS new_cases_7day_stddev,
    -- Trend detection
    CASE 
        WHEN AVG(new_cases) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) > AVG(new_cases) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN 13 PRECEDING AND 7 PRECEDING
        ) THEN 'Increasing'
        WHEN AVG(new_cases) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) < AVG(new_cases) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN 13 PRECEDING AND 7 PRECEDING
        ) THEN 'Decreasing'
        ELSE 'Stable'
    END AS case_trend_7day
FROM covid_cases
WHERE new_cases > 0 OR new_deaths > 0
ORDER BY country, date;

-- Rolling Aggregation 2: Cumulative Vaccination Progress
-- Tracks vaccination rollout with multiple time windows
SELECT 
    country,
    date,
    daily_vaccinations,
    people_vaccinated,
    people_fully_vaccinated,
    -- Cumulative rolling totals
    SUM(daily_vaccinations) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS cumulative_daily_vaccinations,
    -- 7-day rolling sum of daily vaccinations
    SUM(daily_vaccinations) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_7day_sum_vaccinations,
    -- 30-day rolling sum for monthly vaccination capacity
    SUM(daily_vaccinations) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
    ) AS rolling_30day_sum_vaccinations,
    -- Rolling averages
    AVG(daily_vaccinations) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
    ) AS rolling_7day_avg_vaccinations,
    AVG(daily_vaccinations) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 29 PRECEDING AND CURRENT ROW
    ) AS rolling_30day_avg_vaccinations,
    -- Vaccination acceleration (change in daily rate)
    daily_vaccinations - LAG(daily_vaccinations, 7) OVER (
        PARTITION BY country ORDER BY date
    ) AS weekly_vaccination_acceleration,
    -- Peak vaccination day detection
    CASE 
        WHEN daily_vaccinations = MAX(daily_vaccinations) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING
        ) THEN 'Peak Day'
        ELSE 'Regular Day'
    END AS is_peak_vaccination_day
FROM covid_vaccinations
WHERE daily_vaccinations > 0
ORDER BY country, date;

-- Rolling Aggregation 3: Biweekly Infection Rate Analysis
-- 14-day rolling infection rates for better pandemic assessment
SELECT 
    cc.country,
    cc.date,
    cc.new_cases,
    cc.new_deaths,
    cp.population,
    -- 14-day rolling infection rate
    SUM(cc.new_cases) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date 
        ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
    ) / cp.population * 100 AS biweekly_infection_rate,
    -- 14-day rolling death rate
    SUM(cc.new_deaths) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date 
        ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
    ) / cp.population * 100 AS biweekly_death_rate,
    -- Case fatality rate for 14-day period
    CASE 
        WHEN SUM(cc.new_cases) OVER (
            PARTITION BY cc.country 
            ORDER BY cc.date 
            ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
        ) > 0 THEN 
            (SUM(cc.new_deaths) OVER (
                PARTITION BY cc.country 
                ORDER BY cc.date 
                ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
            ) / SUM(cc.new_cases) OVER (
                PARTITION BY cc.country 
                ORDER BY cc.date 
                ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
            )) * 100
        ELSE 0
    END AS biweekly_case_fatality_rate,
    -- Month-over-month biweekly comparison
    (SUM(cc.new_cases) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date 
        ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
    ) - SUM(cc.new_cases) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date 
        ROWS BETWEEN 43 PRECEDING AND 30 PRECEDING
    )) / NULLIF(SUM(cc.new_cases) OVER (
        PARTITION BY cc.country 
        ORDER BY cc.date 
        ROWS BETWEEN 43 PRECEDING AND 30 PRECEDING
    ), 0) * 100 AS biweekly_month_over_month_change,
    -- Severity classification based on biweekly infection rate
    CASE 
        WHEN (SUM(cc.new_cases) OVER (
            PARTITION BY cc.country 
            ORDER BY cc.date 
            ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
        ) / cp.population * 100) >= 1.0 THEN 'High Transmission'
        WHEN (SUM(cc.new_cases) OVER (
            PARTITION BY cc.country 
            ORDER BY cc.date 
            ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
        ) / cp.population * 100) >= 0.5 THEN 'Moderate Transmission'
        WHEN (SUM(cc.new_cases) OVER (
            PARTITION BY cc.country 
            ORDER BY cc.date 
            ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
        ) / cp.population * 100) >= 0.1 THEN 'Low Transmission'
        ELSE 'Very Low Transmission'
    END AS transmission_level
FROM covid_cases cc
JOIN country_population cp ON cc.country = cp.country
ORDER BY cc.country, cc.date;

-- Rolling Aggregation 4: Global and Continental Rolling Trends
-- Aggregates rolling metrics across geographical regions
SELECT 
    date,
    continent,
    -- Global rolling metrics
    SUM(global_7day_new_cases) AS global_7day_new_cases,
    SUM(global_7day_new_deaths) AS global_7day_new_deaths,
    SUM(global_7day_vaccinations) AS global_7day_vaccinations,
    -- Continental rolling metrics
    SUM(continent_7day_new_cases) AS continent_7day_new_cases,
    SUM(continent_7day_new_deaths) AS continent_7day_new_deaths,
    SUM(continent_7day_vaccinations) AS continent_7day_vaccinations,
    -- Continental contribution to global totals
    (SUM(continent_7day_new_cases) / NULLIF(SUM(global_7day_new_cases), 0)) * 100 AS continent_case_contribution_percent,
    (SUM(continent_7day_new_deaths) / NULLIF(SUM(global_7day_new_deaths), 0)) * 100 AS continent_death_contribution_percent,
    -- Rolling growth rates
    (SUM(continent_7day_new_cases) - LAG(SUM(continent_7day_new_cases), 7) OVER (
        PARTITION BY continent ORDER BY date
    )) / NULLIF(LAG(SUM(continent_7day_new_cases), 7) OVER (
        PARTITION BY continent ORDER BY date
    ), 0) * 100 AS continent_7day_growth_rate
FROM (
    SELECT 
        cc.date,
        cp.continent,
        -- Country-level 7-day rolling metrics
        SUM(cc.new_cases) OVER (
            PARTITION BY cc.country 
            ORDER BY cc.date 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS global_7day_new_cases,
        SUM(cc.new_deaths) OVER (
            PARTITION BY cc.country 
            ORDER BY cc.date 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS global_7day_new_deaths,
        COALESCE(SUM(cv.daily_vaccinations) OVER (
            PARTITION BY cv.country 
            ORDER BY cv.date 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ), 0) AS global_7day_vaccinations,
        -- Continental assignment
        SUM(cc.new_cases) OVER (
            PARTITION BY cc.country 
            ORDER BY cc.date 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS continent_7day_new_cases,
        SUM(cc.new_deaths) OVER (
            PARTITION BY cc.country 
            ORDER BY cc.date 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS continent_7day_new_deaths,
        COALESCE(SUM(cv.daily_vaccinations) OVER (
            PARTITION BY cv.country 
            ORDER BY cv.date 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ), 0) AS continent_7day_vaccinations
    FROM covid_cases cc
    JOIN country_population cp ON cc.country = cp.country
    LEFT JOIN covid_vaccinations cv ON cc.country = cv.country AND cc.date = cv.date
) country_rolling_metrics
GROUP BY date, continent
ORDER BY date, continent;

-- Rolling Aggregation 5: Advanced Pattern Detection
-- Detects waves, peaks, and patterns in pandemic data
WITH rolling_metrics AS (
    SELECT 
        country,
        date,
        new_cases,
        new_deaths,
        daily_vaccinations,
        -- Multiple rolling windows for pattern detection
        AVG(new_cases) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
        ) AS avg_7day_cases,
        AVG(new_cases) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
        ) AS avg_14day_cases,
        AVG(new_cases) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN 27 PRECEDING AND CURRENT ROW
        ) AS avg_28day_cases,
        -- Standard deviations for anomaly detection
        STDDEV(new_cases) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
        ) AS stddev_14day_cases
    FROM covid_cases
)
SELECT 
    country,
    date,
    new_cases,
    avg_7day_cases,
    avg_14day_cases,
    avg_28day_cases,
    -- Wave detection (significant increase from baseline)
    CASE 
        WHEN avg_7day_cases > avg_28day_cases * 1.5 THEN 'Wave Rising'
        WHEN avg_7day_cases > avg_28day_cases * 1.2 THEN 'Wave Building'
        WHEN avg_7day_cases < avg_28day_cases * 0.8 THEN 'Wave Declining'
        ELSE 'Wave Stable'
    END AS wave_status,
    -- Peak detection (local maximum)
    CASE 
        WHEN new_cases = MAX(new_cases) OVER (
            PARTITION BY country 
            ORDER BY date 
            ROWS BETWEEN 3 PRECEDING AND 3 FOLLOWING
        ) AND new_cases > 0 THEN 'Local Peak'
        ELSE 'Not Peak'
    END AS is_local_peak,
    -- Anomaly detection (statistical outliers)
    CASE 
        WHEN ABS(new_cases - avg_14day_cases) > (stddev_14day_cases * 2) THEN 'Statistical Anomaly'
        ELSE 'Normal Range'
    END AS anomaly_status,
    -- Momentum indicator (rate of change)
    (avg_7day_cases - LAG(avg_7day_cases, 7) OVER (
        PARTITION BY country ORDER BY date
    )) / NULLIF(LAG(avg_7day_cases, 7) OVER (
        PARTITION BY country ORDER BY date
    ), 0) * 100 AS case_momentum_percent
FROM rolling_metrics
WHERE new_cases > 0
ORDER BY country, date;
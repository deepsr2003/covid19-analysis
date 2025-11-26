# Query Explanations and Logic Documentation

## Overview

This document explains the logic behind the complex SQL queries used in the COVID-19 analysis project. Each query is designed to extract meaningful insights from the pandemic data using advanced SQL features.

## Key Metrics Queries

### 1. Death Percentage Calculation

**File**: `queries/key_metrics.sql`

**Purpose**: Calculate the death rate as a percentage of total cases for each country and date.

**Logic**:
```sql
CASE 
    WHEN total_cases > 0 THEN (total_deaths / total_cases) * 100
    ELSE 0
END AS death_percentage
```

**Explanation**:
- Uses a CASE statement to handle division by zero
- Only calculates death percentage when there are confirmed cases
- Multiplies by 100 to convert to percentage
- Returns 0 when no cases are recorded

**Window Functions Used**:
- `RANK() OVER (PARTITION BY date ORDER BY total_deaths DESC)`: Ranks countries by death count each day

**Performance Considerations**:
- Indexed on `total_cases` and `total_deaths` columns
- WHERE clause filters out records with zero cases

### 2. Percent Population Infected

**Purpose**: Calculate what percentage of each country's population has been infected.

**Logic**:
```sql
(cc.total_cases / cp.population) * 100 AS percent_population_infected
```

**Explanation**:
- Joins cases data with population data
- Divides total cases by country population
- Multiplies by 100 for percentage
- Handles population normalization across countries

**Milestone Classification**:
```sql
CASE 
    WHEN (cc.total_cases / cp.population) * 100 >= 50 THEN '50%+ Infected'
    WHEN (cc.total_cases / cp.population) * 100 >= 25 THEN '25%+ Infected'
    WHEN (cc.total_cases / cp.population) * 100 >= 10 THEN '10%+ Infected'
    WHEN (cc.total_cases / cp.population) * 100 >= 1 THEN '1%+ Infected'
    ELSE '< 1% Infected'
END AS infection_milestone
```

**Continental Ranking**:
- Uses `RANK()` with `PARTITION BY continent` for regional comparisons
- Helps identify best/worst performers within each continent

### 3. Rolling People Vaccinated

**Purpose**: Calculate cumulative vaccination progress using window functions.

**Core Window Function**:
```sql
SUM(people_vaccinated) OVER (
    PARTITION BY country 
    ORDER BY date 
    ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
) AS rolling_people_vaccinated
```

**Explanation**:
- `PARTITION BY country`: Resets calculation for each country
- `ORDER BY date`: Ensures chronological accumulation
- `ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW`: Includes all previous rows
- Creates running total from start of vaccination campaign

**Velocity Calculation**:
```sql
daily_vaccinations - LAG(daily_vaccinations, 1) OVER (
    PARTITION BY country ORDER BY date
) AS daily_vaccination_acceleration
```

**Explanation**:
- `LAG()` function gets previous day's vaccination count
- Calculates day-over-day change in vaccination rate
- Identifies acceleration/deceleration in vaccination campaigns

## Rolling Aggregations Queries

### 1. 7-Day Moving Averages

**Purpose**: Smooth out daily fluctuations to identify trends.

**Logic**:
```sql
AVG(new_cases) OVER (
    PARTITION BY country 
    ORDER BY date 
    ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
) AS rolling_7day_avg_new_cases
```

**Explanation**:
- 7-day window (6 preceding + current day)
- Reduces noise from daily reporting variations
- Helps identify genuine trend changes vs. anomalies

**Volatility Measurement**:
```sql
STDDEV(new_cases) OVER (
    PARTITION BY country 
    ORDER BY date 
    ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
) AS new_cases_7day_stddev
```

**Purpose**: Measures data consistency and identifies unusual patterns.

### 2. Biweekly Infection Rate Analysis

**Purpose**: 14-day rolling infection rates for better pandemic assessment.

**Logic**:
```sql
SUM(cc.new_cases) OVER (
    PARTITION BY cc.country 
    ORDER BY cc.date 
    ROWS BETWEEN 13 PRECEDING AND CURRENT ROW
) / cp.population * 100 AS biweekly_infection_rate
```

**Explanation**:
- 14-day window aligns with COVID-19 incubation periods
- More stable than daily rates for policy decisions
- Population-normalized for cross-country comparison

**Month-over-Month Comparison**:
```sql
(biweekly_current - biweekly_previous) / biweekly_previous * 100 
AS biweekly_month_over_month_change
```

**Purpose**: Identifies acceleration or deceleration in spread.

### 3. Wave Detection Algorithm

**Purpose**: Identify pandemic waves and peaks automatically.

**Logic**:
```sql
CASE 
    WHEN avg_7day_cases > avg_28day_cases * 1.5 THEN 'Wave Rising'
    WHEN avg_7day_cases > avg_28day_cases * 1.2 THEN 'Wave Building'
    WHEN avg_7day_cases < avg_28day_cases * 0.8 THEN 'Wave Declining'
    ELSE 'Wave Stable'
END AS wave_status
```

**Explanation**:
- Compares short-term (7-day) vs. long-term (28-day) averages
- Thresholds determine wave phase
- 1.5x threshold indicates significant wave
- 1.2x threshold indicates building wave

**Local Peak Detection**:
```sql
CASE 
    WHEN new_cases = MAX(new_cases) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN 3 PRECEDING AND 3 FOLLOWING
    ) AND new_cases > 0 THEN 'Local Peak'
    ELSE 'Not Peak'
END AS is_local_peak
```

**Explanation**:
- 7-day window (3 before + current + 3 after)
- Identifies local maxima in case counts
- Helps mark significant infection peaks

## Country Analysis Queries

### 1. Comprehensive Country Profile

**Purpose**: Complete pandemic profile for any given country.

**Timeline Metrics**:
```sql
MIN(cc.date) AS first_case_date,
MIN(cv.date) AS first_vaccination_date,
DATEDIFF(MIN(cv.date), MIN(cc.date)) AS days_from_first_case_to_first_vaccine
```

**Explanation**:
- Tracks pandemic timeline for each country
- Measures response time (cases to vaccination)
- Helps assess country preparedness

**Performance Categorization**:
```sql
CASE 
    WHEN (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 <= 1.0 
    THEN 'Excellent Death Rate Control'
    WHEN (MAX(cc.total_deaths) / NULLIF(MAX(cc.total_cases), 0)) * 100 <= 2.0 
    THEN 'Good Death Rate Control'
    -- ... more categories
END AS death_rate_performance
```

### 2. Regional Peer Comparison

**Purpose**: Compare countries within the same continent/region.

**Regional Rankings**:
```sql
RANK() OVER (PARTITION BY cp.continent ORDER BY infection_rate DESC) 
AS infection_rank_region
```

**Explanation**:
- Partitions by continent for regional comparison
- Ranks countries within each region
- Identifies best/worst performers regionally

**Performance vs Regional Average**:
```sql
infection_rate - AVG(infection_rate) OVER (PARTITION BY cp.continent) 
AS infection_vs_region_avg
```

**Purpose**: Shows how countries perform relative to their regional peers.

### 3. Economic Correlation Analysis

**Purpose**: Analyzes relationship between pandemic outcomes and economic factors.

**Income Classification**:
```sql
CASE 
    WHEN gdp_per_capita >= 50000 THEN 'High Income'
    WHEN gdp_per_capita >= 20000 THEN 'Upper Middle Income'
    WHEN gdp_per_capita >= 5000 THEN 'Lower Middle Income'
    ELSE 'Low Income'
END AS income_category
```

**Performance Correlation**:
```sql
CASE 
    WHEN gdp_per_capita >= 50000 AND peak_death_rate <= 1.0 
    THEN 'High Income - Good Outcome'
    WHEN gdp_per_capita >= 50000 AND peak_death_rate > 2.0 
    THEN 'High Income - Poor Outcome'
    -- ... more combinations
END AS economic_performance_correlation
```

## Window Functions Deep Dive

### 1. Rolling Totals (Cumulative Sums)

**Pattern**:
```sql
SUM(metric) OVER (
    PARTITION BY grouping_column 
    ORDER BY time_column 
    ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
)
```

**Use Cases**:
- Cumulative case counts
- Running vaccination totals
- Progressive death counts

### 2. Moving Averages

**Pattern**:
```sql
AVG(metric) OVER (
    PARTITION BY grouping_column 
    ORDER BY time_column 
    ROWS BETWEEN n PRECEDING AND CURRENT ROW
)
```

**Use Cases**:
- 7-day case averages
- 14-day death rates
- 30-day vaccination rates

### 3. Lag/Lead Functions

**Pattern**:
```sql
LAG(metric, offset) OVER (
    PARTITION BY grouping_column 
    ORDER BY time_column
)
```

**Use Cases**:
- Day-over-day changes
- Week-over-week growth
- Month-over-month comparisons

### 4. Ranking Functions

**Pattern**:
```sql
RANK() OVER (
    PARTITION BY grouping_column 
    ORDER BY metric_column DESC
)
```

**Use Cases**:
- Country performance rankings
- Continental comparisons
- Global leaderboards

## Performance Optimization Techniques

### 1. Indexing Strategy

**Composite Indexes**:
```sql
CREATE INDEX idx_country_date ON covid_cases(country, date);
```

**Purpose**: Optimizes time-series queries for specific countries.

**Covering Indexes**:
```sql
CREATE INDEX idx_cases_analysis ON covid_cases(country, date, total_cases, new_cases);
```

**Purpose**: Includes all columns needed for common queries to avoid table lookups.

### 2. Query Optimization

**Partition Pruning**:
```sql
WHERE country = 'USA' AND date >= '2021-01-01'
```

**Benefit**: Reduces data scanned by using partition keys effectively.

**Predicate Pushdown**:
```sql
HAVING MAX(cv.people_vaccinated) > 0
```

**Purpose**: Filters early in the execution plan to reduce processing.

### 3. Temporary Tables

**Strategic Materialization**:
```sql
CREATE TEMPORARY TABLE temp_rolling_vaccinations AS
SELECT complex_window_calculations
FROM large_table;
```

**Benefits**:
- Avoids recalculating expensive window functions
- Improves query performance for multiple analyses
- Reduces memory pressure during complex queries

## Data Quality and Validation

### 1. Null Handling

**Safe Division**:
```sql
(total_deaths / NULLIF(total_cases, 0)) * 100
```

**Purpose**: Prevents division by zero errors.

### 2. Data Validation

**Range Checks**:
```sql
WHERE total_cases >= 0 AND new_cases >= 0
```

**Purpose**: Ensures data integrity during imports.

### 3. Consistency Validation

**Logical Relationships**:
```sql
total_cases >= LAG(total_cases) OVER (PARTITION BY country ORDER BY date)
```

**Purpose**: Validates that cumulative values never decrease.

## Advanced Analytical Patterns

### 1. Percentile Calculations

```sql
PERCENT_RANK() OVER (
    PARTITION BY date 
    ORDER BY death_rate
) AS death_rate_percentile
```

**Purpose**: Shows relative performance within peer groups.

### 2. Statistical Anomaly Detection

```sql
CASE 
    WHEN ABS(value - AVG(value) OVER window) > (2 * STDDEV(value) OVER window)
    THEN 'Outlier'
    ELSE 'Normal'
END
```

**Purpose**: Identifies statistical outliers using 2-sigma rule.

### 3. Trend Analysis

```sql
CASE 
    WHEN current_value > LAG(current_value, period) OVER window 
    THEN 'Increasing'
    WHEN current_value < LAG(current_value, period) OVER window 
    THEN 'Decreasing'
    ELSE 'Stable'
END
```

**Purpose**: Classifies trend direction based on historical comparison.

This documentation provides comprehensive explanations of the analytical logic, enabling data analysts to understand, modify, and extend the COVID-19 analysis queries effectively.
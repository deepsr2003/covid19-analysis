# COVID-19 Analysis Project

A comprehensive SQL-based analysis of COVID-19 data tracking case counts, death rates, and vaccination progress across 30 countries.

## Project Overview

This project analyzes COVID-19 datasets containing 98,803 global records to track:
- Case counts and death rates
- Vaccination progress
- Key metrics including death percentage, population infection rates, and rolling vaccination totals

## Technical Implementation

### Database Technologies
- **MySQL** - Primary database
- **Window Functions** - For rolling calculations and analytics
- **CTEs (Common Table Expressions)** - For complex query optimization
- **Temporary Tables** - For pre-calculating metrics
- **Views** - For BI visualization optimization

### Key Metrics Calculated
1. **Death Percentage** - Death rate per country
2. **Percent Population Infected** - Infection rate relative to population
3. **Rolling People Vaccinated** - Cumulative vaccination progress
4. **Percent Population Vaccinated** - Vaccination coverage rate

## Dataset Statistics

- **Total Records**: 98,803
  - COVID Cases: 54,243 records (2020-2024)
  - Vaccinations: 44,530 records (2020-2024)
  - Population Data: 30 records (reference data)
- **Geographic Coverage**: 30 countries across 6 continents
- **Time Period**: 5 years (January 2020 - December 2024)

## Project Structure

```
covid19-analysis/
├── sql/
│   ├── schema.sql              # Database schema and table creation
│   ├── views.sql               # Optimized views for BI
│   ├── temp_tables.sql         # Temporary table definitions
│   └── window_functions.sql    # Window function queries
├── data/
│   ├── covid_cases.csv         # COVID-19 cases dataset
│   ├── covid_vaccinations.csv  # Vaccination dataset
│   └── country_population.csv  # Population reference data
├── queries/
│   ├── key_metrics.sql         # Core metric calculations
│   ├── rolling_aggregations.sql # Rolling window calculations
│   └── country_analysis.sql    # Country-specific analysis
├── scripts/
│   ├── setup.sql               # Database setup script
│   ├── data_import.sql         # Data import procedures
│   └── analysis_runner.sql     # Complete analysis execution
└── docs/
    ├── README.md               # This file
    ├── schema_documentation.md # Database schema details
    └── query_explanations.md    # Query logic documentation
```

## Setup Instructions

1. **Install MySQL** (version 8.0+ recommended)
2. **Create Database:**
   ```sql
   CREATE DATABASE covid19_analysis;
   USE covid19_analysis;
   ```
3. **Execute Setup Script:**
   ```bash
   mysql -u usr -ppass < scripts/setup.sql
   ```
4. **Import Data:**
   ```bash
   mysql -u usr -ppass --local-infile=1 covid19_analysis < scripts/data_import.sql
   ```

## Key Features

### Window Functions Implementation
- Rolling averages for case counts
- Cumulative vaccination totals
- Month-over-month growth rates
- Country ranking comparisons

### Optimized Views
- `percentpopulationvaccinated` - Pre-calculated vaccination coverage
- `deathrate_analysis` - Death rate metrics by country
- `infection_trends` - Rolling infection statistics

### Performance Optimizations
- Temporary tables for expensive calculations
- Indexed columns for faster queries
- Materialized views for BI dashboards

## Sample Queries

### Death Rate Calculation
```sql
SELECT 
    country,
    date,
    total_deaths,
    total_cases,
    (total_deaths / total_cases) * 100 AS death_percentage
FROM covid_cases
WHERE total_cases > 0;
```

### Rolling Vaccination Total
```sql
SELECT 
    country,
    date,
    people_vaccinated,
    SUM(people_vaccinated) OVER (
        PARTITION BY country 
        ORDER BY date 
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    ) AS rolling_people_vaccinated
FROM covid_vaccinations;
```

## Data Sources

- COVID-19 cases data: 98,803 records across 30 countries (2020-2024)
- Vaccination data: Daily vaccination totals by country
- Population data: Country population statistics for rate calculations

## Performance Metrics

- Query execution time: < 2 seconds for complex aggregations
- Data processing: 98,803 records optimized with window functions
- BI visualization ready: Pre-calculated metrics for dashboard integration

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test queries with provided test data
5. Submit a pull request

## License

MIT License - available for educational and commercial purposes.
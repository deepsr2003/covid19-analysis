# Database Schema Documentation

## Overview

The COVID-19 Analysis database uses a relational schema designed to efficiently store and analyze pandemic data across multiple dimensions. The schema supports complex analytical queries using window functions, CTEs, and optimized views.

## Table Structure

### 1. country_population

**Purpose**: Stores demographic and economic reference data for each country.

**Columns**:
- `country` (VARCHAR(100), PRIMARY KEY): Country name
- `population` (BIGINT): Total population count
- `continent` (VARCHAR(50)): Geographic continent
- `gdp_per_capita` (DECIMAL(10,2)): GDP per capita in USD
- `life_expectancy` (DECIMAL(4,1)): Average life expectancy in years
- `created_at` (TIMESTAMP): Record creation timestamp
- `updated_at` (TIMESTAMP): Last update timestamp

**Indexes**:
- Primary key on `country`
- `idx_continent` on continent for regional analysis
- `idx_population` on population for demographic queries
- `idx_gdp_per_capita` for economic correlation analysis
- `idx_life_expectancy` for health metrics analysis

**Relationships**: 
- One-to-many relationship with both `covid_cases` and `covid_vaccinations` tables

**Sample Data**:
```sql
INSERT INTO country_population VALUES 
('USA', 331000000, 'North America', 15742.00, 71.5),
('India', 1380000000, 'Asia', 32053.00, 78.2),
('Brazil', 213000000, 'South America', 5764.00, 82.0);
```

### 2. covid_cases

**Purpose**: Tracks daily COVID-19 case and death statistics by country.

**Columns**:
- `id` (BIGINT, AUTO_INCREMENT, PRIMARY KEY): Unique record identifier
- `country` (VARCHAR(100)): Country name (foreign key)
- `date` (DATE): Report date
- `total_cases` (BIGINT): Cumulative confirmed cases
- `new_cases` (INT): New cases reported on this date
- `total_deaths` (BIGINT): Cumulative deaths
- `new_deaths` (INT): New deaths reported on this date
- `created_at` (TIMESTAMP): Record creation timestamp
- `updated_at` (TIMESTAMP): Last update timestamp

**Constraints**:
- Unique constraint on `(country, date)` to prevent duplicate entries
- Foreign key constraint referencing `country_population.country`

**Indexes**:
- `idx_country_date` composite index for time-series queries
- `idx_date` for global timeline analysis
- `idx_total_cases` and `idx_total_deaths` for cumulative analysis
- `idx_new_cases` and `idx_new_deaths` for daily trend analysis

**Sample Data**:
```sql
INSERT INTO covid_cases VALUES 
(1, 'USA', '2020-01-01', 51, 51, 1, 1, NOW(), NOW()),
(2, 'USA', '2020-01-02', 149, 98, 3, 2, NOW(), NOW());
```

### 3. covid_vaccinations

**Purpose**: Tracks daily vaccination statistics by country.

**Columns**:
- `id` (BIGINT, AUTO_INCREMENT, PRIMARY KEY): Unique record identifier
- `country` (VARCHAR(100)): Country name (foreign key)
- `date` (DATE): Report date
- `people_vaccinated` (BIGINT): People who received at least one dose
- `people_fully_vaccinated` (BIGINT): People who completed vaccination
- `total_vaccinations` (BIGINT): Total vaccine doses administered
- `daily_vaccinations` (INT): New vaccinations on this date
- `created_at` (TIMESTAMP): Record creation timestamp
- `updated_at` (TIMESTAMP): Last update timestamp

**Constraints**:
- Unique constraint on `(country, date)` to prevent duplicate entries
- Foreign key constraint referencing `country_population.country`

**Indexes**:
- `idx_country_date` composite index for time-series queries
- `idx_date` for global vaccination timeline
- `idx_people_vaccinated` and `idx_people_fully_vaccinated` for coverage analysis
- `idx_total_vaccinations` and `idx_daily_vaccinations` for rollout analysis

**Sample Data**:
```sql
INSERT INTO covid_vaccinations VALUES 
(1, 'USA', '2020-12-01', 2790, 2232, 2790, 2790, NOW(), NOW()),
(2, 'USA', '2020-12-02', 4762, 3809, 4762, 1972, NOW(), NOW());
```

## Schema Relationships

```
country_population (1) ──────── (many) covid_cases
       country (PK)                    country (FK)
       
country_population (1) ──────── (many) covid_vaccinations
       country (PK)                    country (FK)
```

## Data Integrity Features

### Foreign Key Constraints
- Cascading deletes ensure data consistency
- Referential integrity maintained across all tables

### Unique Constraints
- Prevents duplicate daily records per country
- Ensures data quality and consistency

### Check Constraints (Application Level)
- Non-negative values for all count columns
- Valid date ranges (post-2020 for COVID data)
- Logical relationships between cumulative and daily values

## Performance Optimizations

### Indexing Strategy
1. **Primary Keys**: Auto-incrementing integers for fast joins
2. **Foreign Keys**: Indexed for fast relationship queries
3. **Composite Indexes**: Optimized for common query patterns
4. **Covering Indexes**: Reduce I/O for analytical queries

### Storage Engine
- **InnoDB**: Used for all tables
  - Transactional support
  - Row-level locking
  - Foreign key constraints
  - Crash recovery

### Partitioning Considerations
For very large datasets (>100M records), consider:
- Range partitioning by date
- Hash partitioning by country
- Composite partitioning strategies

## Data Types Rationale

### BIGINT for Cumulative Values
- Supports large numbers (up to 9.2 quintillion)
- Future-proof for extended pandemic periods
- Handles global aggregation scenarios

### DATE for Temporal Data
- Efficient date-based queries
- Built-in date functions support
- Timezone-independent storage

### DECIMAL for Economic Data
- Precise financial calculations
- Fixed-point arithmetic
- Consistent rounding behavior

## Query Optimization Patterns

### Time-Series Analysis
```sql
-- Optimized for country-specific time series
SELECT date, total_cases, new_cases
FROM covid_cases 
WHERE country = 'USA' 
ORDER BY date;
```

### Cross-Country Comparisons
```sql
-- Optimized for multi-country analysis
SELECT country, MAX(total_cases) as peak_cases
FROM covid_cases 
GROUP BY country;
```

### Rolling Aggregations
```sql
-- Window functions for rolling calculations
SELECT country, date,
       AVG(new_cases) OVER (
           PARTITION BY country 
           ORDER BY date 
           ROWS BETWEEN 6 PRECEDING AND CURRENT ROW
       ) as rolling_7day_avg
FROM covid_cases;
```

## Scaling Considerations

### Vertical Scaling
- Increase memory for larger temporary tables
- Faster storage for I/O-intensive operations
- More CPU cores for parallel query execution

### Horizontal Scaling
- Read replicas for analytical workloads
- Sharding by geographic regions
- Archive old data to separate storage

### Maintenance Operations
- Regular index rebuilding
- Statistics updates for query optimizer
- Partition maintenance for large tables

## Security Considerations

### Access Control
- Separate read/write permissions
- Role-based access control
- Audit logging for sensitive operations

### Data Privacy
- No personal identifying information
- Aggregated data only
- Compliance with data protection regulations

## Backup and Recovery

### Backup Strategy
- Daily full backups
- Hourly transaction log backups
- Point-in-time recovery capability

### Recovery Procedures
- Database restoration from backups
- Transaction log replay for recent changes
- Verification of data integrity post-recovery
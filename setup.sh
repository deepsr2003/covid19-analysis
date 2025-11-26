#!/bin/bash

# COVID-19 Analysis Database Setup Script

echo "COVID-19 Analysis Database Setup"
echo "================================"
echo ""

# Check if we're in the right directory
if [ ! -f "scripts/setup.sql" ]; then
    echo "Error: Please run this script from covid19-analysis directory"
    exit 1
fi

echo "Step 1: Testing MySQL connection..."
if mysqladmin ping -h localhost -u usr -ppass --silent; then
    echo "MySQL connection successful"
else
    echo "Error: MySQL connection failed"
    echo "Possible solutions:"
    echo "1. Start MySQL service: brew services restart mysql"
    echo "2. Create user manually (as root):"
    echo "   mysql -u root"
    echo "   CREATE USER 'usr'@'localhost' IDENTIFIED BY 'pass';"
    echo "   GRANT ALL PRIVILEGES ON *.* TO 'usr'@'localhost';"
    echo "   FLUSH PRIVILEGES;"
    exit 1
fi

echo ""
echo "Step 2: Creating database schema..."
mysql -u usr -ppass < scripts/setup.sql

if [ $? -eq 0 ]; then
    echo "Database schema created successfully"
else
    echo "Error: Schema creation failed"
    exit 1
fi

echo ""
echo "Step 3: Importing data..."
mysql -u usr -ppass --local-infile=1 covid19_analysis < scripts/data_import.sql

if [ $? -eq 0 ]; then
    echo "Data import completed successfully"
else
    echo "Error: Data import failed"
    exit 1
fi

echo ""
echo "Step 4: Running analysis..."
mysql -u usr -ppass covid19_analysis < scripts/analysis_runner.sql

if [ $? -eq 0 ]; then
    echo "Analysis completed successfully"
else
    echo "Warning: Analysis execution failed - database is ready for manual queries"
fi

echo ""
echo "Setup completed successfully!"
echo ""
echo "Database Summary:"
echo "==============="

mysql -u usr -ppass covid19_analysis -e "
SELECT 
    'Database Summary' AS metric,
    '' AS value,
    '' AS details
UNION ALL
SELECT 
    'Countries in database',
    CAST(COUNT(*) AS CHAR),
    'countries'
FROM country_population
UNION ALL
SELECT 
    'COVID case records',
    CAST(COUNT(*) AS CHAR),
    'records'
FROM covid_cases
UNION ALL
SELECT 
    'Vaccination records', 
    CAST(COUNT(*) AS CHAR),
    'records'
FROM covid_vaccinations;
" 2>/dev/null

echo ""
echo "Sample queries:"
echo "==============="
echo "mysql -u usr -ppass covid19_analysis < queries/key_metrics.sql"
echo "mysql -u usr -ppass covid19_analysis < queries/rolling_aggregations.sql"
echo "mysql -u usr -ppass covid19_analysis < queries/country_analysis.sql"
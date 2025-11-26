#!/bin/bash

# Final verification script for COVID-19 Analysis Project

echo "COVID-19 Analysis Project - Final Verification"
echo "=========================================="
echo ""

# Check if database exists and is accessible
if ! mysql -u usr -ppass -e "USE covid19_analysis;" 2>/dev/null; then
    echo "Error: Database not accessible. Run setup.sh first."
    exit 1
fi

echo "Database Status: OK"
echo ""

# Verify record counts
echo "Record Count Verification:"
echo "========================"

mysql -u usr -ppass covid19_analysis -e "
SELECT 
    'COVID Cases Records' as table_name,
    COUNT(*) as record_count
FROM covid_cases
UNION ALL
SELECT 
    'Vaccination Records' as table_name,
    COUNT(*) as record_count  
FROM covid_vaccinations
UNION ALL
SELECT 
    'Population Records' as table_name,
    COUNT(*) as record_count
FROM country_population
UNION ALL
SELECT 
    'TOTAL RECORDS' as table_name,
    SUM(record_count) as record_count
FROM (
    SELECT COUNT(*) as record_count FROM covid_cases
    UNION ALL
    SELECT COUNT(*) as record_count FROM covid_vaccinations
    UNION ALL
    SELECT COUNT(*) as record_count FROM country_population
) AS all_records;
" 2>/dev/null

echo ""

# Test key queries
echo "Key Query Verification:"
echo "======================="

echo "1. Death Rate Calculation:"
mysql -u usr -ppass covid19_analysis -e "
SELECT 
    country,
    ROUND((MAX(total_deaths) / MAX(total_cases)) * 100, 2) as death_rate
FROM covid_cases 
WHERE total_cases > 0
GROUP BY country
ORDER BY death_rate DESC
LIMIT 3;
" 2>/dev/null

echo ""
echo "2. Vaccination Coverage:"
mysql -u usr -ppass covid19_analysis -e "
SELECT 
    country,
    ROUND((MAX(people_vaccinated) / population) * 100, 2) as vaccination_coverage
FROM covid_vaccinations cv
JOIN country_population cp ON cv.country = cp.country
GROUP BY country, population
ORDER BY vaccination_coverage DESC
LIMIT 3;
" 2>/dev/null

echo ""
echo "3. Date Range Coverage:"
mysql -u usr -ppass covid19_analysis -e "
SELECT 
    'Cases Date Range' as data_type,
    MIN(date) as earliest_date,
    MAX(date) as latest_date
FROM covid_cases
UNION ALL
SELECT 
    'Vaccinations Date Range' as data_type,
    MIN(date) as earliest_date,
    MAX(date) as latest_date
FROM covid_vaccinations;
" 2>/dev/null

echo ""
echo "Project Structure Verification:"
echo "==========================="

# Check required files exist
required_files=(
    "README.md"
    "IMPLEMENTATION_SUMMARY.md"
    "setup.sh"
    "scripts/setup.sql"
    "scripts/data_import.sql"
    "scripts/analysis_runner.sql"
    "queries/key_metrics.sql"
    "queries/rolling_aggregations.sql"
    "queries/country_analysis.sql"
    "sql/schema.sql"
    "sql/views.sql"
    "sql/temp_tables.sql"
    "sql/window_functions.sql"
    "docs/schema_documentation.md"
    "docs/query_explanations.md"
    "data/country_population.csv"
    "data/covid_cases.csv"
    "data/covid_vaccinations.csv"
)

missing_files=()
for file in "${required_files[@]}"; do
    if [ ! -f "$file" ]; then
        missing_files+=("$file")
    fi
done

if [ ${#missing_files[@]} -eq 0 ]; then
    echo "All required files present"
else
    echo "Missing files:"
    for file in "${missing_files[@]}"; do
        echo "  - $file"
    done
fi

echo ""
echo "GitHub Readiness Check:"
echo "======================"

# Check for AI-like content in main files
echo "Checking for AI-like content in documentation..."
ai_content_found=false

# Check README.md for common AI phrases
if grep -q "I've successfully\|Perfect!\|Let me\|🎉\|✅" README.md 2>/dev/null; then
    echo "Warning: README.md contains AI-like content"
    ai_content_found=true
fi

# Check implementation summary
if [ -f "IMPLEMENTATION_SUMMARY.md" ]; then
    if grep -q "🎉\|✅\|🚀\|Perfect\|Successfully" IMPLEMENTATION_SUMMARY.md 2>/dev/null; then
        echo "Warning: IMPLEMENTATION_SUMMARY.md contains AI-like content"
        ai_content_found=true
    fi
fi

if [ "$ai_content_found" = false ]; then
    echo "Documentation appears clean and professional"
fi

echo ""
if [ ${#missing_files[@]} -eq 0 ] && [ "$ai_content_found" = false ]; then
    echo "Status: PROJECT READY FOR GITHUB"
    echo ""
    echo "Next steps:"
    echo "1. Initialize git repository: git init"
    echo "2. Add files: git add ."
    echo "3. Commit: git commit -m 'Initial commit: COVID-19 Analysis Project'"
    echo "4. Create remote repository on GitHub"
    echo "5. Push: git push origin main"
else
    echo "Status: PROJECT NEEDS CLEANUP"
    echo "Address the issues above before pushing to GitHub"
fi
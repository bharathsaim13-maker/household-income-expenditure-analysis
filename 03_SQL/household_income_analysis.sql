/*
===============================================================================
PROJECT : HOUSEHOLD INCOME & EXPENDITURE ANALYSIS
DATABASE: household_income_project

END-TO-END FLOW
1. Create/select database
2. Remove old staging tables (if they exist)
3. Create six raw tables
4. Import CSV files into the raw tables
5. Verify imported data and record counts
6. Run 15 data-quality validation checks
7. Run summary and relationship checks
8. Confirm final database structure for Power BI

/*=============================================================================
  SECTION 1 — DATABASE CREATION AND SELECTION
=============================================================================*/

CREATE DATABASE IF NOT EXISTS household_income_project;
USE household_income_project;


/*=============================================================================
  SECTION 2 — REMOVE OLD STAGING TABLES
  Only staging tables are removed. Raw tables are not affected.
=============================================================================*/

DROP TABLE IF EXISTS household_profile_staging;
DROP TABLE IF EXISTS household_members_staging;
DROP TABLE IF EXISTS household_income_staging;
DROP TABLE IF EXISTS household_expenditure_staging;
DROP TABLE IF EXISTS household_transactions_staging;
DROP TABLE IF EXISTS household_loans_savings_staging;


/*=============================================================================
  SECTION 3 — CREATE SIX RAW TABLES
  Column names and data types correspond to the project CSV structure.
=============================================================================*/

CREATE TABLE IF NOT EXISTS household_profile_raw (
    Household_ID VARCHAR(20),
    State VARCHAR(100),
    Region VARCHAR(100),
    District VARCHAR(100),
    Rural_Urban VARCHAR(30),
    Household_Size INT,
    Head_Age INT,
    Head_Occupation VARCHAR(100),
    Head_Education VARCHAR(100),
    Housing_Status VARCHAR(100),
    Annual_Income_Estimate_INR DECIMAL(15,2),
    Survey_Year INT
);

CREATE TABLE IF NOT EXISTS household_members_raw (
    Member_ID VARCHAR(20),
    Household_ID VARCHAR(20),
    Member_No INT,
    Age INT,
    Gender VARCHAR(30),
    Relationship_to_Head VARCHAR(100),
    Education_Level VARCHAR(100),
    Employment_Status VARCHAR(100),
    Monthly_Earned_Income_INR DECIMAL(15,2)
);

CREATE TABLE IF NOT EXISTS household_income_raw (
    Income_Record_ID VARCHAR(20),
    Household_ID VARCHAR(20),
    `Month` VARCHAR(20),
    State VARCHAR(100),
    Rural_Urban VARCHAR(30),
    Salary_Income_INR DECIMAL(15,2),
    Business_Income_INR DECIMAL(15,2),
    Agricultural_Income_INR DECIMAL(15,2),
    Pension_Income_INR DECIMAL(15,2),
    Other_Income_INR DECIMAL(15,2),
    Net_Monthly_Income_INR DECIMAL(15,2),
    Income_Source_Primary VARCHAR(100)
);

CREATE TABLE IF NOT EXISTS household_expenditure_raw (
    Expenditure_Record_ID VARCHAR(20),
    Household_ID VARCHAR(20),
    `Month` VARCHAR(20),
    State VARCHAR(100),
    Rural_Urban VARCHAR(30),
    Household_Size INT,
    Food_INR DECIMAL(15,2),
    Housing_Rent_INR DECIMAL(15,2),
    Electricity_Water_INR DECIMAL(15,2),
    Transport_INR DECIMAL(15,2),
    Education_INR DECIMAL(15,2),
    Healthcare_INR DECIMAL(15,2),
    Communication_INR DECIMAL(15,2),
    Clothing_INR DECIMAL(15,2),
    Entertainment_INR DECIMAL(15,2),
    Other_Expenses_INR DECIMAL(15,2),
    Total_Monthly_Expenditure_INR DECIMAL(15,2),
    Per_Capita_Expenditure_INR DECIMAL(15,2)
);

CREATE TABLE IF NOT EXISTS household_transactions_raw (
    Transaction_ID VARCHAR(20),
    Household_ID VARCHAR(20),
    Transaction_Date DATE,
    State VARCHAR(100),
    Rural_Urban VARCHAR(30),
    Category VARCHAR(100),
    Item_Description VARCHAR(255),
    Amount_INR DECIMAL(15,2),
    Payment_Mode VARCHAR(100),
    Merchant_Type VARCHAR(100)
);

CREATE TABLE IF NOT EXISTS household_loans_savings_raw (
    Finance_Record_ID VARCHAR(20),
    Household_ID VARCHAR(20),
    As_Of_Month VARCHAR(20),
    State VARCHAR(100),
    Loan_Type VARCHAR(100),
    Outstanding_Loan_INR DECIMAL(15,2),
    Monthly_EMI_INR DECIMAL(15,2),
    Savings_Balance_INR DECIMAL(15,2),
    Investment_Balance_INR DECIMAL(15,2),
    Monthly_Household_Income_INR DECIMAL(15,2),
    Financial_Notes VARCHAR(500)
);


/*=============================================================================
  SECTION 4 — CSV DATA IMPORT
=============================================================================

RECOMMENDED METHOD — MYSQL WORKBENCH TABLE DATA IMPORT WIZARD

For each table:
1. In SCHEMAS, expand household_income_project > Tables.
2. Right-click the target raw table.
3. Select Table Data Import Wizard.
4. Browse to the corresponding CSV file.
5. Confirm "First row contains column names".
6. Check column mapping and complete the import.

CSV-to-table mapping:
- Household_Profile_Raw.csv        -> household_profile_raw
- Household_Members_Raw.csv        -> household_members_raw
- Household_Income_Raw.csv         -> household_income_raw
- Household_Expenditure_Raw.csv    -> household_expenditure_raw
- Household_Transactions_Raw.csv  -> household_transactions_raw
- Household_Loans_Savings_Raw.csv -> household_loans_savings_raw

Use the exact filenames available on your computer.

OPTIONAL LOAD DATA TEMPLATE
The following is an example only. Uncomment and change the file path for
your computer. LOAD DATA LOCAL INFILE must be enabled in the client/server.
Do not run these commands if the tables already contain the imported records.

LOAD DATA LOCAL INFILE 'C:/YOUR_PROJECT_PATH/Household_Profile_Raw.csv'
INTO TABLE household_profile_raw
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\\n'
IGNORE 1 ROWS;

Repeat with the matching file and table for the other five datasets.
*/


/*=============================================================================
  SECTION 5 — RAW TABLE RECORD COUNT VERIFICATION
  Expected project totals: 100,000 records.
=============================================================================*/

SELECT 'household_profile_raw' AS Table_Name, COUNT(*) AS Total_Records
FROM household_profile_raw
UNION ALL
SELECT 'household_members_raw', COUNT(*) FROM household_members_raw
UNION ALL
SELECT 'household_income_raw', COUNT(*) FROM household_income_raw
UNION ALL
SELECT 'household_expenditure_raw', COUNT(*) FROM household_expenditure_raw
UNION ALL
SELECT 'household_transactions_raw', COUNT(*) FROM household_transactions_raw
UNION ALL
SELECT 'household_loans_savings_raw', COUNT(*) FROM household_loans_savings_raw;

SELECT
    (SELECT COUNT(*) FROM household_profile_raw) +
    (SELECT COUNT(*) FROM household_members_raw) +
    (SELECT COUNT(*) FROM household_income_raw) +
    (SELECT COUNT(*) FROM household_expenditure_raw) +
    (SELECT COUNT(*) FROM household_transactions_raw) +
    (SELECT COUNT(*) FROM household_loans_savings_raw) AS Total_Raw_Records;


/*=============================================================================
  SECTION 6 — DATA QUALITY VALIDATION (DQ01 TO DQ15)
  All queries are SELECT-only and preserve the original raw data.
=============================================================================*/

-- DQ01: Net income reconciliation
SELECT Income_Record_ID, Household_ID, `Month`,
       Net_Monthly_Income_INR,
       COALESCE(Salary_Income_INR,0) +
       COALESCE(Business_Income_INR,0) +
       COALESCE(Agricultural_Income_INR,0) +
       COALESCE(Pension_Income_INR,0) +
       COALESCE(Other_Income_INR,0) AS Calculated_Income_INR
FROM household_income_raw
WHERE ABS(COALESCE(Net_Monthly_Income_INR,0) -
       (COALESCE(Salary_Income_INR,0) +
        COALESCE(Business_Income_INR,0) +
        COALESCE(Agricultural_Income_INR,0) +
        COALESCE(Pension_Income_INR,0) +
        COALESCE(Other_Income_INR,0))) > 0.01;

-- DQ02: Negative income values
SELECT *
FROM household_income_raw
WHERE Salary_Income_INR < 0
   OR Business_Income_INR < 0
   OR Agricultural_Income_INR < 0
   OR Pension_Income_INR < 0
   OR Other_Income_INR < 0
   OR Net_Monthly_Income_INR < 0;

-- DQ03: Negative expenditure values
SELECT *
FROM household_expenditure_raw
WHERE Food_INR < 0
   OR Housing_Rent_INR < 0
   OR Electricity_Water_INR < 0
   OR Transport_INR < 0
   OR Education_INR < 0
   OR Healthcare_INR < 0
   OR Communication_INR < 0
   OR Clothing_INR < 0
   OR Entertainment_INR < 0
   OR Other_Expenses_INR < 0;

-- DQ04: Total expenditure reconciliation
SELECT Expenditure_Record_ID, Household_ID, `Month`,
       Total_Monthly_Expenditure_INR,
       COALESCE(Food_INR,0) +
       COALESCE(Housing_Rent_INR,0) +
       COALESCE(Electricity_Water_INR,0) +
       COALESCE(Transport_INR,0) +
       COALESCE(Education_INR,0) +
       COALESCE(Healthcare_INR,0) +
       COALESCE(Communication_INR,0) +
       COALESCE(Clothing_INR,0) +
       COALESCE(Entertainment_INR,0) +
       COALESCE(Other_Expenses_INR,0) AS Calculated_Expenditure_INR
FROM household_expenditure_raw
WHERE ABS(COALESCE(Total_Monthly_Expenditure_INR,0) -
       (COALESCE(Food_INR,0) +
        COALESCE(Housing_Rent_INR,0) +
        COALESCE(Electricity_Water_INR,0) +
        COALESCE(Transport_INR,0) +
        COALESCE(Education_INR,0) +
        COALESCE(Healthcare_INR,0) +
        COALESCE(Communication_INR,0) +
        COALESCE(Clothing_INR,0) +
        COALESCE(Entertainment_INR,0) +
        COALESCE(Other_Expenses_INR,0))) > 0.01;

-- DQ05: Per-capita expenditure validation
SELECT Expenditure_Record_ID, Household_ID, `Month`,
       Household_Size, Total_Monthly_Expenditure_INR,
       Per_Capita_Expenditure_INR,
       Total_Monthly_Expenditure_INR / NULLIF(Household_Size,0)
           AS Calculated_Per_Capita_INR
FROM household_expenditure_raw
WHERE Household_Size > 0
  AND ABS(COALESCE(Per_Capita_Expenditure_INR,0) -
          (Total_Monthly_Expenditure_INR / Household_Size)) > 0.01;

-- DQ06: Invalid household size
SELECT Household_ID, Household_Size
FROM household_profile_raw
WHERE Household_Size IS NULL
   OR Household_Size < 1
   OR Household_Size > 30;

-- DQ07: Invalid member age
SELECT Member_ID, Household_ID, Age
FROM household_members_raw
WHERE Age IS NULL OR Age < 0 OR Age > 120;

-- DQ08: Member household reference not found in profile
SELECT m.Member_ID, m.Household_ID
FROM household_members_raw AS m
LEFT JOIN household_profile_raw AS p
       ON m.Household_ID = p.Household_ID
WHERE p.Household_ID IS NULL;

-- DQ09: Duplicate transaction IDs
SELECT Transaction_ID, COUNT(*) AS Occurrences
FROM household_transactions_raw
GROUP BY Transaction_ID
HAVING COUNT(*) > 1;

-- DQ10: Zero or negative transaction amount
SELECT Transaction_ID, Household_ID, Transaction_Date, Amount_INR
FROM household_transactions_raw
WHERE Amount_INR IS NULL OR Amount_INR <= 0;

-- DQ11: Transaction date outside reporting period
SELECT Transaction_ID, Household_ID, Transaction_Date
FROM household_transactions_raw
WHERE Transaction_Date IS NULL
   OR Transaction_Date < '2024-04-01'
   OR Transaction_Date > '2025-03-31';

-- DQ12: Duplicate household-month income records
SELECT Household_ID, `Month`, COUNT(*) AS Occurrences,
       GROUP_CONCAT(Income_Record_ID ORDER BY Income_Record_ID) AS Record_IDs
FROM household_income_raw
GROUP BY Household_ID, `Month`
HAVING COUNT(*) > 1;

-- DQ13: Transaction state differs from household profile state
SELECT t.Transaction_ID, t.Household_ID,
       t.State AS Transaction_State,
       p.State AS Profile_State
FROM household_transactions_raw AS t
JOIN household_profile_raw AS p
  ON t.Household_ID = p.Household_ID
WHERE NOT (t.State <=> p.State);

-- DQ14: EMI is more than 50% of monthly household income (review flag)
SELECT Finance_Record_ID, Household_ID,
       Monthly_EMI_INR, Monthly_Household_Income_INR,
       ROUND(100 * Monthly_EMI_INR /
             NULLIF(Monthly_Household_Income_INR,0),2)
             AS EMI_Income_Percentage
FROM household_loans_savings_raw
WHERE Monthly_Household_Income_INR > 0
  AND Monthly_EMI_INR / Monthly_Household_Income_INR > 0.50;

-- DQ15: EMI present when there is no outstanding loan / no active loan
SELECT Finance_Record_ID, Household_ID, Loan_Type,
       Outstanding_Loan_INR, Monthly_EMI_INR
FROM household_loans_savings_raw
WHERE (COALESCE(Outstanding_Loan_INR,0) = 0
       OR LOWER(TRIM(COALESCE(Loan_Type,''))) = 'no active loan')
  AND COALESCE(Monthly_EMI_INR,0) <> 0;


/*=============================================================================
  SECTION 7 — HOUSEHOLD RELATIONSHIP / COVERAGE CHECKS
=============================================================================*/

-- Household count in profile table
SELECT COUNT(DISTINCT Household_ID) AS Unique_Households
FROM household_profile_raw;

-- Members whose household reference is missing (same relationship check)
SELECT COUNT(*) AS Members_Without_Profile
FROM household_members_raw AS m
LEFT JOIN household_profile_raw AS p
       ON m.Household_ID = p.Household_ID
WHERE p.Household_ID IS NULL;

-- Income records by month
SELECT `Month`, COUNT(*) AS Income_Records,
       SUM(Net_Monthly_Income_INR) AS Total_Net_Income_INR
FROM household_income_raw
GROUP BY `Month`
ORDER BY `Month`;

-- Expenditure records by month
SELECT `Month`, COUNT(*) AS Expenditure_Records,
       SUM(Total_Monthly_Expenditure_INR) AS Total_Expenditure_INR
FROM household_expenditure_raw
GROUP BY `Month`
ORDER BY `Month`;

-- Transactions by payment mode
SELECT Payment_Mode, COUNT(*) AS Transaction_Count,
       SUM(Amount_INR) AS Total_Transaction_Amount_INR
FROM household_transactions_raw
GROUP BY Payment_Mode
ORDER BY Transaction_Count DESC;


/*=============================================================================
  SECTION 8 — FINAL DATABASE VERIFICATION
=============================================================================*/

-- List all tables in the project database
SHOW TABLES;

-- Confirm that the six expected raw tables exist
SELECT COUNT(*) AS Raw_Tables_Present
FROM information_schema.tables
WHERE table_schema = 'household_income_project'
  AND table_type = 'BASE TABLE'
  AND table_name IN (
      'household_profile_raw',
      'household_members_raw',
      'household_income_raw',
      'household_expenditure_raw',
      'household_transactions_raw',
      'household_loans_savings_raw'
  );

-- Confirm that no staging tables remain
SELECT COUNT(*) AS Staging_Tables_Remaining
FROM information_schema.tables
WHERE table_schema = 'household_income_project'
  AND table_type = 'BASE TABLE'
  AND table_name IN (
      'household_profile_staging',
      'household_members_staging',
      'household_income_staging',
      'household_expenditure_staging',
      'household_transactions_staging',
      'household_loans_savings_staging'
  );

-- Final raw-table row counts
SELECT 'household_profile_raw' AS Table_Name, COUNT(*) AS Total_Records
FROM household_profile_raw
UNION ALL
SELECT 'household_members_raw', COUNT(*) FROM household_members_raw
UNION ALL
SELECT 'household_income_raw', COUNT(*) FROM household_income_raw
UNION ALL
SELECT 'household_expenditure_raw', COUNT(*) FROM household_expenditure_raw
UNION ALL
SELECT 'household_transactions_raw', COUNT(*) FROM household_transactions_raw
UNION ALL
SELECT 'household_loans_savings_raw', COUNT(*) FROM household_loans_savings_raw;

-- Expected project total: 100,000 raw records
SELECT
    (SELECT COUNT(*) FROM household_profile_raw) +
    (SELECT COUNT(*) FROM household_members_raw) +
    (SELECT COUNT(*) FROM household_income_raw) +
    (SELECT COUNT(*) FROM household_expenditure_raw) +
    (SELECT COUNT(*) FROM household_transactions_raw) +
    (SELECT COUNT(*) FROM household_loans_savings_raw) AS Total_Raw_Records;


/*=============================================================================
  END OF MYSQL PROJECT SCRIPT

  FINAL OUTPUT:
  - One database: household_income_project
  - Six raw tables
  - No staging tables
  - CSV import procedure documented
  - 15 read-only data-quality checks
  - Summary and relationship checks
  - Final verification for Power BI handover

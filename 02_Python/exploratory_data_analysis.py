import mysql.connector
from getpass import getpass

try:
    conn = mysql.connector.connect(
        host="localhost",
        user="root",
        password=getpass("Enter MySQL password: "),
        database="household_income_project"
    )

    if conn.is_connected():
        print("MySQL connection successful!")
        print("Database: household_income_project")

except mysql.connector.Error as error:
    raise SystemExit(f"MySQL connection failed: {error}")

import pandas as pd

# Six raw MySQL tables
tables = [
    "household_profile_raw",
    "household_members_raw",
    "household_income_raw",
    "household_expenditure_raw",
    "household_transactions_raw",
    "household_loans_savings_raw"
]

# Dictionary to store datasets
data = {}

print("\n========== LOADING DATASETS ==========\n")

for table in tables:

    cursor = conn.cursor()
    cursor.execute(f"SELECT * FROM `{table}`")

    rows = cursor.fetchall()
    columns = [column[0] for column in cursor.description]

    df = pd.DataFrame(rows, columns=columns)

    data[table] = df

    print(f"{table}: {df.shape[0]} rows and {df.shape[1]} columns")

    cursor.close()

total_records = sum(df.shape[0] for df in data.values())

print("\n========== DATA LOADING COMPLETED ==========")
print("Total datasets:", len(data))
print("Total records:", total_records)

# ==========================================
# EDA PART 1: DATA UNDERSTANDING
# ==========================================

print("\n========== DATASET OVERVIEW ==========\n")

for table_name, df in data.items():

    print("\nDataset:", table_name)
    print("Rows:", df.shape[0])
    print("Columns:", df.shape[1])

    print("\nColumn Names:")
    print(list(df.columns))

    print("\nData Types:")
    print(df.dtypes)

    print("\nFirst 5 Records:")
    print(df.head())

    print("-" * 70)

print("\n========== MISSING VALUES ANALYSIS ==========\n")

for table_name, df in data.items():

    print("\nDataset:", table_name)

    missing = df.isnull().sum()

    print(missing[missing > 0])

    print("Total Missing Values:", missing.sum())
    
print("\n========== DUPLICATE RECORD ANALYSIS ==========\n")

for table_name, df in data.items():

    duplicates = df.duplicated().sum()

    print(table_name, ":", duplicates, "duplicate rows")

print("\n========== STATISTICAL SUMMARY ==========\n")

for table_name, df in data.items():

    print("\nDataset:", table_name)

    print(df.describe(include="all").T)

# ==========================================
# EDA PART 2: NUMERICAL ANALYSIS
# ==========================================

import pandas as pd
import numpy as np
import matplotlib.pyplot as plt
import seaborn as sns

numeric_columns = {
    "household_profile_raw": [
        "Household_Size",
        "Head_Age",
        "Annual_Income_Estimate_INR"
    ],
    "household_members_raw": [
        "Age",
        "Monthly_Earned_Income_INR"
    ],
    "household_income_raw": [
        "Net_Monthly_Income_INR"
    ],
    "household_expenditure_raw": [
        "Total_Monthly_Expenditure_INR",
        "Per_Capita_Expenditure_INR"
    ],
    "household_transactions_raw": [
        "Amount_INR"
    ],
    "household_loans_savings_raw": [
        "Outstanding_Loan_INR",
        "Monthly_EMI_INR",
        "Savings_Balance_INR",
        "Investment_Balance_INR"
    ]
}

for table, columns in numeric_columns.items():

    print("\n==========", table, "==========")

    print(data[table][columns].describe().round(2))
    
# ==========================================
# NUMERICAL DISTRIBUTION HISTOGRAMS
# ==========================================

for table, columns in numeric_columns.items():

    for column in columns:

        plt.figure(figsize=(8, 4))

        sns.histplot(
            data=data[table],
            x=column,
            kde=True
        )

        plt.title(f"Distribution of {column}")
        plt.xlabel(column)
        plt.ylabel("Frequency")

        plt.tight_layout()
        plt.show()

df = data["household_expenditure_raw"]

print("Expenditure Percentiles:")
print(df["Total_Monthly_Expenditure_INR"].quantile(
    [0.25, 0.50, 0.75, 0.90, 0.95, 0.99]
))

print("\nTop 10 Highest Expenditure Records:")
print(
    df.nlargest(10, "Total_Monthly_Expenditure_INR")[
        ["Expenditure_Record_ID", "Household_ID",
         "Month", "Total_Monthly_Expenditure_INR"]
    ]
)

df = data["household_expenditure_raw"]

top10 = df.nlargest(
    10, "Total_Monthly_Expenditure_INR"
)

columns_to_check = [
    "Expenditure_Record_ID",
    "Household_ID",
    "Month",
    "State",
    "Rural_Urban",
    "Household_Size",
    "Food_INR",
    "Housing_Rent_INR",
    "Electricity_Water_INR",
    "Transport_INR",
    "Education_INR",
    "Healthcare_INR",
    "Communication_INR",
    "Clothing_INR",
    "Entertainment_INR",
    "Other_Expenses_INR",
    "Total_Monthly_Expenditure_INR"
]

print(top10[columns_to_check].to_string(index=False))

exp = data["household_expenditure_raw"]
inc = data["household_income_raw"]
profile = data["household_profile_raw"]

# Select the two households
household_ids = ["HH02435", "HH03364"]

print("========== HOUSEHOLD PROFILE ==========")

print(
    profile[
        profile["Household_ID"].isin(household_ids)
    ][[
        "Household_ID",
        "State",
        "Household_Size",
        "Annual_Income_Estimate_INR"
    ]].to_string(index=False)
)

print("\n========== EXPENDITURE VS INCOME ==========")

comparison = exp[
    exp["Household_ID"].isin(household_ids)
][[
    "Household_ID",
    "Month",
    "Total_Monthly_Expenditure_INR"
]].merge(
    inc[[
        "Household_ID",
        "Month",
        "Net_Monthly_Income_INR"
    ]],
    on=["Household_ID", "Month"],
    how="left",
    validate="many_to_many"
)

comparison["Income_Expenditure_Difference"] = (
    comparison["Net_Monthly_Income_INR"]
    - comparison["Total_Monthly_Expenditure_INR"]
)

print(comparison.sort_values(
    ["Household_ID", "Month"]
).to_string(index=False))

inc = data["household_income_raw"]

household_ids = ["HH02435", "HH03364"]

print("Income table data types:")
print(inc[["Household_ID", "Month"]].dtypes)

print("\nMatching household IDs in income table:")
print(
    inc[inc["Household_ID"].isin(household_ids)][
        ["Household_ID", "Month", "Net_Monthly_Income_INR"]
    ].to_string(index=False)
)

print("\nSample household IDs in income table:")
print(inc["Household_ID"].unique()[:20])

print("\nSample month values in income table:")
print(inc["Month"].unique()[:15])

profile_ids = set(
    data["household_profile_raw"]["Household_ID"]
)

income_ids = set(
    data["household_income_raw"]["Household_ID"]
)

expenditure_ids = set(
    data["household_expenditure_raw"]["Household_ID"]
)

print("========== HOUSEHOLD COVERAGE ==========")

print("Profile households:", len(profile_ids))
print("Income households:", len(income_ids))
print("Expenditure households:", len(expenditure_ids))

print("\nIncome households found in Profile:",
      len(income_ids.intersection(profile_ids)))

print("Expenditure households found in Profile:",
      len(expenditure_ids.intersection(profile_ids)))

print("\nIncome households missing from Profile:",
      len(income_ids - profile_ids))

print("Expenditure households missing from Profile:",
      len(expenditure_ids - profile_ids))

income_ids = set(
    data["household_income_raw"]["Household_ID"]
)

expenditure_ids = set(
    data["household_expenditure_raw"]["Household_ID"]
)

common_ids = income_ids.intersection(expenditure_ids)

income_only = income_ids - expenditure_ids
expenditure_only = expenditure_ids - income_ids

print("========== HOUSEHOLD OVERLAP ==========")

print("Households with both income and expenditure:",
      len(common_ids))

print("Households with income only:",
      len(income_only))

print("Households with expenditure only:",
      len(expenditure_only))

print("Total unique households across both datasets:",
      len(income_ids.union(expenditure_ids)))

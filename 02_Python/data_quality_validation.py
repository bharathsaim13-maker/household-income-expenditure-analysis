
import numpy as np
from pathlib import Path
import pandas as pd

excel = pd.ExcelFile(INPUT_FILE)
data = {
    sheet: pd.read_excel(INPUT_FILE, sheet_name=sheet)
    for sheet in excel.sheet_names if sheet.endswith("_Raw")
}
rules = pd.read_excel(INPUT_FILE, sheet_name="DQ_Rules")
issues = []

def flag(rule_id, sheet, mask, key_columns, details):
    """Record rule violations only. Never changes source data."""
    df = data[sheet]
    mask = pd.Series(mask, index=df.index).fillna(False).astype(bool)
    rule = rules.loc[rules["Rule_ID"] == rule_id].iloc[0]
    for idx in df.index[mask]:
        row = df.loc[idx]
        record_key = " | ".join(f"{col}={row[col]}" for col in key_columns)
        issues.append({
            "Rule_ID": rule_id,
            "Rule_Name": rule["Rule_Name"],
            "Target_Sheet": sheet,
            "Excel_Row": int(idx + 2),  # header is Excel row 1
            "Record_Key": record_key,
            "Severity": rule["Severity"],
            "Issue_Description": rule["Issue_Description"],
            "Observed_Details": details(row),
        })

profile = data["Household_Profile_Raw"]
members = data["Household_Members_Raw"]
income = data["Household_Income_Raw"]
expenditure = data["Household_Expenditure_Raw"]
transactions = data["Household_Transactions_Raw"]
finance = data["Household_Loans_Savings_Raw"]

income_cols = [
    "Salary_Income_INR", "Business_Income_INR",
    "Agricultural_Income_INR", "Pension_Income_INR", "Other_Income_INR"
]
expense_cols = [
    "Food_INR", "Housing_Rent_INR", "Electricity_Water_INR",
    "Transport_INR", "Education_INR", "Healthcare_INR",
    "Communication_INR", "Clothing_INR", "Entertainment_INR",
    "Other_Expenses_INR"
]

# DQ01: net income must not be lower than the component sum (INR 1 tolerance)
income_sum = income[income_cols].sum(axis=1)
flag("DQ01", "Household_Income_Raw",
     income["Net_Monthly_Income_INR"] < income_sum - 1,
     ["Income_Record_ID", "Household_ID", "Month"],
     lambda r: f"Net={r['Net_Monthly_Income_INR']:.2f}; components_sum={sum(r[c] for c in income_cols):.2f}")

# DQ02: all income components non-negative
flag("DQ02", "Household_Income_Raw", (income[income_cols] < 0).any(axis=1),
     ["Income_Record_ID", "Household_ID", "Month"],
     lambda r: "; ".join(f"{c}={r[c]}" for c in income_cols if r[c] < 0))

# DQ03: all expenditure categories non-negative
flag("DQ03", "Household_Expenditure_Raw", (expenditure[expense_cols] < 0).any(axis=1),
     ["Expenditure_Record_ID", "Household_ID", "Month"],
     lambda r: "; ".join(f"{c}={r[c]}" for c in expense_cols if r[c] < 0))

# DQ04: reported expenditure total matches the 10 category columns (INR 1 tolerance)
expense_sum = expenditure[expense_cols].sum(axis=1)
flag("DQ04", "Household_Expenditure_Raw",
     (expenditure["Total_Monthly_Expenditure_INR"] - expense_sum).abs() > 1,
     ["Expenditure_Record_ID", "Household_ID", "Month"],
     lambda r: f"Reported={r['Total_Monthly_Expenditure_INR']:.2f}; category_sum={sum(r[c] for c in expense_cols):.2f}; difference={r['Total_Monthly_Expenditure_INR']-sum(r[c] for c in expense_cols):.2f}")

# DQ05: per-capita expenditure matches total / positive household size (INR 2 tolerance)
expected_pc = expenditure["Total_Monthly_Expenditure_INR"] / expenditure["Household_Size"].replace(0, np.nan)
flag("DQ05", "Household_Expenditure_Raw",
     (expenditure["Household_Size"] <= 0) |
     ((expected_pc - expenditure["Per_Capita_Expenditure_INR"]).abs() > 2),
     ["Expenditure_Record_ID", "Household_ID", "Month"],
     lambda r: f"Size={r['Household_Size']}; reported_pc={r['Per_Capita_Expenditure_INR']:.2f}; expected_pc={(r['Total_Monthly_Expenditure_INR']/r['Household_Size']) if r['Household_Size'] > 0 else 'undefined'}")

# DQ06: household size must be 1–30
flag("DQ06", "Household_Profile_Raw",
     (profile["Household_Size"] < 1) | (profile["Household_Size"] > 30),
     ["Household_ID"], lambda r: f"Household_Size={r['Household_Size']}")

# DQ07: member age must be 0–120
flag("DQ07", "Household_Members_Raw",
     (members["Age"] < 0) | (members["Age"] > 120),
     ["Member_ID", "Household_ID"], lambda r: f"Age={r['Age']}")

# DQ08: every member Household_ID must exist in the profile table
valid_households = set(profile["Household_ID"])
flag("DQ08", "Household_Members_Raw",
     ~members["Household_ID"].isin(valid_households),
     ["Member_ID", "Household_ID"],
     lambda r: f"Household_ID={r['Household_ID']} not found in Household_Profile_Raw")

# DQ09: flag every row participating in a duplicate Transaction_ID
flag("DQ09", "Household_Transactions_Raw",
     transactions["Transaction_ID"].duplicated(keep=False),
     ["Transaction_ID", "Household_ID", "Transaction_Date"],
     lambda r: f"Transaction_ID={r['Transaction_ID']} appears more than once")

# DQ10: transaction amount must be greater than zero
flag("DQ10", "Household_Transactions_Raw", transactions["Amount_INR"] <= 0,
     ["Transaction_ID", "Household_ID", "Transaction_Date"],
     lambda r: f"Amount_INR={r['Amount_INR']}")

# DQ11: transaction date must be in the reporting year
tx_dates = pd.to_datetime(transactions["Transaction_Date"], errors="coerce")
flag("DQ11", "Household_Transactions_Raw",
     tx_dates.isna() | (tx_dates < pd.Timestamp("2024-04-01")) |
     (tx_dates > pd.Timestamp("2025-03-31")),
     ["Transaction_ID", "Household_ID", "Transaction_Date"],
     lambda r: f"Transaction_Date={r['Transaction_Date']}")

# DQ12: Household_ID + Month must be unique in monthly income
flag("DQ12", "Household_Income_Raw",
     income.duplicated(["Household_ID", "Month"], keep=False),
     ["Income_Record_ID", "Household_ID", "Month"],
     lambda r: f"Household_ID={r['Household_ID']}, Month={r['Month']} occurs more than once")

# DQ13: transaction State must match the household profile State
state_lookup = profile.set_index("Household_ID")["State"]
profile_state = transactions["Household_ID"].map(state_lookup)
flag("DQ13", "Household_Transactions_Raw",
     profile_state.notna() & (transactions["State"] != profile_state),
     ["Transaction_ID", "Household_ID", "Transaction_Date"],
     lambda r: f"Transaction_State={r['State']}; Profile_State={state_lookup.get(r['Household_ID'])}")

# DQ14: flag EMI greater than 50% of monthly household income
flag("DQ14", "Household_Loans_Savings_Raw",
     finance["Monthly_EMI_INR"] > 0.5 * finance["Monthly_Household_Income_INR"],
     ["Finance_Record_ID", "Household_ID", "As_Of_Month"],
     lambda r: f"EMI={r['Monthly_EMI_INR']:.2f}; income={r['Monthly_Household_Income_INR']:.2f}; EMI_share={(r['Monthly_EMI_INR']/r['Monthly_Household_Income_INR']*100) if r['Monthly_Household_Income_INR'] > 0 else float('inf'):.1f}%")

# DQ15: if loan balance is zero or no active loan is stated, EMI must be zero
no_active_loan = finance["Loan_Type"].astype(str).str.strip().str.casefold().eq("no active loan")
flag("DQ15", "Household_Loans_Savings_Raw",
     ((finance["Outstanding_Loan_INR"] == 0) | no_active_loan) &
     (finance["Monthly_EMI_INR"] != 0),
     ["Finance_Record_ID", "Household_ID", "As_Of_Month"],
     lambda r: f"Loan_Type={r['Loan_Type']}; Outstanding={r['Outstanding_Loan_INR']}; EMI={r['Monthly_EMI_INR']}")

issues_df = pd.DataFrame(issues, columns=[
    "Rule_ID", "Rule_Name", "Target_Sheet", "Excel_Row",
    "Record_Key", "Severity", "Issue_Description", "Observed_Details"
])
summary = rules[["Rule_ID", "Rule_Name", "Target_Sheet", "Severity"]].copy()
counts = issues_df.groupby("Rule_ID").size().to_dict() if not issues_df.empty else {}
summary["Issue_Count"] = summary["Rule_ID"].map(counts).fillna(0).astype(int)
record_counts = pd.read_excel(INPUT_FILE, sheet_name="Record_Counts")

with pd.ExcelWriter(OUTPUT_FILE, engine="openpyxl") as writer:
    summary.to_excel(writer, index=False, sheet_name="Summary")
    issues_df.to_excel(writer, index=False, sheet_name="Issues")
    rules.to_excel(writer, index=False, sheet_name="DQ_Rules_Reference")
    record_counts.to_excel(writer, index=False, sheet_name="Record_Counts")

print(f"Validation completed. Rules checked: {len(rules)}")
print(f"Total flagged rows across rules: {len(issues_df)}")
print(f"Report saved to: {OUTPUT_FILE.resolve()}")
print("\nIssue counts by rule:")
print(summary[["Rule_ID", "Rule_Name", "Issue_Count"]].to_string(index=False))
print("\nThe original workbook was not modified.")

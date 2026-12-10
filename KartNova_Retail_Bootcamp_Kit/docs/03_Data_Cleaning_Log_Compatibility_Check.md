# Data Cleaning Log — Project Compatibility Check

**Reviewed file:** [03_Data_Cleaning_Log_Categorized.md](03_Data_Cleaning_Log_Categorized.md)  
**Project requirements checked against:** [01_Project_Brief.md](01_Project_Brief.md), [02_Data_Dictionary.md](02_Data_Dictionary.md), [README.md](../README.md), and the stakeholder kickoff notes.

## Overall assessment

**Partially compatible; not yet complete for project sign-off.**

The categorized log has 50 data-quality entries and 17 business-rule entries, covering all major source families and many useful cleaning actions. It meets the brief's minimum of 20 logged issue types. However, several explicit stakeholder checks and reference-data requirements are missing or only mentioned as future validation. The log also has not yet demonstrated that the cleaning rules were applied or that final control totals reconcile.

## Requirement-by-requirement check

| Project requirement | Status | Evidence in categorized log | Compatibility gap / action |
|---|---|---|---|
| At least 20 logged cleaning issues, each with rule, tool and affected-row information | **Partial** | DQ-01–DQ-50 | More than 20 entries exist, but some counts are estimates or descriptions rather than verified before/after counts. Confirm the affected rows and execution evidence for each rule. |
| Profile all four regions and 48 order files | **Mostly covered** | DQ-01–DQ-20 | Regional structure and common formatting are logged. Explicitly record the Pune US-date exception and East date pattern/counts. |
| Test orders and test customers are excluded | **Partial** | DQ-09 mentions `QA-TEST`; BR-01 discusses blank guest IDs | `TEST001` and other known test identifiers are not explicitly profiled. Count and exclude QA records separately from legitimate guest checkouts. |
| Repeated headers, footers, reruns and latest status updates | **Covered** | DQ-01, DQ-02, DQ-05, DQ-06 | Reconcile the final unique order-line count after applying chronology and duplicate rules. |
| South ERP headers, column order and thousands separators | **Covered** | DQ-03, DQ-16 | Verify that every South field is mapped by name and amounts parse correctly. |
| East semicolon-delimited files and date parsing | **Partial** | DQ-04, DQ-13 | DQ-13 is generic; document East's ISO/text-month formats and validate month boundaries. |
| Discounts normalized to 0–100 percentage points | **Covered as a rule** | DQ-17, DQ-18, BR-04 | Run validation on the cleaned field and document the resulting invalid/blank counts. |
| Date exceptions, impossible dates, blank delivery dates, dates outside FY 2025-26 | **Partial** | DQ-13 | Pune's MM/DD/YYYY window and counts of impossible/out-of-fiscal-year values are not recorded. Also verify delivery-date/status consistency. |
| CRM master/delta precedence and guest checkout handling | **Covered as a rule** | BR-01, BR-09 | Demonstrate the final merge and customer control total. |
| Duplicate customer profiles by email or phone | **Missing** | No matching entry | Normalize email/phone and profile potential duplicates. Record counts and a reviewed resolution rule; do not merge on a shared contact automatically. |
| Orphan order keys to customer, store and product; orphan return order/SKU keys | **Partial** | DQ-43–DQ-45 and BR-06 mention reconciliation | No anti-join results or affected-row counts are recorded. Add completed counts for each relationship and describe whether records are retained, flagged or excluded. |
| Product catalogue revisions and historical effective prices/costs | **Partial** | DQ-35, DQ-39, BR-12, BR-13 | Selecting the latest catalogue row supports a current dimension, but historical profitability needs a price/cost effective-date rule by order date. |
| Returns, RTO, cancellations and refunds are not double-counted | **Partial** | BR-05–BR-07, BR-15 | State and test the exact calculation treatment for returned lines, RTO, cancelled lines with refunds, and refunds sourced from the returns log. |
| East damage-in-transit concern | **Missing from cleaning log** | No source-quality finding or completed analysis result | This is principally an analysis question, not necessarily a cleaning defect. Ensure return-reason normalization preserves the damage category and analyze East rates against other regions in the report. |
| Regional targets are wide, in ₹ lakh, and need unpivot/conversion | **Missing** | No target/stores reference entries | Add target ingestion rules: use row 4 headers, exclude the Total row, unpivot 4 regions × 12 months, convert lakh to INR (`× 100,000`), and validate all 48 region-month targets. |
| Store master/reference data quality | **Partial** | DQ-09 only mentions QA store and expected count | Profile `stores_master.csv` itself: blank/duplicate store codes, allowed region/type values, and order-to-store orphan keys. |
| Product fields comply with dictionary | **Mostly covered** | DQ-33–DQ-41 | Check product-name length/type and category/sub-category membership after mapping. Keep missing cost as `NULL`; do not present inferred values as confirmed. |
| Returns fields comply with dictionary | **Mostly covered** | DQ-42–DQ-50 | Check refund amount against the related eligible order-line value; confirm return IDs are unique after duplicate handling and all return keys resolve. |
| Final project control totals and financial control values | **Not demonstrated** | Summary table remains blank | Fill raw rows, removals, clean rows and pass/fail for 24,175 order lines, 15,036 orders, 240 products, 16 stores, 7,150 customers, 1,383 returns, approx. ₹469.5 lakh sales before refunds, and approx. ₹30.1 lakh refunds. |
| Required deliverable path | **Not compatible yet** | Categorized file is `03_Data_Cleaning_Log_Categorized.md` | The brief names `docs/03_Data_Cleaning_Log.md` as the deliverable. The original is still a template; transfer reviewed, verified findings into that required path before submission. |

## Priority actions before sign-off

1. Profile and count test orders/customers, duplicate CRM emails/phones, and all orphan-key relationships.
2. Resolve and verify date parsing, especially Pune's MM/DD/YYYY exception and East's source formats.
3. Add target and store-master ingestion/validation rules.
4. Define historical product cost/price effective dates and the no-double-count rules for returns, RTO, cancellations and refunds.
5. Execute the rules, replace estimated counts with verified affected-row counts, and complete the control-total summary.
6. Copy the approved results to the project-required `docs/03_Data_Cleaning_Log.md` path; retain this categorized file as a working/audit copy if useful.

**Status definitions:** Covered = explicitly represented in the log; Partial = a related item exists but validation, specificity or counts are incomplete; Missing = no corresponding logged rule or finding.

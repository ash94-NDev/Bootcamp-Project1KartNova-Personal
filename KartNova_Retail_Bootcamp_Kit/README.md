# KartNova Retail – FY 2025-26 Sales & Operations Analytics

> **4-day bootcamp capstone** · MySQL · Excel (Power Query + Pivots)/Power BI (.pbix) · GitHub Copilot · GitHub · *(optional)* Python/pandas
>
> KartNova Retail Pvt. Ltd. is a **fictional** Indian omnichannel retailer. Every customer, order and amount in this kit is synthetic.

## Project Summary

KartNova Retail operates across **Website**, **App**, and **16 locations** (12 stores and 4 regional online fulfilment centres) across **North, South, East, and West India**. For leadership's **FY 2026-27 strategy offsite**, this project cleans and models raw omnichannel exports from five source systems into a MySQL star schema for **FY 2025-26 (1 Apr 2025 – 31 Mar 2026)**, reconciles sales against targets, diagnoses profitability, return/RTO, and COD leakage, and delivers an interactive Excel/Power BI dashboard and executive report.

* **Core Framing:** KartNova doesn't just need more sales; it needs to keep more margin from the sales it already has.
* **Headline Performance (`Q1`, `Q2`, `Q19`):** `₹469.04 lakh` net sales across `14,141` orders and `31,638` units (`₹3,316.85` AOV, `24.71%` gross margin), peaking in **October 2025** at `₹70.21 lakh` (`+115.07%` MoM vs. September's `₹32.65 lakh`; `+79.64%` vs. the `₹39.09 lakh` monthly average).
* **Customer Scope Note:** Identified customer queries (`Q10`–`Q12`, `Q20`, `WHERE customer_id IS NOT NULL`, `4,807` customers) total `~₹449.15 lakh` in net sales; the `~₹19.89 lakh` gap vs. `₹469.04 lakh` reflects valid sales lines without a mapped `customer_id`.
* **Scope Boundaries:** Marketing spend, inventory holding costs, post-operating-expense net profit, and FY 2026-27 figures are outside scope. All recommendation figures below are **illustrative planning estimates** before marketing or operating cost changes.

---

## Top 5 Insights

| # | Insight | Why It Matters |
|---|---|---|
| 1 | **Electronics Volume vs. Margin Mismatch:** Electronics generates `₹185.55 lakh` in net sales (~40% of total net sales) at just `5.45%` gross margin (`₹10.11 lakh`, ~9% of total margin), with `₹2.06 lakh` in below-cost margin loss in October 2025 (`Q1`, `Q7`, `Q8`). In discount bands (`Q9`), `41%+` discount lines drop to `-28.80%` gross margin (`-₹0.60 lakh` across `172` lines). | Growing Electronics revenue adds limited profit unless discount governance and below-cost price checks are tightened. |
| 2 | **COD Failure & RTO Drag:** On online orders (App & Website), COD has an `18.81%` combined cancellation and RTO rate (`674` of `3,584` lines) versus `4.99%` for UPI, costing `₹12.98 lakh` (`₹1,298,471.50`) in lost net sales compared with UPI's `₹6.79 lakh` (`Q16`). | Nearly 1 in 5 online COD order lines fails to convert into completed net sales, creating direct top-line and reverse-logistics drag. |
| 3 | **Fashion Margin Strength vs. Size/Fit Returns:** Fashion delivers `₹45.18 lakh` in gross margin (~39% of total margin) at a `44.71%` margin rate (`Q7`), but records a `17.83%` return rate (`768` returns on `4,307` delivered lines; `₹15.28 lakh` refunds), with `471` of `768` returns tied to `Size/fit issue` (`Q14`). | Most Fashion returns stem from fit friction that clearer size and measurement guidance can help reduce. |
| 4 | **East Regional Delivery Lag, Refund Share & Transit Damage:** East online deliveries average `6.08` days (App) and `6.02` days (Website) versus `4.04–4.11` days in other regions (`Q17`), carry a `10.53%` refund burden (`₹7.22 lakh` of `₹68.59 lakh` net sales, `Q18`), and see `WH-KOL` log `88` `Damaged in transit` returns (`29.83%` of its `295` returns vs. `43–49` at other hubs, `Q15`). | Slower delivery timelines and warehouse/transit damage point directly to operational improvements in East fulfilment and packaging. |
| 5 | **Repeat Buyer Core & At-Risk Win-Back Pool:** Repeat buyers (`61.47%`, `2,955` of `4,807` identified buyers) drive `86.56%` (`₹388.80 lakh`) of identified customer net sales (`Q12`), while `587` `At risk` customers represent `₹69.56 lakh` in net sales (`15.49%`) at `181.1` days average recency (`Q20`). | Retaining core repeat buyers and selectively re-engaging lapsed high-history (`At risk`) buyers offers high-leverage growth. |

---

## Quantified Recommendations (Illustrative Scenarios)

| # | Action | Owner | Target & Math (Illustrative) | Est. Gross Margin Impact | Key Risk / Trade-Off |
|---|---|---|---|---|---|
| 1 | **Set Electronics price floors and require approval for discounts above 30%** (monitoring below-cost lines and `41%+` discount loss bands) | Vikram Mehta (CFO) | Recover `50%` of October 2025's `₹2.06 lakh` below-cost margin loss (`Q8`) | **`₹1.03 lakh`** *(Oct 2025 benchmark)* | Allows for intentional clearance; may trim short-term promotional volume; excludes operating/marketing costs. |
| 2 | **Confirm COD orders before dispatch and nudge UPI** (plus faster failed-delivery escalation on online orders) | Sourav Das (Supply Chain) | Cut online COD cancel + RTO by `5` percentage points (`18.81%` → `13.81%`, `~₹3.45 lakh` recovered net sales out of `₹12.98 lakh` lost, `Q16`) × `24.71%` gross margin (`Q1`) | **`₹0.85 lakh`** | Extra confirmation steps could create friction for legitimate COD buyers; test before full rollout. |
| 3 | **Add Fashion size guides and audit WH-KOL packaging** (pairing garment fit guidance with packaging/transit checks) | Sourav Das (Supply Chain) | Cut Fashion refunds by `10%` (`₹1.53 lakh` of `₹15.28 lakh`, `Q14`) × `44.71%` Fashion gross margin (`Q7`) | **`₹0.68 lakh`** | Only Fashion refund savings are counted in this estimate; any `WH-KOL` packaging/transit gains are additional upside. |
| 4 | **Win back At-Risk customers with capped offers** (using margin-safe thresholds rather than below-cost discounts) | Fatima Khan (CRM) | Reactivate `5%` of the `₹69.56 lakh` `At risk` customer net sales pool (`~₹3.48 lakh` sales, `Q20`) × `24.71%` gross margin (`Q1`) | **`₹0.86 lakh`** | Depends on customer response rates and offer cost; excluded from core operational baseline due to incentive expense. |

**Total Estimated Illustrative Gross Margin Impact:** **`~₹3.42 lakh`** (`₹1.03L + ₹0.85L + ₹0.68L + ₹0.86L`).

### Why These Four, in This Order
1. **Price floors first:** Largest single gross margin estimate (`₹1.03 lakh`) and most directly controllable via policy change; the `50%` target leaves room for deliberate clearance.
2. **COD second:** The `18.81%` vs. `4.99%` gap against UPI makes a `5`-point reduction a modest starting target, though checkout friction requires testing first.
3. **Fashion and WH-KOL third:** Protects high-margin existing business (`44.71%` Fashion margin); counting only Fashion savings keeps the math conservative while treating `WH-KOL` damage reduction as upside.
4. **Win-back fourth:** Placed last because customer response is uncertain and promotional offers carry cost.

---

## Dashboard Preview

![KartNova FY 2025-26 Dashboard](outputs/charts/kartnova_fy25_26_dashboard.png)

- **Dashboard Screenshot Path:** `outputs/charts/kartnova_fy25_26_dashboard.png`
- **Management Presentation:** [KartNova_FY25-26_Management_Review.pptx](outputs/report/KartNova_FY25-26_Management_Review.pptx) (8 slides)
---

## Repository Structure

```text
KartNova_Retail_Bootcamp_Kit/
├── README.md                     ← final project overview, insights, recommendations & runbook
├── .github/
│   ├── copilot-instructions.md   ← project context GitHub Copilot reads automatically
│   └── pull_request_template.md
├── docs/
│   ├── 00_stakeholder_inputs/    ← stakeholder emails & kick-off notes
│   ├── 01_Project_Brief.md
│   ├── 02_Data_Dictionary.md
│   ├── 03_Data_Cleaning_Log.md   ← cleaning & validation log
│   ├── 04_Analysis_Report_TEMPLATE.md
│   ├── 05_Copilot_Prompt_Log.md  ← verified Copilot prompt & review log
│   └── 06_Presentation_Guide.md
├── raw_data/                     ← READ-ONLY source exports (never edit)
├── sql/
├── excel/                        ← Excel/Power BI dashboard workbook & template
├── python/                       ← optional stretch pandas pipeline
├── copilot/Prompt_Library.md
└── outputs/
    ├── staging_csv/
    ├── cleaned_data/             ← view CSV exports for Power BI
    ├── charts/                   ← dashboard screenshots
    └── report/                   ← final report (kartnova_fy25_26_report.md) + slides
```

## Control Totals (Cleaned Data Reference)

| Check | Expected |
|---|---|
| Clean order lines (unique `order_id` + `line_no`) | **24,175** |
| Distinct orders | **15,036** |
| Products (unique SKUs) | **240** |
| Stores (excluding the QA test store) | **16** |
| Customer IDs after appending the Q1 2026 delta | **7,150** |
| Returns after removing duplicates and orphan orders | **1,383** |
| Net sales FY 2025-26, excl. cancelled & RTO lines, **before** refunds | **≈ ₹469.5 lakh** (±1%) |
| Refunds | **≈ ₹30.1 lakh** (±1%) |

---

## How to Reproduce

1. **Keep `raw_data/` untouched:** Never edit files inside `raw_data/`.
2. **Load & clean in MySQL 8.x:** Run `sql/00_create_database.sql` and `sql/01_load_raw_data.sql` (update the local path in the script header first), then run `sql/02_cleaning_TODO.sql` and `sql/03_validation_checks.sql`.
3. **Run analysis & export views:** Execute `sql/04_analysis_questions.sql` (`Q1`–`Q20`) and `sql/05_views_for_excel.sql`, then export the cleaned view outputs to `outputs/cleaned_data/`.
4. **Refresh Power BI & review report:** Open your `.pbix` dashboard and refresh data against `outputs/cleaned_data/`, export `outputs/charts/kartnova_fy25_26_dashboard.png`, and review `outputs/report/kartnova_fy25_26_report.md`.
5. **Optional pandas check:** Run `python/stretch_pandas_pipeline.ipynb` to cross-check the order pipeline totals in pandas.

---

## Rules of the Road & Credits

* **Rules of the Road:** `raw_data/` remains read-only with all transformations documented in `docs/03_Data_Cleaning_Log.md`; commits follow clear prefixes (`feat:`, `fix:`, `docs:`, `data:`); every Copilot-assisted query/draft is verified against source data and logged in `docs/05_Copilot_Prompt_Log.md`.
* **Credits:** Built for the 4-day Retail Analytics Bootcamp capstone using synthetic **KartNova Retail Pvt. Ltd.** data and instructions from `docs/01_Project_Brief.md`, with SQL/Power BI/reporting workflows assisted and audited alongside GitHub Copilot and Gemini.
# KartNova Retail Pvt. Ltd. — FY 2025–26 Sales & Operations Analytics Report

## 1. Executive Summary & Scope
KartNova Retail operates across **Website**, **App**, and **16 locations** (12 stores and 4 regional online fulfilment centres) across **North, South, East, and West India**. For FY 2025–26 (Apr 2025 – Mar 2026), this report consolidates cleaned order, return, product, customer, and target data to provide a single source of truth for leadership.

* **Definitions:** Net sales excludes `Cancelled` and `RTO` lines and shipping; gross margin equals net sales minus catalogue cost (`net_amount - cost_amount`); AOV is net sales divided by non-cancelled, non-RTO orders; return rate is returned lines divided by delivered online lines; fiscal quarters run Q1 (Apr–Jun), Q2 (Jul–Sep), Q3 (Oct–Dec), and Q4 (Jan–Mar).
* **Scope Boundary:** Marketing spend, inventory holding costs, post-operating-expense net profit, and FY 2026–27 figures are outside scope. All ₹ recommendation impacts below are **illustrative planning scenarios** (gross margin estimates before marketing or operating cost changes).

### Headline FY 2025–26 KPIs (Q1, Q2, Q19)
* **Net Sales:** `₹469.04 lakh` (`₹4.69 Cr`) across `14,141` orders and `31,638` units (`Q1`)
* **Average Order Value (AOV):** `₹3,316.85` (`Q1`)
* **Gross Margin:** `24.71%` overall (`Q1`)
* **Peak Month:** October 2025 at `₹70.21 lakh` (`+115.07%` MoM vs. September's `₹32.65 lakh`; `+79.64%` vs. the `₹39.09 lakh` monthly average; `Q2`, `Q19`)

---

## 2. Top 5 Insights

| # | Insight | Why It Matters |
|---|---|---|
| 1 | **Electronics Volume vs. Margin Mismatch:** Electronics generates `₹185.55 lakh` in net sales (~40% of total net sales) at just `5.45%` gross margin (`₹10.11 lakh`, ~9% of total margin), with `₹2.06 lakh` in below-cost margin loss in October 2025 (`Q1`, `Q7`, `Q8`). In discount bands (`Q9`), `41%+` discount lines drop to `-28.80%` gross margin (`-₹0.60 lakh` across `172` lines). | Growing Electronics revenue adds limited profit unless discount governance and below-cost price checks are tightened. |
| 2 | **COD Failure & RTO Drag:** On online orders (App & Website), COD has an `18.81%` combined cancellation and RTO rate (`674` of `3,584` lines) versus `4.99%` for UPI, costing `₹12.98 lakh` (`₹1,298,471.50`) in lost net sales compared with UPI's `₹6.79 lakh` (`Q16`). | Nearly 1 in 5 online COD order lines fails to convert into completed net sales, creating direct top-line and reverse-logistics drag. |
| 3 | **Fashion Margin Strength vs. Size/Fit Returns:** Fashion delivers `₹45.18 lakh` in gross margin (~39% of total margin) at a `44.71%` margin rate (`Q7`), but records a `17.83%` return rate (`768` returns on `4,307` delivered lines; `₹15.28 lakh` refunds), with `471` of `768` returns tied to `Size/fit issue` (`Q14`). | Most Fashion returns stem from fit friction that clearer size and measurement guidance can help reduce. |
| 4 | **East Regional Delivery Lag, Refund Share & Transit Damage:** East online deliveries average `6.08` days (App) and `6.02` days (Website) versus `4.04–4.11` days in other regions (`Q17`), carry a `10.53%` refund burden (`₹7.22 lakh` of `₹68.59 lakh` net sales, `Q18`), and see `WH-KOL` log `88` `Damaged in transit` returns (`29.83%` of its `295` returns vs. `43–49` at other hubs, `Q15`). | Slower delivery timelines and warehouse/transit damage point directly to operational improvements in East fulfilment and packaging. |
| 5 | **Repeat Buyer Core & At-Risk Win-Back Pool:** Repeat customers (`61.47%`, `2,955` of `4,807` identified buyers) drive `86.56%` (`₹388.80 lakh`) of identified customer net sales (`Q12`), while `587` `At risk` customers represent `₹69.56 lakh` in net sales (`15.49%`) at `181.1` average days recency (`Q20`). *(Note: Customer-level totals cover non-null `customer_id` rows totaling `~₹449.15 lakh`; the `~₹19.89 lakh` gap to `₹469.04 lakh` reflects orders without a mapped `customer_id`.)* | Retaining core repeat buyers and selectively re-engaging lapsed high-history (`At risk`) buyers offers high-leverage growth. |

---

## 3. Quantified Recommendations (Illustrative Scenarios)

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
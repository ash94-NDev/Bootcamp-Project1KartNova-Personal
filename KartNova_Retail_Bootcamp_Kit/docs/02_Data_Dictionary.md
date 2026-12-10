# 02 · Data Dictionary

> **Observed** columns are for you to fill in on Day 1 (what you actually see in the raw data).
> The **clean type** column tells you what the cleaned field must become in MySQL.

## A. Orders – `raw_data/orders/<region>/` (48 files, one row = one order line)

North, West and East use the standard header below. **South** uses different names and a different column order (mapping in the last column).

| Standard column | Meaning | Clean type | Observed issues (fill in) | South header |
|---|---|---|---|---|
| order_id | Order number, e.g. `KNS250400057` (KN + region letter + yymm + sequence) | VARCHAR(15) | Repeated header/footer/summary records and cross-file order-line repeats; case and whitespace variants also occur (e.g. `knw250600022`, ` KNW250800219`) | Order No |
| line_no | Line within the order (1–4) | TINYINT | Repeated header values occur; together with `order_id`, the key repeats across monthly files when later status updates are exported | Line |
| order_date | Date the order was placed | DATE | Mixed DMY, ISO and month-name formats; Pune store `W-PUN-02` includes US-formatted dates such as `10/14/2025` (47 slash-formatted rows in the checked file/store) | Order Dt |
| customer_id | CRM ID `C00001`…; blank = guest checkout | VARCHAR(6) NULL | Blank values can be guest checkouts; test ID `TEST001` and case/whitespace variants were observed. Orphan count remains provisional pending normalized matching | Cust ID |
| store_code | Store or online fulfilment centre, e.g. `S-BLR-01`, `S-ONL-00` | VARCHAR(10) | QA test orders use `QA-TEST`; exclude these from business sales but retain for audit | Store |
| channel | Website / App / Store | VARCHAR(10) | Case and alias variants occur, including `APP`/`app`/`Mobile App`, `WEB`/`web`/`Web Site`, and `store`/`In-Store`/`POS` | Sales Channel |
| sku | Product code `KN-XX-0000` | VARCHAR(10) | 735 nonblank rows were observed without hyphens (e.g. `KNFA0024`) | Item Code |
| product_name | Name as typed in the order system (use the catalogue name) | — | Repeated header rows and West summary rows with `product_name = TOTAL` occur | Item Desc |
| quantity | Units | INT | Strip `pcs`; store blank as 0 with `MISSING_QUANTITY`; preserve and flag negative/zero values; flag values above 100 as bulk for review | Qty |
| unit_price | Price per unit before discount (₹, incl. GST) | DECIMAL(10,2) NULL | Strip currency symbols and thousands separators; blank source prices become NULL with `MISSING_UNIT_PRICE`; do not impute from MRP | Rate (Rs) |
| discount | Line discount percentage | DECIMAL(5,2) NULL (0–100 when present) | Strip `%`; multiply fractions below 1 by 100; blank becomes 0 with `MISSING_DISCOUNT`; values above 100 become NULL with `DISCOUNT_OVER_100` | Disc % |
| shipping_fee | **Order-level** delivery charge (₹) | DECIMAL(8,2) | Strip currency formatting; map `Free` and blank to 0; store the charge on line 1 only because South repeats it on every line | Ship Charges |
| payment_mode | UPI, Credit Card, Debit Card, COD, Net Banking, Wallet, EMI, Cash | VARCHAR(15) | Map aliases such as `C.O.D`, `CC`, `DC`, `NetBanking`, `E-Wallet`, `Card EMI`, and `No Cost EMI` to the canonical list | Payment |
| order_status | Delivered, Shipped, Pending, Cancelled, Returned, RTO | VARCHAR(10) | Map spelling variants and `In Transit`, `Processing`, `Return`, and `Returned to Origin`; latest monthly version is authoritative | Status |
| delivery_date | Date delivered (blank if not delivered) | DATE NULL | Blank is expected when an order is not delivered; no separate anomaly confirmed in the current profiling notes | Delivered On |
| ship_pincode | 6-digit delivery PIN code (blank for store sales) | CHAR(6) NULL | Blank is expected for store sales; no separate anomaly confirmed in the current profiling notes | PIN |

## B. Customers – `raw_data/customers/`

**Master** (`crm_customer_master_2026-01-02.xlsx`, sheet `CRM_Export`, header on row 4) and **delta** (`delta/crm_delta_2026Q1.csv`).

| Master column | Delta column | Meaning | Clean type |
|---|---|---|---|
| Customer ID | cust_id | `C00001`… | VARCHAR(6) PK |
| Customer Name | name | Full name | VARCHAR(80) |
| Gender | gender | M / F / Other / Unknown | VARCHAR(10) |
| Date of Birth | dob | | DATE NULL |
| Email | email | | VARCHAR(100) NULL |
| Mobile | phone | 10-digit Indian mobile | CHAR(10) NULL |
| City | city | Canonical city name | VARCHAR(40) |
| State | state | Full state name | VARCHAR(40) |
| Signup Date | signup_dt | | DATE |
| Loyalty Tier | tier | Platinum / Gold / Silver / None | VARCHAR(10) |
| Marketing Opt-In | opt_in | Yes / No | TINYINT(1) |
| — | last_modified | When the delta record was created | DATE |

## C. Products – `raw_data/products/product_catalogue_FY2025-26.xlsx` (sheet `Catalogue`, header on row 4)

| Column | Meaning | Clean type |
|---|---|---|
| SKU | `KN-<category code>-0000` | VARCHAR(10) PK |
| Product Name | | VARCHAR(80) |
| Category / Sub-Category | 8 categories, 40 sub-categories | VARCHAR(30) |
| Brand | | VARCHAR(30) NULL |
| MRP | Maximum retail price (₹) | DECIMAL(10,2) |
| Cost Price | Landed cost to KartNova (₹) | DECIMAL(10,2) |
| Launch Date | First sellable date | DATE |
| Status | Active / Discontinued | VARCHAR(12) |
| Last Updated | Date of this catalogue row | DATE |

## D. Returns – `raw_data/returns/returns_log_FY2025-26.txt` (pipe-delimited)

| Column | Meaning | Clean type |
|---|---|---|
| return_id | `RT000001`… | VARCHAR(8) PK |
| order_ref | Order number (match to `order_id`) | VARCHAR(15) |
| sku | Returned product | VARCHAR(10) |
| return_date | Date received at warehouse | DATE NULL; flag missing/invalid |
| return_reason | Free text → map to 6 standard reasons | VARCHAR(30) |
| refund_amt | Refund paid (₹) | DECIMAL(10,2) NULL; flag missing/invalid |
| item_condition | Resaleable / Opened / Damaged | VARCHAR(12) NULL |
| processed_by | Warehouse code (WH-DEL, WH-BLR, WH-KOL, WH-MUM) | VARCHAR(6) NULL |

Standard return reasons: *Damaged in transit, Wrong item delivered, Size/fit issue, Quality not as expected, Changed mind, Late delivery.*

## E. Reference – `raw_data/reference/`

**stores_master.csv**: store_code, store_name, city, state, region, store_type (Flagship / Express / Online FC), opened_on.

**regional_sales_targets_FY2025-26.xlsx** (sheet `Targets`, header on row 4): one row per region, **one column per month (Apr-25 … Mar-26)**,
values in **₹ lakh**. Must be unpivoted to `region, month_start, target_inr`.

## F. Things to look for (non-exhaustive)
Title/footer rows · repeated headers · blank rows · exact and cross-file duplicates · mixed date formats · numbers stored as text with
symbols · inconsistent spellings and case · leading/trailing spaces · invalid or impossible values · orphan keys · test records ·
unit mismatches. **There are more than 25 distinct issue types. Find them, log them, fix them.**

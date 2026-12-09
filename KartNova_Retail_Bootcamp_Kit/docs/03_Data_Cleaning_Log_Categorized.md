# 03 · Data Cleaning Log — Data Quality and Business Rules

Schema reference: [02_Data_Dictionary.md](02_Data_Dictionary.md)

Log **every** issue the moment you find it. Give it an ID (`DQ-` for a data-quality issue or `BR-` for a business rule) and reference that ID in your SQL / Power Query comments.

## A. Data quality findings

| ID | Source / file | Column | Issue (with a real example) | Rows affected | Rule / decision | Tool | Verified by |
|---|---|---|---|---|---|---|---|
| DQ-01 | orders/north (all) | — | Footer rows such as `--- End of export: 928 rows ---` | 12 | Remove rows whose `order_id` starts with `---` | MySQL / Power Query | Count before/after = −12 |
| DQ-02 | orders/east/west/south | — | Repeated header rows occur within export files | East 1, South 3, West 2 | Remove rows whose header-text values equal the source header names | MySQL / Power Query | Repeated-header counts verified by region |
| DQ-03 | orders/south (all) | — | Header names and column order differ from the standard order | 12 files | Map South headers by name, not position | Power Query / MySQL | All 12 South files mapped successfully |
| DQ-04 | orders/east (all) | — | East files use semicolon delimiters | 12 files | Parse East files with `delimiter=';'` | Power Query / MySQL | All 12 East files parsed |
| DQ-05 | orders/all | order_id, line_no | Exact duplicate rerun rows | East 36 extra, North 61 extra, South 90 extra, West 70 extra | Remove exact duplicates after logging, retaining one copy | MySQL / Power Query | Count exact duplicate extra rows by region |
| DQ-06 | orders/all | order_id, line_no | Multiple rows share one order-line key because later files contain status updates | East 549 keys, North 687 keys, South 828 keys, West 763 keys | Keep the latest status update based on file chronology | MySQL / Power Query | Unique key count checked before and after |
| DQ-07 | orders/all | order_id | Lowercase or prefixed order references do not match the standard ID format | 73 lowercase IDs and 138 `ORD#` references in returns | Trim, remove `ORD#`, uppercase and validate `^KN[ENSEW][0-9]{9}$` | MySQL / Power Query | Clean order and return references match the pattern |
| DQ-08 | orders/all | customer_id | Lowercase IDs such as `c00038` occur in orders | All four regions | Trim and uppercase; match the Data Dictionary format `C + 5 digits` | MySQL / Power Query | IDs are uppercase or `NULL` |
| DQ-09 | orders/all | store_code | Store codes contain trailing spaces; `QA-TEST` is present | East 26, North 79, South 93, West 80 trailing-space values | Trim store codes; exclude `QA-TEST` from the business fact tables | MySQL / Power Query | Real store count is 16 |
| DQ-10 | orders/all | channel | Aliases and case differences include `APP`, `app`, `Mobile App`, `web`, `WEB`, `Web Site`, `store`, `In-Store`, `POS` and trailing spaces | All 48 files | Trim and map to `Website`, `App` or `Store` | MySQL / Power Query | Clean channel has three values |
| DQ-11 | orders/all | payment_mode | Aliases include `C.O.D`, `Cash on Delivery`, `CC`, `DC`, `NetBanking` and inconsistent case | All regional exports | Trim and map to approved payment categories: UPI, Credit Card, Debit Card, COD, Net Banking, Wallet, EMI or Cash | MySQL / Power Query | Reconcile payment totals after alias mapping |
| DQ-12 | orders/all | order_status | Spelling/case variants include `Canceled`, `CANCELLED`, `Delivered `, `delivered`, `Return`, `returned` and `Returned to Origin` | All regional exports | Map to `Delivered`, `Shipped`, `Pending`, `Cancelled`, `Returned` or `RTO` | MySQL / Power Query | Clean status matches approved values |
| DQ-13 | orders/north/south/east/west | order_date, delivery_date | Mixed ISO, `DD/MM/YYYY`, `DD-MM-YYYY`, `DD-MMM-YY`, short-year and blank date formats | Thousands of date values | Parse by source-specific rule and convert to `DATE (YYYY-MM-DD)` | MySQL / Power Query | Date format and fiscal-year boundaries verified |
| DQ-14 | orders/all | quantity | Text quantities (`1 pcs`), decimal quantities (`1.0`), zero, negatives and extreme values | East 70, North 93, South 147, West 102 abnormal/non-integer values | Parse integers; flag or reject zero, negative and implausible values | MySQL / Power Query | Clean quantity is a valid integer or flagged |
| DQ-15 | orders/east/north/west | unit_price | Mixed integer, decimal, rupee-symbol and thousands-separator formats | East 138 `₹` values, North 224, West 233 | Strip `₹`/`Rs.`, commas and whitespace; cast to `DECIMAL(10,2)` | MySQL / Power Query | All clean unit prices are numeric |
| DQ-16 | orders/south (all) | unit_price | South quoted thousands separators, for example `"3,349.00"` | 4,498 | Parse quoted comma values before removing separators; cast to `DECIMAL(10,2)` | Power Query / MySQL | South unit prices reconcile numerically |
| DQ-17 | orders/all | discount | Mixed `10`, `10%`, `0.1`, `0.10`, `0.05`, `0.0` and blanks | North 639, East 398, West 771 blanks | Normalize to percentage points in `DECIMAL(5,2)`; blank remains for review | MySQL / Power Query | Values fall from 0–100 or are flagged |
| DQ-18 | orders/north/west | discount | Invalid discounts above 100 percent, including `110%` | North 4, West 5 | Flag values above 100; do not silently correct | MySQL | Count values above 100 |
| DQ-19 | orders/all | shipping_fee | Mixed `0`, `0.00`, `49`, `49.00`, `₹49`, `Free` and blank values | South 1,578 blanks; East/North/West contain text/currency variants | Strip currency formatting; map `Free` to `0.00`; document the blank rule | MySQL / Power Query | Shipping values are numeric or flagged |
| DQ-20 | orders/all | ship_pincode | Blank or invalid-length PIN codes | East 120, North 192, South 255, West 208 non-six-digit values | Store as `CHAR(6)` or `NULL`; validate online PIN codes | MySQL / Power Query | Invalid PIN values are flagged |
| DQ-21 | customers/master | — | Title and metadata in rows 1–2, blank separator in row 3 | Rows 1–3 | Use row 4 (`CRM_Export` header) and ignore rows 1–3 | Excel / Power Query | Header found at row 4 |
| DQ-22 | customers/master | — | Four fully blank customer records | 4 | Remove fully blank rows and log removed count | Excel / Power Query | Blank-row count reconciled |
| DQ-23 | customers/master | Customer ID | 38 Customer IDs occur twice | 38 IDs / 76 affected rows | Deduplicate by Customer ID using the approved master/delta merge rule | Excel / MySQL | Customer control total = 7,150 |
| DQ-24 | customers/master/delta | — | Master/delta use different column names for equivalent fields | 2 schemas | Map `Customer ID`/`cust_id`, `Customer Name`/`name`, and the remaining dictionary pairs | Power Query / MySQL | One clean `dim_customer` schema |
| DQ-25 | customers/master/delta | Email | Blank values, whitespace, missing `@`/`.` and placeholder `na` | Master 197 blanks/36 malformed unique values; delta 37 blanks/3 malformed unique values | Trim/lowercase; replace placeholders with `NULL`; flag malformed patterns | Power Query / MySQL | Email values validated or flagged |
| DQ-26 | customers/master/delta | Mobile/phone | Mixed `+91`, spaces, hyphens and leading zero formats | Master 54 invalid raw formats; delta 10 invalid raw formats | Remove formatting; strip valid India prefixes; require exactly 10 digits; store as `CHAR(10)` | Power Query / MySQL | Phone values are 10 digits or `NULL` |
| DQ-27 | customers/master/delta | Gender | `M`, `Male`, `MALE`, `F`, `Female`, `O`, `U`, `Prefer not to say` and blanks | Master 371 blanks; delta 46 blanks | Map to `M`, `F`, `Other` or `Unknown` | Power Query / MySQL | Only approved gender values remain |
| DQ-28 | customers/master/delta | Loyalty Tier | `Plat.`, `PLATINUM`, `gold `, `Bronze`, `-` and blanks | Master 1,251 blanks; delta 173 blanks | Map variants to Platinum/Gold/Silver/None; investigate `Bronze` | Power Query / MySQL | Approved tiers remain or Bronze is flagged |
| DQ-29 | customers/master/delta | Marketing Opt-In | Mixed `Y/N`, `Yes/No`, `TRUE/FALSE`, `1/0` and blanks | Master 122 blanks; delta 15 blanks | Map positive/negative variants to `1/0`; do not assume consent for blanks | Power Query / MySQL | Field is `TINYINT(1)` or `NULL` |
| DQ-30 | customers/master/delta | Date of Birth, Signup Date | Mixed ISO, slash, hyphen and text-month dates; two-digit years | Master 195 DOB blanks; delta 29 DOB blanks | Parse with explicit century/date rules and convert to `DATE` | Power Query / MySQL | Plausible, valid dates remain |
| DQ-31 | customers/master/delta | City, State | Aliases and abbreviations such as `Bombay/Mumbai`, `KA/Karnataka` and mixed case | 40 city variants and 34 state variants | Trim and apply canonical city/state mappings | Power Query / MySQL | Geography values reconcile to canonical mappings |
| DQ-32 | customers/master/delta | Name | Mixed case, double spaces and comma-separated names | 4 master blank names | Trim/collapse whitespace and validate name length up to 80 characters | Power Query / MySQL | Clean names meet the dictionary length |
| DQ-33 | products/catalogue | — | Workbook title and metadata precede the product header | Rows 1–3 | Use row 4 as header and ignore rows 1–3 | Excel / Power Query | Header found at row 4 |
| DQ-34 | products/catalogue | SKU | Nine lowercase SKUs and five trailing-space SKUs | 14 invalid normalized IDs | Trim/uppercase and validate `^KN-[A-Z]{2}-[0-9]{4}$` | Excel / Power Query | All clean SKUs match the pattern |
| DQ-35 | products/catalogue | SKU | Twelve SKUs have duplicate revision rows | 12 SKUs / 24 affected rows | Keep the latest `Last Updated` row in `dim_product`; retain revision history in staging | MySQL / Excel | Unique clean products = 240 |
| DQ-36 | products/catalogue | Category, Sub-Category | Case, trailing-space and `&`/`and` category inconsistencies; sub-category case variants | 21 category variants; 40 sub-categories | Trim and map to the dictionary categories and sub-categories | Power Query / MySQL | Eight categories and 40 sub-categories remain |
| DQ-37 | products/catalogue | Brand | Six missing brand values | 6 | Preserve as `NULL`; infer only through an approved mapping | Excel / Power Query | Missing brand count documented |
| DQ-38 | products/catalogue | MRP, Cost Price | Mixed integer, decimal, rupee-symbol and thousands-separator formats | MRP 76 rupee-symbol values | Strip currency/separators and cast to `DECIMAL(10,2)` | Excel / Power Query | Price fields are numeric |
| DQ-39 | products/catalogue | Cost Price, MRP | Three missing cost prices and two rows where cost >= MRP | 3 missing; 2 invalid | Preserve missing cost as `NULL`; flag cost >= MRP | Excel / MySQL | Price anomalies documented |
| DQ-40 | products/catalogue | Launch Date, Last Updated | Excel serial dates and `DD-MM-YYYY` display values | Launch 126 numeric serials; Last Updated 252 numeric serials | Convert workbook dates to `DATE` | Excel / Power Query | Valid launch and updated dates remain |
| DQ-41 | products/catalogue | Status | `DISC` and lowercase `discontinued` instead of approved status | 11 non-active rows | Map to `Active` or `Discontinued` | Excel / Power Query | Only approved status values remain |
| DQ-42 | returns (all) | — | Three blank pipe-delimited lines | 3 | Skip blank lines and log removed count | Power Query / MySQL | 1,423 parsed rows reconcile |
| DQ-43 | returns (all) | return_id | 25 duplicate IDs | 27 extra duplicate appearances | Compare full rows and remove exact duplicates only | MySQL / Power Query | Final return total = 1,383 after duplicate/orphan removal |
| DQ-44 | returns (all) | order_ref | 138 `ORD#` prefixes and 73 lowercase references | 211 | Remove `ORD#`, trim/uppercase and match to `order_id` | MySQL / Power Query | Clean references match order IDs |
| DQ-45 | returns (all) | sku | Missing hyphens, lowercase values and trailing spaces | 64 | Trim/uppercase and validate `^KN-[A-Z]{2}-[0-9]{4}$` | MySQL / Power Query | Returned SKUs reconcile to catalogue |
| DQ-46 | returns (all) | return_reason | 25 free-text variants instead of six standard reasons | 1,423 | Trim/lowercase and map to the six dictionary reasons | MySQL / Power Query | Only six approved reasons remain |
| DQ-47 | returns (all) | refund_amt | Mixed integer, decimal, `₹` and thousands-separator formats | 1,423 | Strip `₹` and commas; cast to `DECIMAL(10,2)` | MySQL / Power Query | Refund total within ±1% control total |
| DQ-48 | returns (all) | item_condition | `DAMAGED`, `Opened` and `Resaleable` | 347 damaged rows | Trim/case-normalize to `Damaged`, `Opened` or `Resaleable` | MySQL / Power Query | Values match the dictionary |
| DQ-49 | returns (all) | processed_by | Warehouse codes are otherwise limited to four approved codes | 1,423 | Trim and validate `WH-DEL`, `WH-BLR`, `WH-KOL`, `WH-MUM` | MySQL / Power Query | Warehouse codes match the dictionary |
| DQ-50 | returns (all) | return_date | Mixed ISO, `DD/MM/YYYY` and `DD-MMM-YYYY` formats | 1,423 | Parse explicitly and convert to `DATE (YYYY-MM-DD)` | MySQL / Power Query | Dates are valid and in FY 2025-26 |

## B. Business-rule findings

| ID | Source / file | Column | Issue / decision (with a real example) | Rows affected | Rule / decision | Tool | Verified by |
|---|---|---|---|---|---|---|---|
| BR-01 | orders/all | customer_id | Blank IDs are guest checkouts and must not be treated as orphan customers | 205+ in North; total varies by region | Preserve blanks as `NULL`; exclude guest rows from customer-level loyalty analysis | MySQL | Guest-count reconciliation |
| BR-02 | orders/all | shipping_fee | Shipping is order-level and is excluded from net-sales revenue | Order-level field repeated across lines | Count or sum shipping once per order; exclude shipping from net sales | MySQL / Power Query | Order-level control check |
| BR-03 | orders/all | shipping_fee | Blank and `Free` shipping values require a final interpretation | East/North/South/West | Define and consistently apply `Free`/blank = ₹0.00 unless a later source rule says otherwise | MySQL / Power Query | Shipping total documented |
| BR-04 | orders/all | discount | `0.1` and `10` may both mean 10 percent | North/East/West/South | Decimal fractions < 1 must multiply by 100; whole numbers remain percentage points | MySQL / Power Query | Sample 10% lines reconciled |
| BR-05 | orders/all | quantity, order_status | Cancelled, RTO and negative/zero quantities must not inflate sales | Regional order exports | Exclude cancelled and RTO lines from net sales; flag invalid quantity lines | MySQL | Sales exclusions reconciled |
| BR-06 | returns (all) | order_ref, sku | Returns are the source of truth, even if order status is not `Returned` | 1,423 source rows | Reconcile returns against orders and SKUs; use the returns log for refund values | MySQL | Return/orphan reconciliation |
| BR-07 | returns (all) | order_status | A return may exist even when the order status does not say `Returned` | Confirmed source rule | Do not overwrite the returns log from order status | MySQL | Order/return source comparison |
| BR-08 | orders/all | order_status, delivery_date | Pending/Shipped/In Transit are not completed deliveries | Status-based line count | Keep as non-delivered for delivery and RTO calculations unless later status updates show completion | MySQL | Delivery status control |
| BR-09 | customers/master/delta | last_modified | Delta records supersede master records for changes after 02-Jan-2026 | 880 delta records | Load master first, then apply delta; for matching IDs use latest `last_modified` | MySQL / Power Query | Final customer count = 7,150 |
| BR-10 | customers/master/delta | Loyalty Tier | Only Platinum, Gold, Silver and None are approved clean tiers | Master/delta | Map Bronze or unknown source values to an agreed tier or flag; keep None for no tier | MySQL / Power Query | Tier distribution reconciled |
| BR-11 | customers/master/delta | Marketing Opt-In | Blank opt-in must not imply consent or opt-out | Master 122; delta 15 blanks | Preserve blank as `NULL` or an approved unknown state; do not default to 1 | MySQL / Power Query | Opt-in control checked |
| BR-12 | products/catalogue | SKU, Last Updated | Repeated SKUs represent price revisions, not necessarily duplicates | 12 SKUs / 24 rows | Keep latest `Last Updated` for current dimension; preserve revision history if needed | MySQL / Excel | 240 unique products |
| BR-13 | products/catalogue | Cost Price | A missing or anomalous cost must not create a negative or misleading margin | 3 missing; 2 invalid | Keep missing cost as `NULL`; exclude/flag negative-margin records from gross-margin reporting | MySQL | Margin control and anomaly count |
| BR-14 | products/catalogue | Status | Discontinued products may remain in historical sales | 11 non-active rows | Keep historical rows in the dimension; use `Status` to identify current availability | MySQL | Historical sales remain linked |
| BR-15 | returns (all) | refund_amt | Refunds are subtracted from net sales after discounts | 1,423 return rows | Sum refunds by processed return and subtract them from net sales; shipping is excluded | MySQL | Refund control within ±1% |
| BR-16 | returns (all) | return_reason | Only six standard reasons are permitted in reporting | 25 raw variants | Map free text to one of the six dictionary reasons | MySQL / Power Query | Only six report categories |
| BR-17 | returns (all) | item_condition | Resaleable, Opened and Damaged are inventory/business classifications | 1,423 return rows | Preserve item condition as a separate KPI dimension | MySQL | Condition totals reconcile |

### Decision principles (agree these as a team on Day 1)
1. **Never delete silently** — if a row is removed, the rule and count are logged here.
2. **Prefer flagging to deleting** — suspicious-but-possible values should receive a `dq_flag`.
3. **Fix at the earliest layer** — types and spellings in staging, business rules in clean tables.
4. **One rule, one place** — do not implement the same rule differently in Excel and SQL.

### Summary (fill in on Day 2)
| Table | Raw rows | Rows removed | Clean rows | Control total met? |
|---|---|---|---|---|
| fact_order_line | | | | 24,175 |
| dim_customer | | | | 7,150 IDs |
| dim_product | | | | 240 |
| dim_store | | | | 16 |
| fact_return | | | | 1,383 |

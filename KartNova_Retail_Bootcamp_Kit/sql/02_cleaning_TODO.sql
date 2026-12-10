/* ============================================================================
   KartNova Retail Analytics  |  02_cleaning_TODO.sql
   ----------------------------------------------------------------------------
   Builds the CLEAN star schema from the staging tables.

     Section A  helper function fn_parse_date ............ GIVEN (study it)
     Section B  clean tables (target schema) ............. GIVEN
     Section C  map_city_alias + dim_store ............... WORKED EXAMPLE
     Section D  dim_date ................................. WORKED EXAMPLE
     Section E  dim_product .............................. implemented
     Section F  dim_customer ............................. implemented
     Section G  fact_order_line .......................... implemented
     Section H  fact_return .............................. implemented
     Section I  fact_target (unpivot) .................... implemented

   Rules: reference a cleaning-log ID in a comment for every rule (-- DQ-07 ...),
   never touch raw_data/. This script drops/recreates clean tables in Section B;
   do not rerun it wholesale after building facts. Re-run only the section needed.
   Tip: the default collation is case-INsensitive, so SELECT DISTINCT hides
   'CHENNAI' vs 'Chennai'. To see every raw variant use:
        SELECT DISTINCT city COLLATE utf8mb4_bin FROM stg_customers_master;
   ========================================================================== */

USE kartnova;

/* ---------------------------------------------------------------------------
   A. HELPER: fn_parse_date(text, us_format)
   Recognises every date layout found in the raw files and returns a DATE.
   p_us_format = TRUE  -> treat nn/nn/nnnn as MM/DD/YYYY (you decide when!)
   If CREATE FUNCTION fails with error 1418, run once as admin:
        SET GLOBAL log_bin_trust_function_creators = 1;
   --------------------------------------------------------------------------- */
DROP FUNCTION IF EXISTS fn_parse_date;
DELIMITER $$
CREATE FUNCTION fn_parse_date(p_txt VARCHAR(30), p_us_format BOOLEAN)
RETURNS DATE
DETERMINISTIC NO SQL
BEGIN
  DECLARE t VARCHAR(30) DEFAULT TRIM(p_txt);
  IF t IS NULL OR t = '' THEN RETURN NULL; END IF;
  IF t REGEXP '^[0-9]{5}$' THEN                                   -- Excel serial number, e.g. 45762
    RETURN DATE_ADD('1899-12-30', INTERVAL CAST(t AS UNSIGNED) DAY);
  END IF;
  IF t REGEXP '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN RETURN STR_TO_DATE(t, '%Y-%m-%d'); END IF;   -- 2025-10-31
  IF t REGEXP '^[0-9]{2}-[A-Za-z]{3}-[0-9]{4}$' THEN RETURN STR_TO_DATE(t, '%d-%b-%Y'); END IF; -- 31-Oct-2025
  IF t REGEXP '^[0-9]{2}-[A-Za-z]{3}-[0-9]{2}$' THEN RETURN STR_TO_DATE(t, '%d-%b-%y'); END IF; -- 31-Oct-25
  IF t REGEXP '^[0-9]{1,2}/[0-9]{1,2}/[0-9]{2}$' THEN RETURN STR_TO_DATE(t, '%e/%c/%y'); END IF; -- 31/10/25  (watch the century!)
  IF t REGEXP '^[0-9]{2}-[0-9]{2}-[0-9]{4}$' THEN RETURN STR_TO_DATE(t, '%d-%m-%Y'); END IF;     -- 31-10-2025
  IF t REGEXP '^[0-9]{1,2}/[0-9]{1,2}/[0-9]{4}$' THEN                                           -- 31/10/2025 or 10/31/2025
    RETURN IF(p_us_format, STR_TO_DATE(t, '%c/%e/%Y'), STR_TO_DATE(t, '%e/%c/%Y'));
  END IF;
  RETURN NULL;                                                     -- unknown layout: investigate!
END$$
DELIMITER ;

-- Quick self-test (expect 2025-10-31 on every row):
SELECT fn_parse_date('45961', FALSE) AS serial, fn_parse_date('2025-10-31', FALSE) AS iso,
       fn_parse_date('31-Oct-25', FALSE) AS dmon, fn_parse_date('31-10-2025', FALSE) AS dmy_dash,
       fn_parse_date('31/10/2025', FALSE) AS dmy, fn_parse_date('10/31/2025', TRUE) AS us;

SELECT fn_parse_date('7/31/2024', TRUE) AS unpadded_us_date;  -- expect 2024-07-31

/* ---------------------------------------------------------------------------
   B. CLEAN TABLES (target schema). No foreign keys yet: you will FIND orphans
      first (03_validation_checks.sql) and decide what to do with them.
   --------------------------------------------------------------------------- */
DROP TABLE IF EXISTS fact_target, fact_return, fact_order_line, dim_customer, dim_product, dim_store, dim_date, map_city_alias;

CREATE TABLE map_city_alias (
  alias   VARCHAR(40) PRIMARY KEY,     -- any spelling seen in the raw data (compared case-insensitively)
  city    VARCHAR(40) NOT NULL,        -- canonical city name
  region  VARCHAR(10) NOT NULL         -- sales region of that city
);

CREATE TABLE dim_store (
  store_code  VARCHAR(10) PRIMARY KEY,
  store_name  VARCHAR(60) NOT NULL,
  city        VARCHAR(40) NOT NULL,
  state       VARCHAR(40) NOT NULL,
  region      VARCHAR(10) NOT NULL,
  store_type  VARCHAR(12) NOT NULL,
  opened_on   DATE
);

CREATE TABLE dim_date (
  date_key        DATE PRIMARY KEY,
  year            SMALLINT NOT NULL,
  month           TINYINT NOT NULL,
  month_name      CHAR(3) NOT NULL,
  month_start     DATE NOT NULL,
  fiscal_year     CHAR(7) NOT NULL,
  fiscal_quarter  CHAR(2) NOT NULL,
  fiscal_month    TINYINT NOT NULL,       -- April = 1 ... March = 12
  week_day        CHAR(3) NOT NULL,
  is_weekend      TINYINT(1) NOT NULL
);

CREATE TABLE dim_product (
  sku           VARCHAR(10) PRIMARY KEY,
  product_name  VARCHAR(80) NOT NULL,
  category      VARCHAR(30) NOT NULL,
  sub_category  VARCHAR(30) NOT NULL,
  brand         VARCHAR(30),
  mrp           DECIMAL(10,2),
  cost_price    DECIMAL(10,2),
  launch_date   DATE,
  status        VARCHAR(12),
  last_updated  DATE,
  dq_flag       VARCHAR(100)
);

CREATE TABLE dim_customer (
  customer_id         VARCHAR(6) PRIMARY KEY,
  full_name           VARCHAR(80),
  gender              VARCHAR(10),
  dob                 DATE,
  email               VARCHAR(100),
  mobile              CHAR(10),
  city                VARCHAR(40),
  state               VARCHAR(40),
  region              VARCHAR(10),
  signup_date         DATE,
  loyalty_tier        VARCHAR(10),
  marketing_opt_in    TINYINT(1),
  master_customer_id  VARCHAR(6),      -- same as customer_id, or the surviving ID for a duplicate registration
  source              VARCHAR(6),      -- 'master' or 'delta'
  dq_flag             VARCHAR(100)
);

CREATE TABLE fact_order_line (
  order_id       VARCHAR(15) NOT NULL,
  line_no        TINYINT NOT NULL,
  order_date     DATE NOT NULL,
  customer_id    VARCHAR(6) NULL,        -- NULL = guest checkout
  store_code     VARCHAR(10) NOT NULL,
  region         VARCHAR(10) NOT NULL,
  channel        VARCHAR(10) NOT NULL,
  sku            VARCHAR(10) NOT NULL,
  quantity       INT NOT NULL,
  unit_price     DECIMAL(10,2) NULL,      -- NULL for flagged missing/unparseable source prices
  discount_pct   DECIMAL(5,2) NULL,       -- NULL for flagged invalid discounts
  gross_amount   DECIMAL(12,2) NULL,      -- NULL when unit_price is unavailable
  net_amount     DECIMAL(12,2) NULL,      -- NULL when discount_pct is invalid
  cost_amount    DECIMAL(12,2),          -- quantity * cost_price
  shipping_fee   DECIMAL(8,2) NOT NULL DEFAULT 0,  -- order-level: only on line 1
  payment_mode   VARCHAR(15) NOT NULL,
  order_status   VARCHAR(10) NOT NULL,
  delivery_date  DATE NULL,
  ship_pincode   CHAR(6) NULL,
  source_file    VARCHAR(60),
  dq_flag        VARCHAR(200),
  PRIMARY KEY (order_id, line_no)
);

CREATE TABLE fact_return (
  return_id       VARCHAR(8) PRIMARY KEY,
  order_id        VARCHAR(15) NOT NULL,
  sku             VARCHAR(10) NOT NULL,
  return_date     DATE,
  return_reason   VARCHAR(30) NOT NULL,   -- one of the 6 standard reasons
  refund_amount   DECIMAL(10,2),
  item_condition  VARCHAR(12),
  warehouse       VARCHAR(6),
  dq_flag         VARCHAR(255)
);

CREATE TABLE fact_target (
  region       VARCHAR(10) NOT NULL,
  month_start  DATE NOT NULL,
  target_lakh  DECIMAL(10,2) NOT NULL,
  target_inr   DECIMAL(14,2) NOT NULL,
  PRIMARY KEY (region, month_start)
);

/* ---------------------------------------------------------------------------
   C. WORKED EXAMPLE: city alias map + dim_store
   Pattern to copy: TRIM / UPPER for codes, a mapping table for spellings,
   CASE for small code lists, fn_parse_date for dates, WHERE to drop test rows.
   --------------------------------------------------------------------------- */
INSERT INTO map_city_alias (alias, city, region) VALUES
  -- canonical names map to themselves (matching is case-insensitive, so 'CHENNAI' also hits 'Chennai')
  ('New Delhi','New Delhi','North'), ('Gurugram','Gurugram','North'), ('Noida','Noida','North'),
  ('Chandigarh','Chandigarh','North'), ('Jaipur','Jaipur','North'), ('Lucknow','Lucknow','North'),
  ('Bengaluru','Bengaluru','South'), ('Chennai','Chennai','South'), ('Hyderabad','Hyderabad','South'),
  ('Kochi','Kochi','South'), ('Coimbatore','Coimbatore','South'), ('Mysuru','Mysuru','South'),
  ('Kolkata','Kolkata','East'), ('Bhubaneswar','Bhubaneswar','East'), ('Patna','Patna','East'),
  ('Guwahati','Guwahati','East'), ('Ranchi','Ranchi','East'),
  ('Mumbai','Mumbai','West'), ('Pune','Pune','West'), ('Ahmedabad','Ahmedabad','West'),
  ('Surat','Surat','West'), ('Nagpur','Nagpur','West'), ('Indore','Indore','West'),
  -- aliases found in stores_master.csv
  ('N. Delhi','New Delhi','North'), ('Bangalore','Bengaluru','South'), ('Calcutta','Kolkata','East'),
  ('BBSR','Bhubaneswar','East'), ('Amdavad','Ahmedabad','West');

-- DQ-18: remaining customer-city aliases; Delhi is standardized to New Delhi.
INSERT INTO map_city_alias (alias, city, region) VALUES
  ('BLR','Bengaluru','South'), ('Bombay','Mumbai','West'), ('Cochin','Kochi','South'),
  ('Delhi','New Delhi','North'), ('Gauhati','Guwahati','East'), ('Gurgaon','Gurugram','North'),
  ('Hyd','Hyderabad','South'), ('Kovai','Coimbatore','South'), ('Lko','Lucknow','North'),
  ('Madras','Chennai','South'), ('Mysore','Mysuru','South'), ('Poona','Pune','West');

INSERT INTO dim_store (store_code, store_name, city, state, region, store_type, opened_on)
SELECT
  UPPER(TRIM(s.store_code))                       AS store_code,   -- DQ-??: 'W-PUN-02 ' has a trailing space
  TRIM(s.store_name)                              AS store_name,
  COALESCE(m.city, TRIM(s.city))                  AS city,         -- DQ-??: city aliases / upper case
  TRIM(s.state)                                   AS state,
  CASE UPPER(LEFT(TRIM(s.region), 1))                              -- DQ-??: 'N', 'north', 'North'
       WHEN 'N' THEN 'North' WHEN 'S' THEN 'South'
       WHEN 'E' THEN 'East'  WHEN 'W' THEN 'West' END AS region,
  TRIM(s.store_type)                              AS store_type,
  fn_parse_date(s.opened_on, FALSE)               AS opened_on     -- DQ-??: mixed ISO and dd/mm/yyyy
FROM stg_stores AS s
LEFT JOIN map_city_alias AS m
       ON m.alias = TRIM(s.city)
WHERE UPPER(TRIM(s.store_code)) <> 'QA-TEST';                      -- DQ-??: QA test store

SELECT * FROM dim_store ORDER BY region, store_code;               -- expect 16 rows, no NULLs

/* ---------------------------------------------------------------------------
   D. WORKED EXAMPLE: dim_date with a recursive CTE (Indian fiscal year)
   --------------------------------------------------------------------------- */
INSERT INTO dim_date
WITH RECURSIVE d AS (
  SELECT DATE('2025-04-01') AS dt
  UNION ALL
  SELECT dt + INTERVAL 1 DAY FROM d WHERE dt < '2026-03-31'
)
SELECT
  dt,
  YEAR(dt),
  MONTH(dt),
  DATE_FORMAT(dt, '%b'),
  DATE_FORMAT(dt, '%Y-%m-01'),
  'FY25-26',
  CONCAT('Q', FLOOR(MOD(MONTH(dt) + 8, 12) / 3) + 1),     -- Apr-Jun = Q1 ... Jan-Mar = Q4
  MOD(MONTH(dt) + 8, 12) + 1,                             -- April = 1
  DATE_FORMAT(dt, '%a'),
  DAYOFWEEK(dt) IN (1, 7)
FROM d;

SELECT fiscal_quarter, MIN(date_key), MAX(date_key), COUNT(*) FROM dim_date GROUP BY fiscal_quarter;  -- 4 rows, 365 days

/* ---------------------------------------------------------------------------
   E. TODO: dim_product  (expected: 240 rows)
   Rules:
   - DQ-20: normalize SKU and keep the latest parsed catalogue revision.
   - DQ-21: parse formatted MRP; leave missing costs NULL and flag cost anomalies.
   - DQ-30: derive canonical category from the validated SKU prefix.
   - DQ-31: map the observed DISC status alias to Discontinued.
   - DQ-32: parse the catalogue's US slash dates and day-first hyphen dates.
   Previous price rows remain in staging; a history table is optional.
   --------------------------------------------------------------------------- */
INSERT INTO dim_product (
  sku, product_name, category, sub_category, brand, mrp, cost_price,
  launch_date, status, last_updated, dq_flag
)
WITH ranked AS (
  SELECT
    s.*,
    UPPER(TRIM(s.sku)) AS sku_clean,
    CASE SUBSTRING(UPPER(TRIM(s.sku)), 4, 2)
      WHEN 'BP' THEN 'Beauty & Personal Care'
      WHEN 'BS' THEN 'Books & Stationery'
      WHEN 'EL' THEN 'Electronics'
      WHEN 'FA' THEN 'Fashion'
      WHEN 'GR' THEN 'Grocery & Gourmet'
      WHEN 'HK' THEN 'Home & Kitchen'
      WHEN 'SF' THEN 'Sports & Fitness'
      WHEN 'TB' THEN 'Toys & Baby'
      ELSE 'Unknown'
    END AS category_clean,
    CAST(NULLIF(REGEXP_REPLACE(TRIM(s.mrp), '[^0-9.]', ''), '') AS DECIMAL(10,2)) AS mrp_clean,
    CAST(NULLIF(TRIM(s.cost_price), '') AS DECIMAL(10,2)) AS cost_clean,
    fn_parse_date(s.launch_date, TRUE) AS launch_date_clean,
    fn_parse_date(s.last_updated, TRUE) AS last_updated_clean,
    ROW_NUMBER() OVER (
      PARTITION BY UPPER(TRIM(s.sku))
      ORDER BY fn_parse_date(s.last_updated, TRUE) DESC, s.stg_id DESC
    ) AS rn
  FROM stg_products AS s
  WHERE NULLIF(TRIM(s.sku), '') IS NOT NULL
)
SELECT
  sku_clean,
  TRIM(product_name),
  category_clean,
  TRIM(sub_category),
  NULLIF(TRIM(brand), ''),
  mrp_clean,
  cost_clean,
  launch_date_clean,
  CASE UPPER(TRIM(status))
    WHEN 'ACTIVE' THEN 'Active'
    WHEN 'DISC' THEN 'Discontinued'
    WHEN 'DISCONTINUED' THEN 'Discontinued'
    ELSE NULL
  END,
  last_updated_clean,
  NULLIF(CONCAT_WS(',',
    CASE WHEN category_clean = 'Unknown' THEN 'UNKNOWN_CATEGORY_CODE' END,
    CASE WHEN mrp_clean IS NULL THEN 'MISSING_OR_INVALID_MRP' END,
    CASE WHEN cost_clean IS NULL THEN 'MISSING_COST' END,
    CASE WHEN cost_clean > mrp_clean THEN 'COST_GT_MRP' END,
    CASE WHEN UPPER(TRIM(status)) NOT IN ('ACTIVE', 'DISC', 'DISCONTINUED') THEN 'UNMAPPED_STATUS' END,
    CASE WHEN launch_date_clean IS NULL AND NULLIF(TRIM(launch_date), '') IS NOT NULL THEN 'BAD_LAUNCH_DATE' END,
    CASE WHEN last_updated_clean IS NULL AND NULLIF(TRIM(last_updated), '') IS NOT NULL THEN 'BAD_LAST_UPDATED' END
  ), '')
FROM ranked
WHERE rn = 1;

SELECT COUNT(*) AS products, COUNT(DISTINCT sku) AS distinct_skus
FROM dim_product;


/* ---------------------------------------------------------------------------
   F. DIMENSION: dim_customer  (expected: 7,150 IDs / 7,020 people)
   DQ-18, DQ-19, DQ-33-DQ-36: use the reviewed city, contact, duplicate-ID,
   date, email, mobile, and opt-in rules. Rebuild only this dimension; staging is unchanged.
   --------------------------------------------------------------------------- */
USE kartnova;

DROP TEMPORARY TABLE IF EXISTS
  tmp_customer_raw, tmp_customer_selected, tmp_customer_profiles,
  tmp_customer_email_links, tmp_customer_mobile_links, tmp_customer_edges_raw,
  tmp_customer_edges, tmp_customer_components, tmp_customer_group_masters;

CREATE TEMPORARY TABLE tmp_customer_raw AS
SELECT
  'master' AS source,
  stg_id,
  customer_id AS raw_id,
  customer_name AS raw_name,
  gender AS raw_gender,
  date_of_birth AS raw_dob,
  email AS raw_email,
  mobile AS raw_mobile,
  city AS raw_city,
  state AS raw_state,
  signup_date AS raw_signup,
  loyalty_tier AS raw_tier,
  marketing_opt_in AS raw_opt_in
FROM stg_customers_master
UNION ALL
SELECT
  'delta',
  stg_id,
  cust_id,
  name,
  gender,
  dob,
  email,
  phone,
  city,
  state,
  signup_dt,
  tier,
  opt_in
FROM stg_customers_delta;

CREATE TEMPORARY TABLE tmp_customer_selected AS
WITH normalized AS (
  SELECT r.*,
         REGEXP_REPLACE(UPPER(TRIM(r.raw_id)), '[^0-9]', '') AS id_digits
  FROM tmp_customer_raw AS r
),
ranked AS (
  SELECT n.*,
         COUNT(*) OVER (PARTITION BY n.source, n.id_digits) AS source_id_rows,
         ROW_NUMBER() OVER (
           PARTITION BY n.id_digits
           ORDER BY CASE n.source WHEN 'delta' THEN 0 ELSE 1 END, n.stg_id DESC
         ) AS rn
  FROM normalized AS n
  WHERE n.id_digits REGEXP '^[0-9]{5}$'
)
SELECT CONCAT('C', id_digits) AS customer_id,
       source, stg_id, source_id_rows,
       raw_name, raw_gender, raw_dob, raw_email, raw_mobile,
       raw_city, raw_state, raw_signup, raw_tier, raw_opt_in
FROM ranked
WHERE rn = 1;

CREATE TEMPORARY TABLE tmp_customer_profiles AS
WITH parsed AS (
  SELECT s.*,
         REGEXP_REPLACE(
           CASE
             WHEN LOWER(TRIM(s.raw_name)) LIKE 'mr. %'
               OR LOWER(TRIM(s.raw_name)) LIKE 'ms. %'
               THEN SUBSTRING(TRIM(s.raw_name), 5)
             ELSE TRIM(s.raw_name)
           END,
           ' +', ' '
         ) AS name_normalized,
         UPPER(TRIM(s.raw_gender)) AS gender_key,
         NULLIF(LOWER(TRIM(s.raw_email)), '') AS email_candidate,
         REGEXP_REPLACE(COALESCE(s.raw_mobile, ''), '[^0-9]', '') AS mobile_digits,
         fn_parse_date(s.raw_dob, FALSE) AS dob_parsed,
         CASE WHEN s.source = 'master'
              THEN fn_parse_date(s.raw_signup, TRUE)
              ELSE fn_parse_date(s.raw_signup, FALSE)
         END AS signup_parsed,
         CASE UPPER(TRIM(s.raw_state))
           WHEN 'AS' THEN 'Assam' WHEN 'ASSAM' THEN 'Assam'
           WHEN 'BR' THEN 'Bihar' WHEN 'BIHAR' THEN 'Bihar'
           WHEN 'CH' THEN 'Chandigarh' WHEN 'CHANDIGARH' THEN 'Chandigarh'
           WHEN 'DL' THEN 'Delhi' WHEN 'DELHI' THEN 'Delhi'
           WHEN 'GJ' THEN 'Gujarat' WHEN 'GUJARAT' THEN 'Gujarat'
           WHEN 'HR' THEN 'Haryana' WHEN 'HARYANA' THEN 'Haryana'
           WHEN 'JH' THEN 'Jharkhand' WHEN 'JHARKHAND' THEN 'Jharkhand'
           WHEN 'KA' THEN 'Karnataka' WHEN 'KARNATAKA' THEN 'Karnataka'
           WHEN 'KL' THEN 'Kerala' WHEN 'KERALA' THEN 'Kerala'
           WHEN 'MH' THEN 'Maharashtra' WHEN 'MAHARASHTRA' THEN 'Maharashtra'
           WHEN 'MP' THEN 'Madhya Pradesh' WHEN 'MADHYA PRADESH' THEN 'Madhya Pradesh'
           WHEN 'OD' THEN 'Odisha' WHEN 'ODISHA' THEN 'Odisha'
           WHEN 'RJ' THEN 'Rajasthan' WHEN 'RAJASTHAN' THEN 'Rajasthan'
           WHEN 'TN' THEN 'Tamil Nadu' WHEN 'TAMIL NADU' THEN 'Tamil Nadu'
           WHEN 'TS' THEN 'Telangana' WHEN 'TELANGANA' THEN 'Telangana'
           WHEN 'UP' THEN 'Uttar Pradesh' WHEN 'UTTAR PRADESH' THEN 'Uttar Pradesh'
           WHEN 'WB' THEN 'West Bengal' WHEN 'WEST BENGAL' THEN 'West Bengal'
           ELSE NULL
         END AS state_clean,
         CASE UPPER(TRIM(s.raw_gender))
           WHEN 'M' THEN 'Male' WHEN 'MALE' THEN 'Male'
           WHEN 'F' THEN 'Female' WHEN 'FEMALE' THEN 'Female'
           WHEN 'O' THEN 'Other' WHEN 'OTHER' THEN 'Other'
           ELSE 'Unknown'
         END AS gender_clean,
         CASE UPPER(TRIM(s.raw_tier))
           WHEN 'PLAT.' THEN 'Platinum' WHEN 'PLATINUM' THEN 'Platinum'
           WHEN 'GOLD' THEN 'Gold'
           WHEN 'SILVER' THEN 'Silver'
           ELSE 'None'
         END AS tier_clean,
         CASE UPPER(TRIM(s.raw_opt_in))
           WHEN '1' THEN 1 WHEN 'TRUE' THEN 1 WHEN 'Y' THEN 1 WHEN 'YES' THEN 1
           WHEN '0' THEN 0 WHEN 'FALSE' THEN 0 WHEN 'N' THEN 0 WHEN 'NO' THEN 0
           ELSE NULL
         END AS opt_in_clean
  FROM tmp_customer_selected AS s
),
cleaned AS (
  SELECT p.*,
         CASE WHEN INSTR(p.name_normalized, ',') > 0
              THEN CONCAT(TRIM(SUBSTRING_INDEX(p.name_normalized, ',', -1)), ' ',
                          TRIM(SUBSTRING_INDEX(p.name_normalized, ',', 1)))
              ELSE p.name_normalized
         END AS full_name_clean,
         CASE WHEN p.email_candidate IS NOT NULL AND LOCATE('@', p.email_candidate) > 0
              THEN p.email_candidate
              ELSE NULL
         END AS email_clean,
         CASE WHEN LENGTH(p.mobile_digits) >= 10
                    AND RIGHT(p.mobile_digits, 10) REGEXP '^[6-9][0-9]{9}$'
              THEN RIGHT(p.mobile_digits, 10)
              ELSE NULL
         END AS mobile_clean,
         CASE
           WHEN p.dob_parsed IS NULL OR p.dob_parsed = DATE '1900-01-01' THEN NULL
           WHEN p.dob_parsed > CURDATE() THEN DATE_SUB(p.dob_parsed, INTERVAL 100 YEAR)
           ELSE p.dob_parsed
         END AS dob_clean
  FROM parsed AS p
)
SELECT c.customer_id,
       NULLIF(c.full_name_clean, '') AS full_name,
       c.gender_clean AS gender,
       c.dob_clean AS dob,
       c.email_clean AS email,
       c.mobile_clean AS mobile,
       COALESCE(m.city, NULLIF(TRIM(c.raw_city), '')) AS city,
       c.state_clean AS state,
       m.region,
       c.signup_parsed AS signup_date,
       c.tier_clean AS loyalty_tier,
       c.opt_in_clean AS marketing_opt_in,
       c.source,
       NULLIF(CONCAT_WS(',',
         CASE WHEN c.source = 'master' AND c.source_id_rows > 1
              THEN 'MASTER_ID_DUPLICATE' END,
         CASE WHEN c.email_candidate IS NOT NULL AND LOCATE('@', c.email_candidate) = 0
              THEN 'INVALID_EMAIL' END,
         CASE WHEN NULLIF(TRIM(c.raw_mobile), '') IS NOT NULL AND c.mobile_clean IS NULL
              THEN 'INVALID_MOBILE' END,
         CASE WHEN NULLIF(TRIM(c.raw_dob), '') IS NOT NULL AND c.dob_parsed IS NULL
              THEN 'BAD_DOB' END,
         CASE WHEN c.dob_parsed = DATE '1900-01-01' THEN 'DOB_PLACEHOLDER' END,
         CASE WHEN NULLIF(TRIM(c.raw_signup), '') IS NOT NULL AND c.signup_parsed IS NULL
              THEN 'BAD_SIGNUP_DATE' END,
         CASE WHEN NULLIF(TRIM(c.raw_city), '') IS NOT NULL AND m.alias IS NULL
              THEN 'UNMAPPED_CITY' END,
         CASE WHEN NULLIF(TRIM(c.raw_state), '') IS NOT NULL AND c.state_clean IS NULL
              THEN 'UNMAPPED_STATE' END,
         CASE WHEN NULLIF(TRIM(c.raw_opt_in), '') IS NULL THEN 'MISSING_OPT_IN'
              WHEN c.opt_in_clean IS NULL THEN 'UNMAPPED_OPT_IN' END,
         CASE WHEN NULLIF(TRIM(c.raw_gender), '') IS NOT NULL
                    AND c.gender_key NOT IN ('M','MALE','F','FEMALE','O','OTHER','U','PREFER NOT TO SAY')
              THEN 'UNMAPPED_GENDER' END
       ), '') AS dq_flag
FROM cleaned AS c
LEFT JOIN map_city_alias AS m
  ON m.alias = TRIM(c.raw_city);

CREATE TEMPORARY TABLE tmp_customer_email_links AS
SELECT customer_id, MIN(customer_id) OVER (PARTITION BY email) AS contact_rep
FROM tmp_customer_profiles
WHERE email IS NOT NULL;

CREATE TEMPORARY TABLE tmp_customer_mobile_links AS
SELECT customer_id, MIN(customer_id) OVER (PARTITION BY mobile) AS contact_rep
FROM tmp_customer_profiles
WHERE mobile IS NOT NULL;

CREATE TEMPORARY TABLE tmp_customer_edges_raw (
  from_id VARCHAR(6) NOT NULL,
  to_id   VARCHAR(6) NOT NULL
);

INSERT INTO tmp_customer_edges_raw (from_id, to_id)
SELECT customer_id, contact_rep
FROM tmp_customer_email_links
WHERE customer_id <> contact_rep;

INSERT INTO tmp_customer_edges_raw (from_id, to_id)
SELECT contact_rep, customer_id
FROM tmp_customer_email_links
WHERE customer_id <> contact_rep;

INSERT INTO tmp_customer_edges_raw (from_id, to_id)
SELECT customer_id, contact_rep
FROM tmp_customer_mobile_links
WHERE customer_id <> contact_rep;

INSERT INTO tmp_customer_edges_raw (from_id, to_id)
SELECT contact_rep, customer_id
FROM tmp_customer_mobile_links
WHERE customer_id <> contact_rep;

CREATE TEMPORARY TABLE tmp_customer_edges AS
SELECT DISTINCT from_id, to_id
FROM tmp_customer_edges_raw;

ALTER TABLE tmp_customer_edges
  ADD PRIMARY KEY (from_id, to_id),
  ADD KEY ix_tmp_customer_edges_to (to_id);

DROP TEMPORARY TABLE tmp_customer_edges_raw;

CREATE TEMPORARY TABLE tmp_customer_components AS
WITH RECURSIVE reach(root_id, node_id) AS (
  SELECT customer_id, customer_id
  FROM tmp_customer_profiles
  UNION DISTINCT
  SELECT r.root_id, e.to_id
  FROM reach AS r
  JOIN tmp_customer_edges AS e ON e.from_id = r.node_id
)
SELECT node_id AS customer_id, MIN(root_id) AS component_id
FROM reach
GROUP BY node_id;

CREATE TEMPORARY TABLE tmp_customer_group_masters AS
SELECT component_id, customer_id AS master_customer_id
FROM (
  SELECT c.component_id,
         p.customer_id,
         ROW_NUMBER() OVER (
           PARTITION BY c.component_id
           -- Earliest non-NULL signup date wins; customer_id breaks ties.
           ORDER BY (p.signup_date IS NULL), p.signup_date, p.customer_id
         ) AS rn
  FROM tmp_customer_components AS c
  JOIN tmp_customer_profiles AS p ON p.customer_id = c.customer_id
) AS ranked
WHERE rn = 1;

TRUNCATE TABLE dim_customer;

INSERT INTO dim_customer (
  customer_id, full_name, gender, dob, email, mobile, city, state, region,
  signup_date, loyalty_tier, marketing_opt_in, master_customer_id, source, dq_flag
)
SELECT p.customer_id, p.full_name, p.gender, p.dob, p.email, p.mobile,
       p.city, p.state, p.region, p.signup_date, p.loyalty_tier, p.marketing_opt_in,
       gm.master_customer_id, p.source, p.dq_flag
FROM tmp_customer_profiles AS p
JOIN tmp_customer_components AS c ON c.customer_id = p.customer_id
JOIN tmp_customer_group_masters AS gm ON gm.component_id = c.component_id;

SELECT COUNT(*) AS customer_ids,
       COUNT(DISTINCT customer_id) AS distinct_ids,
       COUNT(DISTINCT master_customer_id) AS people,
       SUM(customer_id <> master_customer_id) AS linked_ids
FROM dim_customer;


/* ---------------------------------------------------------------------------
   G. FACT: fact_order_line  (expected: 24,175 rows, 15,036 distinct orders)
   DQ-01..07 exclude junk, normalize keys, and keep the latest file version.
   DQ-10/11 parse dates, including the Pune US-format window. DQ-12..19 normalize
   numeric fields, codes, and order-level shipping. DQ-37 orphan customers are kept.
   Run this section by itself after Sections A-F; do not rerun the full rebuild.
   --------------------------------------------------------------------------- */

ALTER TABLE fact_order_line
  MODIFY unit_price DECIMAL(10,2) NULL,
  MODIFY gross_amount DECIMAL(12,2) NULL,
  MODIFY discount_pct DECIMAL(5,2) NULL,
  MODIFY net_amount DECIMAL(12,2) NULL,
  MODIFY dq_flag VARCHAR(512) NULL;

TRUNCATE TABLE fact_order_line;

INSERT INTO fact_order_line (
  order_id, line_no, order_date, customer_id, store_code, region, channel, sku,
  quantity, unit_price, discount_pct, gross_amount, net_amount, cost_amount,
  shipping_fee, payment_mode, order_status, delivery_date, ship_pincode,
  source_file, dq_flag
)
WITH g1 AS (
  SELECT s.*
  FROM stg_orders AS s
  WHERE COALESCE(
    NULLIF(TRIM(s.order_id), ''), NULLIF(TRIM(s.line_no), ''),
    NULLIF(TRIM(s.order_date), ''), NULLIF(TRIM(s.customer_id), ''),
    NULLIF(TRIM(s.store_code), ''), NULLIF(TRIM(s.channel), ''),
    NULLIF(TRIM(s.sku), ''), NULLIF(TRIM(s.product_name), ''),
    NULLIF(TRIM(s.quantity), ''), NULLIF(TRIM(s.unit_price), ''),
    NULLIF(TRIM(s.discount), ''), NULLIF(TRIM(s.shipping_fee), ''),
    NULLIF(TRIM(s.payment_mode), ''), NULLIF(TRIM(s.order_status), ''),
    NULLIF(TRIM(s.delivery_date), ''), NULLIF(TRIM(s.ship_pincode), '')
  ) IS NOT NULL
    AND COALESCE(UPPER(TRIM(s.order_id)), '') NOT IN ('ORDER_ID', 'ORDER NO')
    AND COALESCE(UPPER(TRIM(s.order_id)), '') NOT LIKE '--- END OF EXPORT%'
    AND COALESCE(UPPER(TRIM(s.order_id)), '') NOT LIKE '*** END OF REPORT%'
    AND NOT (UPPER(TRIM(s.region)) = 'WEST'
             AND UPPER(TRIM(s.product_name)) = 'TOTAL')
    AND COALESCE(UPPER(TRIM(s.customer_id)), '') <> 'TEST001'
    AND COALESCE(UPPER(TRIM(s.store_code)), '') <> 'QA-TEST'
),
ranked AS (
  SELECT g1.*,
         UPPER(TRIM(g1.order_id)) AS order_id_clean,
         CAST(TRIM(g1.line_no) AS UNSIGNED) AS line_no_clean,
         ROW_NUMBER() OVER (
           PARTITION BY UPPER(TRIM(g1.order_id)),
                        CAST(TRIM(g1.line_no) AS UNSIGNED)
           ORDER BY g1.file_month DESC, g1.stg_id DESC
         ) AS rn
  FROM g1
),
deduped AS (
  SELECT * FROM ranked WHERE rn = 1
),
keyed AS (
  SELECT d.*,
         UPPER(TRIM(d.store_code)) AS store_code_clean,
         REGEXP_REPLACE(
           UPPER(TRIM(d.sku)),
           '^KN([A-Z]{2})([0-9]{4})$',
           'KN-$1-$2'
         ) AS sku_clean,
         REGEXP_REPLACE(
           UPPER(TRIM(COALESCE(d.customer_id, ''))),
           '[^0-9]', ''
         ) AS customer_digits,
         CASE
           WHEN UPPER(TRIM(d.store_code)) LIKE '%PUN%'
                AND d.file_month BETWEEN '2025-08' AND '2026-01'
             THEN TRUE
           ELSE FALSE
         END AS us_format
  FROM deduped AS d
),
normalized AS (
  SELECT k.*,
         CASE
           WHEN NULLIF(TRIM(k.customer_id), '') IS NULL THEN NULL
           WHEN k.customer_digits REGEXP '^[0-9]{4,5}$'
             THEN CONCAT('C', LPAD(k.customer_digits, 5, '0'))
           ELSE NULL
         END AS customer_id_clean,
         CASE UPPER(TRIM(k.channel))
           WHEN 'APP' THEN 'App' WHEN 'MOBILE APP' THEN 'App'
           WHEN 'WEB' THEN 'Website' WHEN 'WEB SITE' THEN 'Website'
           WHEN 'WEBSITE' THEN 'Website'
           WHEN 'STORE' THEN 'Store' WHEN 'IN-STORE' THEN 'Store'
           WHEN 'POS' THEN 'Store'
           ELSE 'Other'
         END AS channel_clean,
         CASE UPPER(TRIM(k.payment_mode))
           WHEN 'UPI' THEN 'UPI'
           WHEN 'CC' THEN 'Credit Card' WHEN 'CREDIT CARD' THEN 'Credit Card'
           WHEN 'DC' THEN 'Debit Card' WHEN 'DEBIT CARD' THEN 'Debit Card'
           WHEN 'C.O.D' THEN 'COD' WHEN 'CASH ON DELIVERY' THEN 'COD'
           WHEN 'COD' THEN 'COD'
           WHEN 'NETBANKING' THEN 'Net Banking'
           WHEN 'NET BANKING' THEN 'Net Banking'
           WHEN 'E-WALLET' THEN 'Wallet' WHEN 'WALLET' THEN 'Wallet'
           WHEN 'CARD EMI' THEN 'EMI' WHEN 'NO COST EMI' THEN 'EMI'
           WHEN 'EMI' THEN 'EMI'
           WHEN 'CASH' THEN 'Cash'
           ELSE 'Other'
         END AS payment_mode_clean,
         CASE UPPER(TRIM(k.order_status))
           WHEN 'DELIVERED' THEN 'Delivered'
           WHEN 'SHIPPED' THEN 'Shipped' WHEN 'IN TRANSIT' THEN 'Shipped'
           WHEN 'PENDING' THEN 'Pending' WHEN 'PROCESSING' THEN 'Pending'
           WHEN 'CANCELLED' THEN 'Cancelled' WHEN 'CANCELED' THEN 'Cancelled'
           WHEN 'RETURNED' THEN 'Returned' WHEN 'RETURN' THEN 'Returned'
           WHEN 'RTO' THEN 'RTO' WHEN 'RETURNED TO ORIGIN' THEN 'RTO'
           ELSE 'Other'
         END AS order_status_clean,
         fn_parse_date(k.order_date, k.us_format) AS order_date_clean,
         fn_parse_date(k.delivery_date, k.us_format) AS delivery_date_clean,
         REGEXP_REPLACE(COALESCE(TRIM(k.ship_pincode), ''), '[^0-9]', '')
           AS pincode_digits
  FROM keyed AS k
),
text_values AS (
  SELECT n.*,
         TRIM(REPLACE(LOWER(COALESCE(n.quantity, '')), 'pcs', ''))
           AS quantity_text,
         REGEXP_REPLACE(
           REPLACE(REPLACE(REPLACE(LOWER(COALESCE(TRIM(n.unit_price), '')),
             'rs.', ''), 'rs', ''), '₹', ''),
           '[^0-9.]', ''
         ) AS unit_price_text,
         REGEXP_REPLACE(
           REPLACE(COALESCE(TRIM(n.discount), ''), '%', ''),
           '[^0-9.-]', ''
         ) AS discount_text,
         CASE
           WHEN NULLIF(TRIM(COALESCE(n.shipping_fee, '')), '') IS NULL
                OR LOWER(TRIM(n.shipping_fee)) = 'free' THEN '0'
           ELSE REGEXP_REPLACE(
             REPLACE(COALESCE(TRIM(n.shipping_fee), ''), '₹', ''),
             '[^0-9.]', ''
           )
         END AS shipping_fee_text
  FROM normalized AS n
),
numeric_values AS (
  SELECT t.*,
         CAST(NULLIF(t.quantity_text, '') AS DECIMAL(12,2)) AS quantity_value,
         CAST(NULLIF(t.unit_price_text, '') AS DECIMAL(10,2)) AS unit_price_value,
         CAST(NULLIF(t.discount_text, '') AS DECIMAL(10,3)) AS discount_value,
         CAST(NULLIF(t.shipping_fee_text, '') AS DECIMAL(10,2)) AS shipping_fee_value
  FROM text_values AS t
),
cleaned AS (
  SELECT v.*,
         CASE
           WHEN NULLIF(TRIM(COALESCE(v.quantity, '')), '') IS NULL THEN 0
           WHEN v.quantity_value IS NOT NULL
                AND v.quantity_value = TRUNCATE(v.quantity_value, 0)
             THEN CAST(v.quantity_value AS SIGNED)
           ELSE NULL
         END AS quantity_clean,
         CASE
           WHEN NULLIF(TRIM(COALESCE(v.discount, '')), '') IS NULL THEN 0
           WHEN v.discount_value IS NULL OR v.discount_value < 0 THEN NULL
           WHEN v.discount_value > 100 THEN NULL
           WHEN LOCATE('%', COALESCE(v.discount, '')) = 0
                AND v.discount_value > 0 AND v.discount_value < 1
             THEN v.discount_value * 100
           ELSE v.discount_value
         END AS discount_pct_clean,
         CASE WHEN LENGTH(v.pincode_digits) = 6
              THEN v.pincode_digits ELSE NULL END AS ship_pincode_clean
  FROM numeric_values AS v
),
joined AS (
  SELECT c.*,
         ds.store_code AS matched_store_code,
         ds.region AS store_region,
         dp.sku AS matched_sku,
         dp.cost_price,
         dc.customer_id AS matched_customer_id
  FROM cleaned AS c
  LEFT JOIN dim_store AS ds ON ds.store_code = c.store_code_clean
  LEFT JOIN dim_product AS dp ON dp.sku = c.sku_clean
  LEFT JOIN dim_customer AS dc ON dc.customer_id = c.customer_id_clean
),
amounts AS (
  SELECT j.*,
         COALESCE(
           j.store_region,
           CASE UPPER(TRIM(j.region))
             WHEN 'N' THEN 'North' WHEN 'NORTH' THEN 'North'
             WHEN 'S' THEN 'South' WHEN 'SOUTH' THEN 'South'
             WHEN 'E' THEN 'East' WHEN 'EAST' THEN 'East'
             WHEN 'W' THEN 'West' WHEN 'WEST' THEN 'West'
             ELSE 'UNKNOWN'
           END
         ) AS region_clean,
         ROUND(j.quantity_clean * j.unit_price_value, 2) AS gross_amount_clean,
         CASE WHEN j.unit_price_value IS NULL OR j.discount_pct_clean IS NULL THEN NULL
              ELSE ROUND(
                j.quantity_clean * j.unit_price_value
                * (1 - j.discount_pct_clean / 100), 2
              )
         END AS net_amount_clean,
         CASE WHEN j.cost_price IS NULL THEN NULL
              ELSE ROUND(j.quantity_clean * j.cost_price, 2)
         END AS cost_amount_clean,
         CASE WHEN j.shipping_fee_value IS NULL THEN NULL
              WHEN j.line_no_clean = 1 THEN j.shipping_fee_value
              ELSE 0
         END AS shipping_fee_clean
  FROM joined AS j
)
SELECT a.order_id_clean, a.line_no_clean, a.order_date_clean,
       a.customer_id_clean, a.store_code_clean, a.region_clean,
       a.channel_clean, a.sku_clean, a.quantity_clean, a.unit_price_value,
       a.discount_pct_clean, a.gross_amount_clean, a.net_amount_clean,
       a.cost_amount_clean, a.shipping_fee_clean, a.payment_mode_clean,
       a.order_status_clean, a.delivery_date_clean, a.ship_pincode_clean,
       a.source_file,
       NULLIF(CONCAT_WS(',',
         CASE WHEN NULLIF(TRIM(COALESCE(a.customer_id, '')), '') IS NOT NULL
                   AND a.customer_id_clean IS NULL
              THEN 'INVALID_CUSTOMER_ID' END,
         CASE WHEN a.matched_store_code IS NULL THEN 'UNMATCHED_STORE' END,
         CASE WHEN a.matched_sku IS NULL THEN 'UNMATCHED_SKU' END,
         CASE WHEN a.customer_id_clean IS NOT NULL
                   AND a.matched_customer_id IS NULL
              THEN 'ORPHAN_CUSTOMER' END,
         CASE WHEN a.channel_clean = 'Other' THEN 'UNMAPPED_CHANNEL' END,
         CASE WHEN a.payment_mode_clean = 'Other' THEN 'UNMAPPED_PAYMENT_MODE' END,
         CASE WHEN a.order_status_clean = 'Other' THEN 'UNMAPPED_ORDER_STATUS' END,
         CASE WHEN a.region_clean = 'UNKNOWN' THEN 'UNMAPPED_REGION' END,
         CASE WHEN NULLIF(TRIM(COALESCE(a.quantity, '')), '') IS NULL
              THEN 'MISSING_QUANTITY' END,
         CASE WHEN a.quantity_value IS NULL
                   AND NULLIF(TRIM(COALESCE(a.quantity, '')), '') IS NOT NULL
              THEN 'INVALID_QUANTITY' END,
         CASE WHEN a.quantity_value IS NOT NULL AND a.quantity_clean IS NULL
              THEN 'NON_INTEGER_QUANTITY' END,
         CASE WHEN a.quantity_clean < 0 THEN 'NEGATIVE_QUANTITY' END,
         CASE WHEN a.quantity_clean = 0
                   AND NULLIF(TRIM(COALESCE(a.quantity, '')), '') IS NOT NULL
              THEN 'ZERO_QUANTITY' END,
         CASE WHEN a.quantity_clean > 100 THEN 'BULK_QUANTITY' END,
         CASE WHEN NULLIF(TRIM(COALESCE(a.unit_price, '')), '') IS NULL
              THEN 'MISSING_UNIT_PRICE' END,
         CASE WHEN NULLIF(TRIM(COALESCE(a.unit_price, '')), '') IS NOT NULL
                   AND a.unit_price_value IS NULL
              THEN 'INVALID_UNIT_PRICE' END,
         CASE WHEN NULLIF(TRIM(COALESCE(a.discount, '')), '') IS NULL
              THEN 'MISSING_DISCOUNT' END,
         CASE WHEN a.discount_value > 100 THEN 'DISCOUNT_OVER_100' END,
         CASE WHEN NULLIF(TRIM(COALESCE(a.discount, '')), '') IS NOT NULL
                   AND (a.discount_value IS NULL OR a.discount_value < 0)
              THEN 'INVALID_DISCOUNT' END,
         CASE WHEN a.shipping_fee_value IS NULL THEN 'INVALID_SHIPPING_FEE' END,
         CASE WHEN a.order_date_clean IS NULL THEN 'BAD_ORDER_DATE' END,
         CASE WHEN NULLIF(TRIM(COALESCE(a.delivery_date, '')), '') IS NOT NULL
                   AND a.delivery_date_clean IS NULL
              THEN 'BAD_DELIVERY_DATE' END,
         CASE WHEN a.delivery_date_clean < a.order_date_clean
              THEN 'DELIVERY_BEFORE_ORDER' END,
         CASE WHEN a.order_status_clean = 'Cancelled'
                   AND a.delivery_date_clean IS NOT NULL
              THEN 'CANCELLED_WITH_DELIVERY' END,
         CASE WHEN NULLIF(TRIM(COALESCE(a.ship_pincode, '')), '') IS NOT NULL
                   AND a.ship_pincode_clean IS NULL
              THEN 'INVALID_PINCODE' END,
         CASE WHEN a.matched_sku IS NOT NULL AND a.cost_price IS NULL
              THEN 'MISSING_PRODUCT_COST' END
       ), '') AS dq_flag
FROM amounts AS a;

SELECT COUNT(*) AS order_lines,
       COUNT(DISTINCT order_id) AS distinct_orders,
       SUM(unit_price IS NULL) AS null_unit_prices,
       SUM(gross_amount IS NULL) AS null_gross_amounts,
       SUM(discount_pct IS NULL) AS null_discounts,
       SUM(net_amount IS NULL) AS null_net_amounts,
       SUM(dq_flag LIKE '%ORPHAN_CUSTOMER%') AS orphan_customer_lines,
       SUM(dq_flag LIKE '%BULK_QUANTITY%') AS bulk_quantity_lines
FROM fact_order_line;


/* ---------------------------------------------------------------------------
   H. FACT: fact_return  (expected: 1,383 rows)
   DQ-42..50: exclude blank IDs, collapse exact duplicates, normalize references/SKUs,
   map reasons/conditions, parse dates/refunds, and keep only returns linked to a sale.
   The order/SKU sales summary prevents multiple same-SKU order lines from multiplying
   a return. Flags identify returns before the order and refunds above known net sales.
   Run this section by itself after Section G.
   --------------------------------------------------------------------------- */

ALTER TABLE fact_return
  MODIFY dq_flag VARCHAR(255) NULL;

TRUNCATE TABLE fact_return;

INSERT INTO fact_return (
  return_id, order_id, sku, return_date, return_reason, refund_amount,
  item_condition, warehouse, dq_flag
)
WITH return_ranked AS (
  SELECT r.*,
         ROW_NUMBER() OVER (
           PARTITION BY CAST(r.return_id AS BINARY),
                        CAST(r.order_ref AS BINARY),
                        CAST(r.sku AS BINARY),
                        CAST(r.return_date AS BINARY),
                        CAST(r.return_reason AS BINARY),
                        CAST(r.refund_amt AS BINARY),
                        CAST(r.item_condition AS BINARY),
                        CAST(r.processed_by AS BINARY)
           ORDER BY r.stg_id
         ) AS exact_duplicate_rn
  FROM stg_returns AS r
  WHERE NULLIF(TRIM(r.return_id), '') IS NOT NULL
),
return_source AS (
  SELECT r.return_id AS return_id_raw,
         r.order_ref AS order_ref_raw,
         r.sku AS sku_raw,
         r.return_date AS return_date_raw,
         r.return_reason AS reason_raw,
         r.refund_amt AS refund_raw,
         r.item_condition AS condition_raw,
         r.processed_by AS warehouse_raw
  FROM return_ranked AS r
  WHERE r.exact_duplicate_rn = 1
),
normalized AS (
  SELECT s.*,
         UPPER(TRIM(s.return_id_raw)) AS return_id_clean,
         REGEXP_REPLACE(UPPER(TRIM(COALESCE(s.order_ref_raw, ''))),
           '^ORD#', '') AS order_id_clean,
         REGEXP_REPLACE(UPPER(TRIM(COALESCE(s.sku_raw, ''))),
           '^KN([A-Z]{2})([0-9]{4})$', 'KN-$1-$2') AS sku_clean,
         fn_parse_date(s.return_date_raw, FALSE) AS return_date_clean,
         CASE LOWER(TRIM(COALESCE(s.reason_raw, '')))
           WHEN 'box damaged' THEN 'Damaged in transit'
           WHEN 'damaged' THEN 'Damaged in transit'
           WHEN 'damaged in transit' THEN 'Damaged in transit'
           WHEN 'item damaged in transit' THEN 'Damaged in transit'
           WHEN 'wrong item' THEN 'Wrong item delivered'
           WHEN 'different item received' THEN 'Wrong item delivered'
           WHEN 'wrong item delivered' THEN 'Wrong item delivered'
           WHEN 'wrong product sent' THEN 'Wrong item delivered'
           WHEN 'fit issue' THEN 'Size/fit issue'
           WHEN 'size issue' THEN 'Size/fit issue'
           WHEN 'size too small' THEN 'Size/fit issue'
           WHEN 'size/fit issue' THEN 'Size/fit issue'
           WHEN 'too big' THEN 'Size/fit issue'
           WHEN 'defective' THEN 'Quality not as expected'
           WHEN 'not as described' THEN 'Quality not as expected'
           WHEN 'poor quality' THEN 'Quality not as expected'
           WHEN 'quality issue' THEN 'Quality not as expected'
           WHEN 'quality not as expected' THEN 'Quality not as expected'
           WHEN 'changed mind' THEN 'Changed mind'
           WHEN 'changed my mind' THEN 'Changed mind'
           WHEN 'no longer needed' THEN 'Changed mind'
           WHEN 'ordered by mistake' THEN 'Changed mind'
           WHEN 'delivered late' THEN 'Late delivery'
           WHEN 'delivery delayed' THEN 'Late delivery'
           WHEN 'late delivery' THEN 'Late delivery'
           ELSE 'Other'
         END AS return_reason_clean,
         CASE UPPER(TRIM(COALESCE(s.condition_raw, '')))
           WHEN 'DAMAGED' THEN 'Damaged'
           WHEN 'OPENED' THEN 'Opened'
           WHEN 'RESALEABLE' THEN 'Resaleable'
           ELSE NULL
         END AS item_condition_clean,
         CASE UPPER(TRIM(COALESCE(s.warehouse_raw, '')))
           WHEN 'WH-DEL' THEN 'WH-DEL'
           WHEN 'WH-BLR' THEN 'WH-BLR'
           WHEN 'WH-KOL' THEN 'WH-KOL'
           WHEN 'WH-MUM' THEN 'WH-MUM'
           ELSE NULL
         END AS warehouse_clean,
         REGEXP_REPLACE(
           REPLACE(REPLACE(REPLACE(LOWER(COALESCE(s.refund_raw, '')),
             'rs.', ''), 'rs', ''), '₹', ''),
           '[^0-9.]', ''
         ) AS refund_text
  FROM return_source AS s
),
cleaned AS (
  SELECT n.*,
         CASE WHEN n.refund_text REGEXP '^[0-9]+([.][0-9]{1,2})?$'
              THEN CAST(n.refund_text AS DECIMAL(10,2))
              ELSE NULL
         END AS refund_amount_clean
  FROM normalized AS n
),
order_sku_sales AS (
  SELECT f.order_id, f.sku, MIN(f.order_date) AS order_date,
         CASE WHEN COUNT(f.net_amount) = COUNT(*)
              THEN SUM(f.net_amount)
              ELSE NULL
         END AS net_amount
  FROM fact_order_line AS f
  GROUP BY f.order_id, f.sku
),
matched AS (
  SELECT c.*, oss.order_date AS sale_order_date, oss.net_amount AS sale_net_amount
  FROM cleaned AS c
  JOIN order_sku_sales AS oss
    ON oss.order_id = c.order_id_clean
   AND oss.sku = c.sku_clean
)
SELECT m.return_id_clean, m.order_id_clean, m.sku_clean, m.return_date_clean,
       m.return_reason_clean, m.refund_amount_clean,
       m.item_condition_clean, m.warehouse_clean,
       NULLIF(CONCAT_WS(',',
         CASE WHEN NULLIF(TRIM(COALESCE(m.return_date_raw, '')), '') IS NULL
              THEN 'MISSING_RETURN_DATE'
              WHEN m.return_date_clean IS NULL THEN 'INVALID_RETURN_DATE' END,
         CASE WHEN m.return_reason_clean = 'Other' THEN 'UNMAPPED_RETURN_REASON' END,
         CASE WHEN NULLIF(TRIM(COALESCE(m.refund_raw, '')), '') IS NULL
              THEN 'MISSING_REFUND'
              WHEN m.refund_amount_clean IS NULL THEN 'INVALID_REFUND' END,
         CASE WHEN NULLIF(TRIM(COALESCE(m.condition_raw, '')), '') IS NULL
              THEN 'MISSING_ITEM_CONDITION'
              WHEN m.item_condition_clean IS NULL THEN 'INVALID_ITEM_CONDITION' END,
         CASE WHEN NULLIF(TRIM(COALESCE(m.warehouse_raw, '')), '') IS NULL
              THEN 'MISSING_WAREHOUSE'
              WHEN m.warehouse_clean IS NULL THEN 'INVALID_WAREHOUSE' END,
         CASE WHEN m.return_date_clean < m.sale_order_date
              THEN 'RETURN_BEFORE_ORDER' END,
         CASE WHEN m.refund_amount_clean > m.sale_net_amount
              THEN 'REFUND_EXCEEDS_NET_AMOUNT' END
       ), '') AS dq_flag
FROM matched AS m;

SELECT COUNT(*) AS returns_loaded,
       COUNT(DISTINCT return_id) AS distinct_return_ids,
       SUM(refund_amount IS NULL) AS null_refunds,
       SUM(dq_flag LIKE '%RETURN_BEFORE_ORDER%') AS returns_before_order,
       SUM(dq_flag LIKE '%REFUND_EXCEEDS_NET_AMOUNT%') AS refunds_above_net
FROM fact_return;


/* ---------------------------------------------------------------------------
   I. FACT: fact_target  (expected: 48 rows = 4 regions x 12 months)
   DQ-29: unpivot the four operational regions; source amounts are INR lakh.
   Keep the source in staging, exclude any summary row, and store both lakh and INR.
   Run this section by itself after Section H.
   --------------------------------------------------------------------------- */

TRUNCATE TABLE fact_target;

INSERT INTO fact_target (region, month_start, target_lakh, target_inr)
WITH monthly_targets AS (
  SELECT region, DATE('2025-04-01') AS month_start, apr_25 AS raw_target FROM stg_targets_wide
  UNION ALL SELECT region, DATE('2025-05-01'), may_25 FROM stg_targets_wide
  UNION ALL SELECT region, DATE('2025-06-01'), jun_25 FROM stg_targets_wide
  UNION ALL SELECT region, DATE('2025-07-01'), jul_25 FROM stg_targets_wide
  UNION ALL SELECT region, DATE('2025-08-01'), aug_25 FROM stg_targets_wide
  UNION ALL SELECT region, DATE('2025-09-01'), sep_25 FROM stg_targets_wide
  UNION ALL SELECT region, DATE('2025-10-01'), oct_25 FROM stg_targets_wide
  UNION ALL SELECT region, DATE('2025-11-01'), nov_25 FROM stg_targets_wide
  UNION ALL SELECT region, DATE('2025-12-01'), dec_25 FROM stg_targets_wide
  UNION ALL SELECT region, DATE('2026-01-01'), jan_26 FROM stg_targets_wide
  UNION ALL SELECT region, DATE('2026-02-01'), feb_26 FROM stg_targets_wide
  UNION ALL SELECT region, DATE('2026-03-01'), mar_26 FROM stg_targets_wide
),
cleaned_targets AS (
  SELECT CASE UPPER(TRIM(region))
           WHEN 'N' THEN 'North' WHEN 'NORTH' THEN 'North'
           WHEN 'S' THEN 'South' WHEN 'SOUTH' THEN 'South'
           WHEN 'E' THEN 'East' WHEN 'EAST' THEN 'East'
           WHEN 'W' THEN 'West' WHEN 'WEST' THEN 'West'
           ELSE 'UNKNOWN'
         END AS region_clean,
         month_start,
         CAST(NULLIF(
           REGEXP_REPLACE(REPLACE(COALESCE(TRIM(raw_target), ''), '₹', ''),
             '[^0-9.]', ''),
           ''
         ) AS DECIMAL(10,2)) AS target_lakh
  FROM monthly_targets
  WHERE NULLIF(TRIM(region), '') IS NOT NULL
    AND UPPER(TRIM(region)) <> 'TOTAL'
)
SELECT region_clean, month_start, target_lakh,
       ROUND(target_lakh * 100000, 2) AS target_inr
FROM cleaned_targets;

SELECT COUNT(*) AS target_rows,
       COUNT(DISTINCT region) AS regions,
       COUNT(DISTINCT month_start) AS months,
       SUM(target_lakh) AS target_total_lakh,
       SUM(target_inr) AS target_total_inr
FROM fact_target;

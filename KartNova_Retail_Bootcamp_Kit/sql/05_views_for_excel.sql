/* ============================================================================
   KartNova Retail Analytics  |  05_views_for_excel.sql
   ----------------------------------------------------------------------------
   Views are the hand-over point to Excel. Excel never sees staging tables.
   Export each view: run SELECT * FROM <view>; in Workbench > result grid >
   Export (disk icon) > CSV > save to outputs/cleaned_data/<view>.csv
   Then load the CSVs in Excel with Data > Get Data > From Text/CSV (or From Folder).
   ========================================================================== */

USE kartnova;

-- WORKED EXAMPLE: one wide row per order line - the main pivot source for the dashboard.
CREATE OR REPLACE VIEW vw_sales_lines AS
SELECT
  f.order_id,
  f.line_no,
  f.order_date,
  d.month_start,
  d.month_name,
  d.fiscal_month,
  d.fiscal_quarter,
  f.region,
  f.store_code,
  s.store_type,
  f.channel,
  f.payment_mode,
  f.order_status,
  f.sku,
  p.product_name,
  p.category,
  p.sub_category,
  p.brand,
  f.customer_id,
  c.master_customer_id,
  c.loyalty_tier,
  f.quantity,
  f.unit_price,
  f.discount_pct,
  f.gross_amount,
  f.net_amount,
  f.cost_amount,
  f.net_amount - f.cost_amount                                 AS gross_margin,
  CASE WHEN f.order_status IN ('Cancelled', 'RTO') THEN 0 ELSE 1 END AS counts_as_sale,
  DATEDIFF(f.delivery_date, f.order_date)                      AS delivery_days
FROM fact_order_line AS f
JOIN dim_date        AS d ON d.date_key = f.order_date
LEFT JOIN dim_store    AS s ON s.store_code = f.store_code
LEFT JOIN dim_product  AS p ON p.sku = f.sku
LEFT JOIN dim_customer AS c ON c.customer_id = f.customer_id;

-- TODO: vw_region_month_target
--   region, month_start, net_sales_inr, refunds_inr, net_after_refunds_inr, target_inr, achievement_pct

CREATE OR REPLACE VIEW vw_region_month_target AS
WITH sales_by_rm AS (
  SELECT
    TRIM(f.region)                                        AS region,
    d.month_start                                         AS month_start,
    SUM(CASE WHEN f.order_status NOT IN ('Cancelled', 'RTO') THEN COALESCE(f.net_amount, 0) ELSE 0 END) AS net_sales_inr
  FROM fact_order_line AS f
  JOIN dim_date        AS d ON d.date_key = f.order_date
  WHERE f.region IS NOT NULL
    AND TRIM(f.region) <> ''
  GROUP BY TRIM(f.region), d.month_start
),
refunds_by_rm AS (
  SELECT
    TRIM(f.region)                                        AS region,
    d.month_start                                         AS month_start,
    SUM(COALESCE(r.refund_amount, 0))                     AS refunds_inr
  FROM fact_return     AS r
  JOIN fact_order_line AS f ON f.order_id = r.order_id AND f.sku = r.sku
  JOIN dim_date        AS d ON d.date_key = f.order_date
  WHERE f.region IS NOT NULL
    AND TRIM(f.region) <> ''
  GROUP BY TRIM(f.region), d.month_start
)
SELECT
  TRIM(t.region)                                          AS region,
  t.month_start                                           AS month_start,
  ROUND(COALESCE(s.net_sales_inr, 0), 2)                  AS net_sales_inr,
  ROUND(COALESCE(rf.refunds_inr, 0), 2)                   AS refunds_inr,
  ROUND(COALESCE(s.net_sales_inr, 0) - COALESCE(rf.refunds_inr, 0), 2) AS net_after_refunds_inr,
  ROUND(COALESCE(t.target_inr, 0), 2)                     AS target_inr,
  ROUND(
    (COALESCE(s.net_sales_inr, 0) - COALESCE(rf.refunds_inr, 0)) * 100.0
    / NULLIF(t.target_inr, 0),
    2
  )                                                       AS achievement_pct
FROM fact_target AS t
LEFT JOIN sales_by_rm   AS s  ON s.region = TRIM(t.region) AND s.month_start = t.month_start
LEFT JOIN refunds_by_rm AS rf ON rf.region = TRIM(t.region) AND rf.month_start = t.month_start;

-- TODO: vw_returns_detail
--   return_id, return_date, region, warehouse, category, return_reason, item_condition, refund_amount

CREATE OR REPLACE VIEW vw_returns_detail AS
SELECT
  r.return_id,
  r.return_date,
  d.month_start,
  d.fiscal_quarter,
  COALESCE(NULLIF(TRIM(f.region), ''), 'Unspecified')       AS region,
  r.warehouse,
  COALESCE(NULLIF(TRIM(p.category), ''), 'Unspecified')    AS category,
  COALESCE(NULLIF(TRIM(p.sub_category), ''), 'Unspecified') AS sub_category,
  r.sku,
  p.product_name,
  COALESCE(NULLIF(TRIM(r.return_reason), ''), 'Unspecified') AS return_reason,
  COALESCE(NULLIF(TRIM(r.item_condition), ''), 'Unspecified') AS item_condition,
  ROUND(COALESCE(r.refund_amount, 0), 2)                  AS refund_amount
FROM fact_return     AS r
LEFT JOIN fact_order_line AS f ON f.order_id = r.order_id AND f.sku = r.sku
LEFT JOIN dim_date        AS d ON d.date_key = r.return_date
LEFT JOIN dim_product     AS p ON p.sku = r.sku;

-- TODO: vw_customer_summary (one row per master_customer_id)
--   loyalty_tier, region, first_order_date, last_order_date, orders, net_sales, avg_order_value, rfm_segment (stretch)

CREATE OR REPLACE VIEW vw_customer_summary AS
WITH valid_lines AS (
  SELECT
    COALESCE(NULLIF(TRIM(c.master_customer_id), ''), f.customer_id) AS cust_key,
    f.customer_id,
    c.loyalty_tier,
    COALESCE(NULLIF(TRIM(COALESCE(f.region, c.region)), ''), 'Unspecified') AS region,
    f.order_id,
    f.order_date,
    COALESCE(f.net_amount, 0)                                       AS net_amount
  FROM fact_order_line AS f
  LEFT JOIN dim_customer AS c ON c.customer_id = f.customer_id
  WHERE f.order_status NOT IN ('Cancelled', 'RTO')
    AND f.order_date IS NOT NULL
    AND COALESCE(NULLIF(TRIM(c.master_customer_id), ''), f.customer_id) IS NOT NULL
),
cust_agg AS (
  SELECT
    cust_key                                                        AS master_customer_id,
    MAX(loyalty_tier)                                               AS loyalty_tier,
    MAX(region)                                                     AS region,
    MIN(order_date)                                                 AS first_order_date,
    MAX(order_date)                                                 AS last_order_date,
    DATEDIFF(DATE '2026-03-31', MAX(order_date))                    AS recency_days,
    COUNT(DISTINCT order_id)                                        AS orders,
    SUM(net_amount)                                                 AS net_sales
  FROM valid_lines
  GROUP BY cust_key
),
cust_scored AS (
  SELECT
    master_customer_id,
    loyalty_tier,
    region,
    first_order_date,
    last_order_date,
    recency_days,
    orders,
    net_sales,
    NTILE(5) OVER (ORDER BY recency_days DESC)                      AS r_score,
    NTILE(5) OVER (ORDER BY orders ASC, master_customer_id ASC)     AS f_score,
    NTILE(5) OVER (ORDER BY net_sales ASC, master_customer_id ASC)  AS m_score
  FROM cust_agg
)
SELECT
  master_customer_id,
  loyalty_tier,
  region,
  first_order_date,
  last_order_date,
  orders,
  ROUND(net_sales, 2)                                               AS net_sales,
  ROUND(net_sales / NULLIF(orders, 0), 2)                           AS avg_order_value,
  CASE
    WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
    WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal'
    WHEN r_score <= 2 AND f_score >= 3 AND m_score >= 3 THEN 'At risk'
    WHEN r_score <= 2 AND f_score <= 2 THEN 'Lost'
    ELSE 'Promising / Occasional'
  END                                                               AS rfm_segment
FROM cust_scored;

-- TODO: vw_kpi_headline (one row) - net sales, orders, AOV, margin %, return rate, target achievement

CREATE OR REPLACE VIEW vw_kpi_headline AS
WITH sales_kpi AS (
  SELECT
    SUM(CASE WHEN order_status NOT IN ('Cancelled', 'RTO') THEN COALESCE(net_amount, 0) ELSE 0 END)  AS net_sales_inr,
    SUM(CASE WHEN order_status NOT IN ('Cancelled', 'RTO') THEN COALESCE(cost_amount, 0) ELSE 0 END) AS cost_inr,
    COUNT(DISTINCT CASE WHEN order_status NOT IN ('Cancelled', 'RTO') THEN order_id END)                AS orders,
    SUM(CASE WHEN order_status NOT IN ('Cancelled', 'RTO') THEN COALESCE(quantity, 0) ELSE 0 END)      AS units,
    COUNT(CASE WHEN order_status = 'Delivered' THEN 1 END)                                             AS delivered_lines
  FROM fact_order_line
),
return_kpi AS (
  SELECT
    COUNT(*)                              AS return_lines,
    SUM(COALESCE(refund_amount, 0))       AS refunds_inr
  FROM fact_return
),
target_kpi AS (
  SELECT
    SUM(COALESCE(target_inr, 0))          AS total_target_inr
  FROM fact_target
)
SELECT
  ROUND(s.net_sales_inr / 100000, 2)                                  AS net_sales_lakh,
  ROUND(s.net_sales_inr, 2)                                           AS net_sales_inr,
  s.orders,
  s.units,
  ROUND(s.net_sales_inr / NULLIF(s.orders, 0), 2)                     AS aov_inr,
  ROUND((s.net_sales_inr - s.cost_inr) * 100.0 / NULLIF(s.net_sales_inr, 0), 2) AS gross_margin_pct,
  ROUND(r.return_lines * 100.0 / NULLIF(s.delivered_lines, 0), 2)    AS return_rate_pct,
  ROUND(r.refunds_inr / 100000, 2)                                    AS refunds_lakh,
  ROUND(
    (s.net_sales_inr - r.refunds_inr) * 100.0 / NULLIF(t.total_target_inr, 0),
    2
  )                                                                   AS target_achievement_pct
FROM sales_kpi  AS s
CROSS JOIN return_kpi AS r
CROSS JOIN target_kpi AS t

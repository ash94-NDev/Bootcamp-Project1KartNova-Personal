/* ============================================================================
   KartNova Retail Analytics  |  04_analysis_questions.sql
   ----------------------------------------------------------------------------
   18 core questions + 2 stretch. For each one:
     1) write the query below the question,
     2) paste a one-line INSIGHT with a number as a comment,
     3) note any Copilot help in docs/05_Copilot_Prompt_Log.md.
   Definitions are in docs/01_Project_Brief.md (net sales excludes Cancelled and RTO).
   ========================================================================== */

USE kartnova;

/* ===== A. SALES PERFORMANCE ================================================ */

-- Q1. Headline KPIs for FY 2025-26: net sales (Rs lakh), orders, AOV, units, gross margin %.
SELECT
    ROUND(SUM(COALESCE(net_amount, 0)) / 100000, 2) AS net_sales_lakh,
    COUNT(DISTINCT order_id) AS orders,
    ROUND(SUM(COALESCE(net_amount, 0)) / NULLIF(COUNT(DISTINCT order_id), 0), 2) AS aov_inr,
    SUM(COALESCE(quantity, 0)) AS units,
    ROUND(
        (SUM(COALESCE(net_amount, 0)) - SUM(COALESCE(cost_amount, 0))) * 100.0
        / NULLIF(SUM(COALESCE(net_amount, 0)), 0),
        2
    ) AS gross_margin_pct
FROM fact_order_line
WHERE COALESCE(TRIM(order_status), '') NOT IN ('Cancelled', 'RTO');
-- =========================================================
-- Q1: Headline KPIs (net sales, orders, AOV, units, gross margin %)
-- Insight: KartNova generated ₹469.04 lakh (₹4.69 Cr) in net sales across
-- 14,141 orders and 31,638 units at a ₹3,316.85 AOV and 24.71% gross margin.
-- =========================================================

-- Q2. Monthly net sales trend – which month peaked, and by how much?
WITH monthly_sales AS (
    SELECT
        DATE_FORMAT(order_date, '%Y-%m-01') AS sales_month,
        SUM(COALESCE(net_amount, 0)) AS net_sales_inr
    FROM fact_order_line
    WHERE COALESCE(TRIM(order_status), '') NOT IN ('Cancelled', 'RTO')
      AND order_date IS NOT NULL
    GROUP BY DATE_FORMAT(order_date, '%Y-%m-01')
)
SELECT
    sales_month,
    ROUND(net_sales_inr / 100000, 2) AS net_sales_lakh,
    ROUND(AVG(net_sales_inr) OVER () / 100000, 2) AS avg_monthly_sales_lakh,
    ROUND((net_sales_inr - AVG(net_sales_inr) OVER ()) / 100000, 2) AS diff_vs_avg_lakh,
    ROUND(
        (net_sales_inr - AVG(net_sales_inr) OVER ()) * 100.0
        / NULLIF(AVG(net_sales_inr) OVER (), 0),
        2
    ) AS pct_vs_avg
FROM monthly_sales
ORDER BY sales_month ASC;
-- =========================================================
-- Q2: Monthly net sales trend – which month peaked, and by how much?
-- Insight: Net sales peaked in October 2025 at ₹70.21 lakh, outperforming
-- the ₹39.09 lakh monthly average by +₹31.13 lakh (+79.64%) amid strong
-- Q3-Q4 festive/year-end demand.
-- =========================================================

-- Q3. Net sales by region, H1 vs H2 – which region grew fastest?
WITH regional_half AS (
    SELECT
        COALESCE(NULLIF(TRIM(region), ''), 'Unspecified') AS region,
        SUM(
            CASE
                WHEN MONTH(order_date) BETWEEN 4 AND 9 THEN COALESCE(net_amount, 0)
                ELSE 0
            END
        ) AS h1_sales_inr,
        SUM(
            CASE
                WHEN MONTH(order_date) IN (10, 11, 12, 1, 2, 3) THEN COALESCE(net_amount, 0)
                ELSE 0
            END
        ) AS h2_sales_inr
    FROM fact_order_line
    WHERE COALESCE(TRIM(order_status), '') NOT IN ('Cancelled', 'RTO')
      AND order_date IS NOT NULL
    GROUP BY COALESCE(NULLIF(TRIM(region), ''), 'Unspecified')
)
SELECT
    region,
    ROUND(h1_sales_inr / 100000, 2) AS h1_net_sales_lakh,
    ROUND(h2_sales_inr / 100000, 2) AS h2_net_sales_lakh,
    ROUND((h2_sales_inr - h1_sales_inr) / 100000, 2) AS abs_growth_lakh,
    ROUND((h2_sales_inr - h1_sales_inr) * 100.0 / NULLIF(h1_sales_inr, 0), 2) AS h1_to_h2_growth_pct
FROM regional_half
ORDER BY h1_to_h2_growth_pct DESC;
-- =========================================================
-- Q3: Net sales by region, H1 vs H2 – which region grew fastest?
-- Insight: East grew fastest from H1 to H2 at +75.98% (+₹18.88 lakh),
-- while West posted the largest absolute gain (+₹31.00 lakh, +58.28%)
-- to lead H2 net sales at ₹84.18 lakh.
-- =========================================================

-- Q4. Target vs actual by region and month (after refunds)
WITH actual_sales AS (
    SELECT
        COALESCE(NULLIF(TRIM(region), ''), 'Unspecified') AS region,
        DATE_FORMAT(order_date, '%Y-%m-01') AS sales_month,
        SUM(COALESCE(net_amount, 0)) AS gross_net_sales_inr
    FROM fact_order_line
    WHERE COALESCE(TRIM(order_status), '') NOT IN ('Cancelled', 'RTO')
      AND order_date IS NOT NULL
    GROUP BY COALESCE(NULLIF(TRIM(region), ''), 'Unspecified'), DATE_FORMAT(order_date, '%Y-%m-01')
),
actual_refunds AS (
    SELECT
        COALESCE(NULLIF(TRIM(fol.region), ''), 'Unspecified') AS region,
        DATE_FORMAT(fol.order_date, '%Y-%m-01') AS sales_month,
        SUM(COALESCE(fr.refund_amount, 0)) AS refund_inr
    FROM fact_return fr
    LEFT JOIN fact_order_line fol
        ON fr.order_id = fol.order_id
       AND fr.sku = fol.sku
    WHERE fol.order_date IS NOT NULL
    GROUP BY COALESCE(NULLIF(TRIM(fol.region), ''), 'Unspecified'), DATE_FORMAT(fol.order_date, '%Y-%m-01')
)
SELECT
    t.region,
    DATE_FORMAT(t.target_month, '%Y-%m-01') AS sales_month,
    ROUND(t.target_amount / 100000, 2) AS target_lakh,
    ROUND((COALESCE(a.gross_net_sales_inr, 0) - COALESCE(r.refund_inr, 0)) / 100000, 2) AS net_after_refunds_lakh,
    ROUND(
        ((COALESCE(a.gross_net_sales_inr, 0) - COALESCE(r.refund_inr, 0)) - t.target_amount) / 100000,
        2
    ) AS variance_lakh,
    ROUND(
        (COALESCE(a.gross_net_sales_inr, 0) - COALESCE(r.refund_inr, 0)) * 100.0
        / NULLIF(t.target_amount, 0),
        2
    ) AS attainment_pct
FROM dim_target t
LEFT JOIN actual_sales a
    ON TRIM(t.region) = a.region
   AND DATE_FORMAT(t.target_month, '%Y-%m-01') = a.sales_month
LEFT JOIN actual_refunds r
    ON TRIM(t.region) = r.region
   AND DATE_FORMAT(t.target_month, '%Y-%m-01') = r.sales_month
ORDER BY t.region ASC, sales_month ASC;
-- =========================================================
-- Q4: Target vs actual by region and month (after refunds)
-- Insight: East beat its monthly target in all 12 of 12 months
-- (116.35%-229.29% attainment), whereas North saw the steepest early miss
-- in June 2025 (74.31%, -₹3.08 lakh) and West posted the largest beat in
-- October 2025 (138.43%, +₹6.53 lakh).
-- =========================================================

-- Q5. Channel mix by fiscal quarter – is the App growing?
WITH quarterly_channel AS (
    SELECT
        CASE
            WHEN MONTH(order_date) BETWEEN 4 AND 6 THEN 'Q1 (Apr-Jun)'
            WHEN MONTH(order_date) BETWEEN 7 AND 9 THEN 'Q2 (Jul-Sep)'
            WHEN MONTH(order_date) BETWEEN 10 AND 12 THEN 'Q3 (Oct-Dec)'
            ELSE 'Q4 (Jan-Mar)'
        END AS fiscal_quarter,
        COALESCE(NULLIF(TRIM(channel), ''), 'Unspecified') AS channel,
        SUM(COALESCE(net_amount, 0)) AS net_sales_inr
    FROM fact_order_line
    WHERE COALESCE(TRIM(order_status), '') NOT IN ('Cancelled', 'RTO')
      AND order_date IS NOT NULL
    GROUP BY fiscal_quarter, COALESCE(NULLIF(TRIM(channel), ''), 'Unspecified')
)
SELECT
    fiscal_quarter,
    channel,
    ROUND(net_sales_inr / 100000, 2) AS net_sales_lakh,
    ROUND(
        net_sales_inr * 100.0
        / NULLIF(SUM(net_sales_inr) OVER (PARTITION BY fiscal_quarter), 0),
        2
    ) AS quarter_share_pct
FROM quarterly_channel
ORDER BY fiscal_quarter ASC, net_sales_lakh DESC;
-- =========================================================
-- Q5: Channel mix by fiscal quarter – is the App growing?
-- Insight: App net sales rose from ₹30.39 lakh (33.30% share) in Q1
-- to ₹62.08 lakh (39.14%) in Q3 before dipping to ₹50.67 lakh in Q4,
-- though its Q4 share still reached a peak of 43.68% as Website and
-- Store cooled faster.
-- =========================================================

/* ===== B. PRODUCTS, DISCOUNTS & MARGIN ===================================== */

-- Q6. Top 10 SKUs by net sales and by total units sold
WITH sku_perf AS (
    SELECT
        fol.sku,
        COALESCE(dp.product_name, 'Unknown') AS product_name,
        COALESCE(dp.category, 'Unknown') AS category,
        SUM(COALESCE(fol.net_amount, 0)) AS net_sales_inr,
        SUM(COALESCE(fol.quantity, 0)) AS total_units,
        DENSE_RANK() OVER (ORDER BY SUM(COALESCE(fol.net_amount, 0)) DESC) AS sales_rank,
        DENSE_RANK() OVER (ORDER BY SUM(COALESCE(fol.quantity, 0)) DESC) AS units_rank
    FROM fact_order_line fol
    LEFT JOIN dim_product dp
        ON fol.sku = dp.sku
    WHERE COALESCE(TRIM(fol.order_status), '') NOT IN ('Cancelled', 'RTO')
    GROUP BY fol.sku, dp.product_name, dp.category
)
SELECT
    sku,
    product_name,
    category,
    ROUND(net_sales_inr / 100000, 2) AS net_sales_lakh,
    total_units,
    sales_rank,
    units_rank
FROM sku_perf
WHERE sales_rank <= 10 OR units_rank <= 10
ORDER BY sales_rank ASC, units_rank ASC;
-- =========================================================
-- Q6: Top 10 SKUs by net sales and by total units sold
-- Insight: Zentro A15 5G (256GB) leads net sales at ₹33.47 lakh
-- (168 units), while Aangan Table Lamp leads volume at 680 units
-- (rank 37 in sales at ₹3.50 lakh), highlighting a split between
-- high-ticket Electronics revenue and high-unit everyday items.
-- =========================================================

-- Q7. Net sales, gross margin, and gross margin % by category
SELECT
    COALESCE(NULLIF(TRIM(dp.category), ''), 'Unspecified') AS category,
    ROUND(SUM(COALESCE(fol.net_amount, 0)) / 100000, 2) AS net_sales_lakh,
    ROUND((SUM(COALESCE(fol.net_amount, 0)) - SUM(COALESCE(fol.cost_amount, 0))) / 100000, 2) AS gross_margin_lakh,
    ROUND(
        (SUM(COALESCE(fol.net_amount, 0)) - SUM(COALESCE(fol.cost_amount, 0))) * 100.0
        / NULLIF(SUM(COALESCE(fol.net_amount, 0)), 0),
        2
    ) AS gross_margin_pct
FROM fact_order_line fol
LEFT JOIN dim_product dp
    ON fol.sku = dp.sku
WHERE COALESCE(TRIM(fol.order_status), '') NOT IN ('Cancelled', 'RTO')
GROUP BY COALESCE(NULLIF(TRIM(dp.category), ''), 'Unspecified')
ORDER BY gross_margin_lakh DESC;
-- =========================================================
-- Q7: Net sales, gross margin, and gross margin % by category
-- Insight: Fashion leads gross margin at ₹45.18 lakh (44.71% on
-- ₹101.04 lakh net sales), Beauty & Personal Care posts the highest
-- margin rate at 49.04% (₹10.81 lakh), and Electronics tops net
-- sales (₹185.55 lakh) at just 5.45% gross margin (₹10.11 lakh).
-- =========================================================

-- Q8. Order lines sold below cost by category and month
SELECT
    COALESCE(NULLIF(TRIM(dp.category), ''), 'Unspecified') AS category,
    DATE_FORMAT(fol.order_date, '%Y-%m-01') AS sales_month,
    COUNT(*) AS below_cost_lines,
    SUM(COALESCE(fol.quantity, 0)) AS below_cost_units,
    ROUND(SUM(COALESCE(fol.cost_amount, 0) - COALESCE(fol.net_amount, 0)) / 100000, 2) AS margin_loss_lakh
FROM fact_order_line fol
LEFT JOIN dim_product dp
    ON fol.sku = dp.sku
WHERE COALESCE(TRIM(fol.order_status), '') NOT IN ('Cancelled', 'RTO')
  AND COALESCE(fol.quantity, 0) > 0
  AND COALESCE(fol.net_amount, 0) < COALESCE(fol.cost_amount, 0)
GROUP BY COALESCE(NULLIF(TRIM(dp.category), ''), 'Unspecified'), DATE_FORMAT(fol.order_date, '%Y-%m-01')
ORDER BY margin_loss_lakh DESC, below_cost_lines DESC;
-- =========================================================
-- Q8: Order lines sold below cost by category and month
-- Insight: After filtering to positive-quantity sales lines,
-- Electronics in October 2025 leads below-cost margin leakage at
-- ₹2.06 lakh (406 lines, 515 units), followed by Electronics in
-- January 2026 (₹0.59 lakh) and Grocery & Gourmet in October 2025
-- (₹0.21 lakh).
-- =========================================================

-- Q9. Discount bands (0, 1-10, 11-20, 21-30, 31-40, 41+) vs gross margin %
SELECT
    CASE
        WHEN COALESCE(discount_pct, 0) = 0 THEN '0%'
        WHEN discount_pct <= 10 THEN '1-10%'
        WHEN discount_pct <= 20 THEN '11-20%'
        WHEN discount_pct <= 30 THEN '21-30%'
        WHEN discount_pct <= 40 THEN '31-40%'
        ELSE '41%+'
    END AS discount_band,
    COUNT(*) AS line_count,
    ROUND(SUM(COALESCE(net_amount, 0)) / 100000, 2) AS net_sales_lakh,
    ROUND((SUM(COALESCE(net_amount, 0)) - SUM(COALESCE(cost_amount, 0))) / 100000, 2) AS gross_margin_lakh,
    ROUND(
        (SUM(COALESCE(net_amount, 0)) - SUM(COALESCE(cost_amount, 0))) * 100.0
        / NULLIF(SUM(COALESCE(net_amount, 0)), 0),
        2
    ) AS gross_margin_pct
FROM fact_order_line
WHERE COALESCE(TRIM(order_status), '') NOT IN ('Cancelled', 'RTO')
GROUP BY discount_band
ORDER BY MIN(COALESCE(discount_pct, 0)) ASC;
-- =========================================================
-- Q9: Discount bands (0, 1-10, 11-20, 21-30, 31-40, 41+) vs gross margin %
-- Insight: Gross margin declines steadily from 29.87% at 0% discount
-- to 2.54% (₹0.09 lakh) in the 31-40% band before turning negative at
-- -28.80% (-₹0.60 lakh across 172 lines) in the 41%+ discount band.
-- =========================================================

/* ===== C. CUSTOMERS ======================================================== */

-- Q10. Share of net sales from the top 10% of customers
WITH customer_spend AS (
    SELECT
        customer_id,
        COUNT(DISTINCT order_id) AS orders,
        SUM(COALESCE(net_amount, 0)) AS customer_net_sales_inr,
        NTILE(10) OVER (ORDER BY SUM(COALESCE(net_amount, 0)) DESC, customer_id ASC) AS spend_decile
    FROM fact_order_line
    WHERE COALESCE(TRIM(order_status), '') NOT IN ('Cancelled', 'RTO')
      AND customer_id IS NOT NULL
    GROUP BY customer_id
)
SELECT
    CASE WHEN spend_decile = 1 THEN 'Top 10% (Decile 1)' ELSE 'Bottom 90% (Deciles 2-10)' END AS customer_group,
    COUNT(*) AS customer_count,
    SUM(orders) AS total_orders,
    ROUND(SUM(customer_net_sales_inr) / 100000, 2) AS net_sales_lakh,
    ROUND(
        SUM(customer_net_sales_inr) * 100.0
        / NULLIF(SUM(SUM(customer_net_sales_inr)) OVER (), 0),
        2
    ) AS pct_of_customer_net_sales
FROM customer_spend
GROUP BY customer_group
ORDER BY net_sales_lakh DESC;
-- =========================================================
-- Q10: Share of net sales from the top 10% of customers
-- Insight: The top 10% of customers (Decile 1, 481 buyers)
-- contribute 42.16% of customer net sales (₹189.35 lakh across
-- 3,740 orders), compared with 57.84% (₹259.80 lakh across 9,962
-- orders) from the bottom 90% (4,326 buyers).
-- =========================================================

-- Q11. Customer segmentation by spend, order frequency, and AOV
WITH customer_metrics AS (
    SELECT
        customer_id,
        COUNT(DISTINCT order_id) AS order_count,
        SUM(COALESCE(net_amount, 0)) AS total_spend_inr
    FROM fact_order_line
    WHERE COALESCE(TRIM(order_status), '') NOT IN ('Cancelled', 'RTO')
      AND customer_id IS NOT NULL
    GROUP BY customer_id
)
SELECT
    CASE
        WHEN total_spend_inr >= 20000 THEN 'High Value (₹20k+)'
        WHEN total_spend_inr >= 5000 THEN 'Mid Value (₹5k-₹20k)'
        ELSE 'Low Value (<₹5k)'
    END AS spend_segment,
    COUNT(*) AS customer_count,
    ROUND(COUNT(*) * 100.0 / NULLIF(SUM(COUNT(*)) OVER (), 0), 2) AS pct_of_customers,
    ROUND(AVG(order_count), 2) AS avg_orders_per_customer,
    ROUND(SUM(total_spend_inr) / NULLIF(SUM(order_count), 0), 2) AS aov_inr,
    ROUND(SUM(total_spend_inr) / 100000, 2) AS net_sales_lakh,
    ROUND(
        SUM(total_spend_inr) * 100.0
        / NULLIF(SUM(SUM(total_spend_inr)) OVER (), 0),
        2
    ) AS pct_of_net_sales
FROM customer_metrics
GROUP BY spend_segment
ORDER BY net_sales_lakh DESC;
-- =========================================================
-- Q11: Customer segmentation by spend, order frequency, and AOV
-- Insight: High Value customers (₹20k+, 599 buyers / 12.46%)
-- generate 47.79% of customer net sales (₹214.67 lakh) via 7.26
-- orders/customer and ₹4,939.40 AOV, compared with 11.78%
-- (₹52.91 lakh) from Low Value buyers (<₹5k, 1.50 orders/customer,
-- ₹1,483.84 AOV).
-- =========================================================

-- Q12. Repeat purchase rate (customers with 2+ orders)
WITH customer_orders AS (
    SELECT
        customer_id,
        COUNT(DISTINCT order_id) AS order_count,
        SUM(COALESCE(net_amount, 0)) AS total_spend_inr
    FROM fact_order_line
    WHERE COALESCE(TRIM(order_status), '') NOT IN ('Cancelled', 'RTO')
      AND customer_id IS NOT NULL
    GROUP BY customer_id
)
SELECT
    CASE WHEN order_count >= 2 THEN 'Repeat (2+ Orders)' ELSE 'One-Time (1 Order)' END AS buyer_type,
    COUNT(*) AS customer_count,
    ROUND(COUNT(*) * 100.0 / NULLIF(SUM(COUNT(*)) OVER (), 0), 2) AS pct_of_customers,
    SUM(order_count) AS total_orders,
    ROUND(SUM(total_spend_inr) / 100000, 2) AS net_sales_lakh,
    ROUND(
        SUM(total_spend_inr) * 100.0
        / NULLIF(SUM(SUM(total_spend_inr)) OVER (), 0),
        2
    ) AS pct_of_net_sales
FROM customer_orders
GROUP BY buyer_type
ORDER BY customer_count DESC;
-- =========================================================
-- Q12: Repeat purchase rate (customers with 2+ orders)
-- Insight: Repeat purchase rate is 61.47% (2,955 of 4,807
-- customers with 2+ orders), driving 86.56% of customer net sales
-- (₹388.80 lakh across 11,850 orders) versus 13.44% (₹60.35 lakh)
-- from 1,852 one-time buyers.
-- =========================================================

-- Q13. New customers per month by region
WITH first_order AS (
    SELECT
        customer_id,
        MIN(order_date) AS first_order_date
    FROM fact_order_line
    WHERE COALESCE(TRIM(order_status), '') NOT IN ('Cancelled', 'RTO')
      AND customer_id IS NOT NULL
      AND order_date IS NOT NULL
    GROUP BY customer_id
),
first_order_region AS (
    SELECT
        fo.customer_id,
        DATE_FORMAT(fo.first_order_date, '%Y-%m-01') AS cohort_month,
        MIN(COALESCE(NULLIF(TRIM(fol.region), ''), 'Unspecified')) AS region
    FROM first_order fo
    JOIN fact_order_line fol
        ON fo.customer_id = fol.customer_id
       AND fo.first_order_date = fol.order_date
    WHERE COALESCE(TRIM(fol.order_status), '') NOT IN ('Cancelled', 'RTO')
    GROUP BY fo.customer_id, DATE_FORMAT(fo.first_order_date, '%Y-%m-01')
)
SELECT
    cohort_month,
    region,
    COUNT(*) AS new_customers
FROM first_order_region
GROUP BY cohort_month, region
ORDER BY cohort_month ASC, new_customers DESC;
-- =========================================================
-- Q13: New customers per month by region
-- Insight: New customer acquisition peaks in April 2025 (770
-- buyers, led by South at 263) and rebounds in October 2025
-- (558 buyers, led by West at 173 and South at 168) before
-- dipping to 182 in February 2026; across all months, South
-- (1,506) and West (1,346) outpace North (1,235) and East (719).
-- =========================================================

/* ===== D. RETURNS, DELIVERY & PAYMENTS ===================================== */

-- Q14. Return rate by category + top 2 return reasons per category
WITH delivered_by_cat AS (
    SELECT
        COALESCE(NULLIF(TRIM(dp.category), ''), 'Unspecified') AS category,
        COUNT(*) AS delivered_lines
    FROM fact_order_line fol
    LEFT JOIN dim_product dp
        ON fol.sku = dp.sku
    WHERE COALESCE(TRIM(fol.order_status), '') = 'Delivered'
    GROUP BY COALESCE(NULLIF(TRIM(dp.category), ''), 'Unspecified')
),
returns_by_cat AS (
    SELECT
        COALESCE(NULLIF(TRIM(dp.category), ''), 'Unspecified') AS category,
        COUNT(*) AS return_lines,
        ROUND(SUM(COALESCE(fr.refund_amount, 0)) / 100000, 2) AS refund_lakh
    FROM fact_return fr
    LEFT JOIN dim_product dp
        ON fr.sku = dp.sku
    GROUP BY COALESCE(NULLIF(TRIM(dp.category), ''), 'Unspecified')
),
reason_ranked AS (
    SELECT
        COALESCE(NULLIF(TRIM(dp.category), ''), 'Unspecified') AS category,
        COALESCE(NULLIF(TRIM(fr.return_reason), ''), 'Unspecified') AS return_reason,
        COUNT(*) AS reason_count,
        ROW_NUMBER() OVER (
            PARTITION BY COALESCE(NULLIF(TRIM(dp.category), ''), 'Unspecified')
            ORDER BY COUNT(*) DESC, fr.return_reason ASC
        ) AS rn
    FROM fact_return fr
    LEFT JOIN dim_product dp
        ON fr.sku = dp.sku
    GROUP BY COALESCE(NULLIF(TRIM(dp.category), ''), 'Unspecified'), COALESCE(NULLIF(TRIM(fr.return_reason), ''), 'Unspecified')
)
SELECT
    d.category,
    d.delivered_lines,
    COALESCE(r.return_lines, 0) AS return_lines,
    ROUND(COALESCE(r.return_lines, 0) * 100.0 / NULLIF(d.delivered_lines, 0), 2) AS return_rate_pct,
    COALESCE(r.refund_lakh, 0.00) AS refund_lakh,
    MAX(CASE WHEN rr.rn = 1 THEN CONCAT(rr.return_reason, ' (', rr.reason_count, ')') END) AS top_reason_1,
    MAX(CASE WHEN rr.rn = 2 THEN CONCAT(rr.return_reason, ' (', rr.reason_count, ')') END) AS top_reason_2
FROM delivered_by_cat d
LEFT JOIN returns_by_cat r
    ON d.category = r.category
LEFT JOIN reason_ranked rr
    ON d.category = rr.category
   AND rr.rn <= 2
GROUP BY d.category, d.delivered_lines, r.return_lines, r.refund_lakh
ORDER BY return_rate_pct DESC;
-- =========================================================
-- Q14: Return rate by category + top 2 return reasons per category
-- Insight: Fashion leads return rates by a wide margin at 17.83%
-- (768 returns on 4,307 delivered lines; ₹15.28 lakh refunds,
-- led by Size/fit issue at 471), followed by Sports & Fitness
-- (6.58%, led by Damaged in transit at 36 and Changed mind at 20)
-- and Electronics (5.70%, ₹9.32 lakh refunds, led by Quality
-- not as expected at 83 and Damaged in transit at 61), while
-- Grocery & Gourmet is lowest at 0.76%.
-- =========================================================

-- Q15. Return reasons by warehouse (does East differ?)
SELECT
    COALESCE(NULLIF(TRIM(warehouse), ''), 'Unspecified') AS warehouse,
    COALESCE(NULLIF(TRIM(return_reason), ''), 'Unspecified') AS return_reason,
    COUNT(*) AS return_count,
    ROUND(
        COUNT(*) * 100.0
        / NULLIF(SUM(COUNT(*)) OVER (PARTITION BY COALESCE(NULLIF(TRIM(warehouse), ''), 'Unspecified')), 0),
        2
    ) AS pct_of_warehouse_returns
FROM fact_return
GROUP BY COALESCE(NULLIF(TRIM(warehouse), ''), 'Unspecified'), COALESCE(NULLIF(TRIM(return_reason), ''), 'Unspecified')
ORDER BY warehouse ASC, return_count DESC;
-- =========================================================
-- Q15: Return reasons by warehouse (does East differ?)
-- Insight: Yes—WH-KOL differs sharply from WH-BLR, WH-MUM,
-- and WH-DEL by recording 88 Damaged in transit returns (29.83%
-- of its 295 returns, nearly double the 43-49 range elsewhere)
-- and only 42 Quality not as expected returns (vs. 73-83 in the
-- other three hubs), while Size/fit issue remains #1 across all
-- four warehouses (97 to 146 returns).
-- =========================================================

-- Q16. Cancellation + RTO rate by payment mode (online orders only). What does COD cost in lost net sales?
SELECT
    COALESCE(NULLIF(TRIM(fol.payment_mode), ''), 'Unspecified') AS payment_mode,
    COUNT(*) AS total_online_lines,
    SUM(CASE WHEN COALESCE(TRIM(fol.order_status), '') = 'Cancelled' THEN 1 ELSE 0 END) AS cancelled_lines,
    SUM(CASE WHEN COALESCE(TRIM(fol.order_status), '') = 'RTO' THEN 1 ELSE 0 END) AS rto_lines,
    SUM(
        CASE
            WHEN COALESCE(TRIM(fol.order_status), '') IN ('Cancelled', 'RTO') THEN 1
            ELSE 0
        END
    ) AS cancelled_plus_rto_lines,
    ROUND(
        SUM(
            CASE
                WHEN COALESCE(TRIM(fol.order_status), '') IN ('Cancelled', 'RTO') THEN 1
                ELSE 0
            END
        ) * 100.0
        / NULLIF(COUNT(*), 0),
        2
    ) AS combined_cancel_rto_rate_pct,
    ROUND(
        SUM(
            CASE
                WHEN COALESCE(TRIM(fol.order_status), '') IN ('Cancelled', 'RTO')
                THEN COALESCE(fol.net_amount, 0)
                ELSE 0
            END
        ),
        2
    ) AS lost_net_sales_inr,
    ROUND(
        SUM(
            CASE
                WHEN COALESCE(TRIM(fol.order_status), '') IN ('Cancelled', 'RTO')
                THEN COALESCE(fol.net_amount, 0)
                ELSE 0
            END
        ) / 100000,
        2
    ) AS lost_net_sales_lakh
FROM fact_order_line fol
WHERE LOWER(TRIM(fol.channel)) IN ('app', 'website')
GROUP BY COALESCE(NULLIF(TRIM(fol.payment_mode), ''), 'Unspecified')
ORDER BY combined_cancel_rto_rate_pct DESC, lost_net_sales_inr DESC, payment_mode ASC;
-- =========================================================
-- Q16: Cancellation + RTO rate by payment mode (online orders:
--      App & Website) & COD cost in lost net sales
-- Insight: On online orders (App & Website), COD has the
-- highest combined cancellation and RTO rate at 18.81% (674 of
-- 3,584 lines: 296 cancelled and 378 RTO), costing ₹12.98 lakh
-- (₹1,298,471.50) in lost net sales—nearly double UPI's
-- ₹6.79 lakh (4.99% across 7,802 lines).
-- =========================================================

-- Q17. Average delivery days (online, delivered) by region and channel. Which region is slowest?
SELECT
    COALESCE(NULLIF(TRIM(fol.region), ''), 'Unspecified') AS region,
    COALESCE(NULLIF(TRIM(fol.channel), ''), 'Unspecified') AS channel,
    COUNT(*) AS delivered_lines,
    ROUND(AVG(DATEDIFF(fol.delivery_date, fol.order_date)), 2) AS avg_delivery_days,
    MIN(DATEDIFF(fol.delivery_date, fol.order_date)) AS min_delivery_days,
    MAX(DATEDIFF(fol.delivery_date, fol.order_date)) AS max_delivery_days
FROM fact_order_line fol
WHERE LOWER(TRIM(fol.channel)) IN ('app', 'website')
  AND COALESCE(TRIM(fol.order_status), '') = 'Delivered'
  AND fol.delivery_date IS NOT NULL
  AND fol.order_date IS NOT NULL
GROUP BY
    COALESCE(NULLIF(TRIM(fol.region), ''), 'Unspecified'),
    COALESCE(NULLIF(TRIM(fol.channel), ''), 'Unspecified')
ORDER BY avg_delivery_days DESC, region ASC, channel ASC;
-- =========================================================
-- Q17: Average delivery days (online, delivered) by region and channel
-- Insight: East is the slowest region for online deliveries at
-- 6.08 days on App (1,165 lines) and 6.02 days on Website
-- (1,155 lines), roughly 2 days slower than North, West, and
-- South (4.04-4.11 days across both channels), with App and
-- Website nearly tied within each region.
-- =========================================================

-- Q18. Refunds as % of net sales by region.
WITH region_net_sales AS (
    SELECT
        COALESCE(NULLIF(TRIM(fol.region), ''), 'Unspecified') AS region,
        SUM(COALESCE(fol.net_amount, 0)) AS net_sales_inr
    FROM fact_order_line fol
    WHERE COALESCE(TRIM(fol.order_status), '') NOT IN ('Cancelled', 'RTO')
    GROUP BY COALESCE(NULLIF(TRIM(fol.region), ''), 'Unspecified')
),
region_refunds AS (
    SELECT
        COALESCE(NULLIF(TRIM(fol.region), ''), 'Unspecified') AS region,
        COUNT(*) AS return_count,
        SUM(COALESCE(fr.refund_amount, 0)) AS refund_amount_inr
    FROM fact_return fr
    LEFT JOIN fact_order_line fol
        ON fr.order_id = fol.order_id
       AND fr.sku = fol.sku
    GROUP BY COALESCE(NULLIF(TRIM(fol.region), ''), 'Unspecified')
)
SELECT
    rns.region,
    ROUND(rns.net_sales_inr, 2) AS net_sales_inr,
    ROUND(rns.net_sales_inr / 100000, 2) AS net_sales_lakh,
    COALESCE(rr.return_count, 0) AS return_count,
    ROUND(COALESCE(rr.refund_amount_inr, 0), 2) AS refund_amount_inr,
    ROUND(COALESCE(rr.refund_amount_inr, 0) / 100000, 2) AS refund_amount_lakh,
    ROUND(
        COALESCE(rr.refund_amount_inr, 0) * 100.0 / NULLIF(rns.net_sales_inr, 0),
        2
    ) AS refund_pct_of_net_sales
FROM region_net_sales rns
LEFT JOIN region_refunds rr
    ON rns.region = rr.region
ORDER BY refund_pct_of_net_sales DESC, refund_amount_inr DESC, rns.region ASC;
-- =========================================================
-- Q18: Refunds as % of net sales by region
-- Insight: East faces the highest refund burden at 10.53% of
-- net sales (₹7.22 lakh refunds on ₹68.59 lakh net sales across
-- 300 returns), outpacing North (6.75%, ₹8.16 lakh), South
-- (5.81%, ₹8.27 lakh), and West (5.21%, ₹7.16 lakh).
-- =========================================================

/* ===== E. STRETCH ========================================================== */

-- Q19. Month-over-month growth % with LAG() and a 3-month moving average with AVG() OVER (ROWS 2 PRECEDING).
WITH monthly_sales AS (
    SELECT
        DATE_FORMAT(fol.order_date, '%Y-%m-01') AS sales_month,
        SUM(COALESCE(fol.net_amount, 0)) AS net_sales_inr
    FROM fact_order_line fol
    WHERE COALESCE(TRIM(fol.order_status), '') NOT IN ('Cancelled', 'RTO')
      AND fol.order_date IS NOT NULL
    GROUP BY DATE_FORMAT(fol.order_date, '%Y-%m-01')
)
SELECT
    sales_month,
    ROUND(net_sales_inr, 2) AS net_sales_inr,
    ROUND(net_sales_inr / 100000, 2) AS net_sales_lakh,
    ROUND(
        LAG(net_sales_inr) OVER (ORDER BY sales_month ASC) / 100000,
        2
    ) AS prev_month_net_sales_lakh,
    ROUND(
        (
            net_sales_inr - LAG(net_sales_inr) OVER (ORDER BY sales_month ASC)
        ) * 100.0
        / NULLIF(LAG(net_sales_inr) OVER (ORDER BY sales_month ASC), 0),
        2
    ) AS mom_growth_pct,
    ROUND(
        AVG(net_sales_inr) OVER (
            ORDER BY sales_month ASC
            ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
        ) / 100000,
        2
    ) AS moving_avg_3m_lakh
FROM monthly_sales
ORDER BY sales_month ASC;
-- =========================================================
-- Q19: MoM net sales growth % with LAG() and 3-month moving
--      average with AVG() OVER (ROWS 2 PRECEDING)
-- Insight: Monthly net sales surge +115.07% MoM to a ₹70.21 lakh
-- peak in October 2025 (from ₹32.65 lakh in September), pushing
-- the 3-month "moving average" to ₹52.87 lakh in December 2025
-- before normalizing to ₹33.92 lakh in February 2026 (-25.27% MoM)
-- and ₹36.69 lakh in March 2026 (+8.16% MoM).
-- =========================================================

-- Q20. RFM segmentation: recency (days since last order on 31-Mar-2026), frequency, monetary;
--      NTILE(5) each, then label segments (Champions, Loyal, At risk, Lost ...).
WITH rfm_base AS (
    SELECT
        fol.customer_id,
        DATEDIFF(DATE '2026-03-31', MAX(fol.order_date)) AS recency_days,
        COUNT(DISTINCT fol.order_id) AS frequency_orders,
        SUM(COALESCE(fol.net_amount, 0)) AS monetary_inr
    FROM fact_order_line fol
    WHERE COALESCE(TRIM(fol.order_status), '') NOT IN ('Cancelled', 'RTO')
      AND fol.customer_id IS NOT NULL
      AND fol.order_date <= DATE '2026-03-31'
    GROUP BY fol.customer_id
),
rfm_scored AS (
    SELECT
        customer_id,
        recency_days,
        frequency_orders,
        monetary_inr,
        NTILE(5) OVER (ORDER BY recency_days DESC) AS r_score,
        NTILE(5) OVER (ORDER BY frequency_orders ASC, customer_id ASC) AS f_score,
        NTILE(5) OVER (ORDER BY monetary_inr ASC, customer_id ASC) AS m_score
    FROM rfm_base
),
rfm_labeled AS (
    SELECT
        customer_id,
        recency_days,
        frequency_orders,
        monetary_inr,
        r_score,
        f_score,
        m_score,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champions'
            WHEN r_score >= 3 AND f_score >= 3 THEN 'Loyal'
            WHEN r_score <= 2 AND f_score >= 3 AND m_score >= 3 THEN 'At risk'
            WHEN r_score <= 2 AND f_score <= 2 THEN 'Lost'
            ELSE 'Promising / Occasional'
        END AS rfm_segment
    FROM rfm_scored
)
SELECT
    rfm_segment,
    COUNT(*) AS customer_count,
    ROUND(COUNT(*) * 100.0 / NULLIF(SUM(COUNT(*)) OVER (), 0), 2) AS pct_of_customers,
    ROUND(AVG(recency_days), 1) AS avg_recency_days,
    ROUND(AVG(frequency_orders), 2) AS avg_frequency_orders,
    ROUND(SUM(monetary_inr) / 100000, 2) AS net_sales_lakh,
    ROUND(
        SUM(monetary_inr) * 100.0 / NULLIF(SUM(SUM(monetary_inr)) OVER (), 0),
        2
    ) AS pct_of_net_sales
FROM rfm_labeled
GROUP BY rfm_segment
ORDER BY net_sales_lakh DESC, customer_count DESC;
-- =========================================================
-- Q20: RFM segmentation (recency as of 2026-03-31, frequency,
--      monetary) with NTILE(5) and segment labels
--
-- Quick Ref - RFM & NTILE(5):
--   * R (Recency): Days from last valid order to 2026-03-31;
--     lower days = more recent = higher score (5 = freshest).
--   * F (Frequency): Distinct valid orders per customer;
--     higher count = higher score (5 = most frequent).
--   * M (Monetary): Total net sales (excl. Cancelled/RTO);
--     higher spend = higher score (5 = highest spend).
--   * NTILE(5): Window function splitting sorted customers
--     into 5 roughly equal buckets (quintiles, scored 1-5).
--
-- Insight: Champions (882 customers, 18.35%) drive 45.09% of
-- net sales (₹202.51 lakh, avg 31.7 days recency and 6.42
-- orders), while At risk buyers (587 customers, 12.21%) hold
-- ₹69.56 lakh (15.49% of net sales) with 2.99 avg orders but
-- 181.1 days since last order, making them a key win-back group.
-- =========================================================
-- ================================================
-- FILE: 04_advanced.sql
-- PROJECT: E-Commerce SQL Analysis
-- PURPOSE: Advanced SQL — CTEs, Window Functions,
--          Running Totals, and Cohort Analysis
-- AUTHOR: github.com/omega-cloud
-- ================================================

USE ecommerce_project;

-- ================================================
-- SECTION 1: CTE REWRITES
-- All 8 analysis queries rewritten using CTEs
-- Benefits: cleaner code, easier to debug,
-- calculations done once and reused
-- ================================================

-- CTE 1: Conversion Funnel
-- Counts calculated once in CTE, percentages
-- derived cleanly in outer query
WITH funnel AS (
    SELECT
        COUNT(DISTINCT CASE WHEN event_type = 'view' THEN user_id END) AS viewed,
        COUNT(DISTINCT CASE WHEN event_type = 'click' THEN user_id END) AS clicked,
        COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN user_id END) AS added_to_cart,
        COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN user_id END) AS purchased
    FROM user_events
)
SELECT
    viewed, clicked, added_to_cart, purchased,
    ROUND(clicked * 100.0 / viewed, 2) AS view_to_click_pct,
    ROUND(added_to_cart * 100.0 / clicked, 2) AS click_to_cart_pct,
    ROUND(purchased * 100.0 / added_to_cart, 2) AS cart_to_purchase_pct,
    ROUND(purchased * 100.0 / viewed, 2) AS overall_conversion_pct
FROM funnel;


-- CTE 2: Funnel Drop-off Analysis
-- Two chained CTEs — first calculates counts,
-- second calculates drop-offs, outer query
-- calculates percentages. Each layer is clean.
WITH stage_counts AS (
    SELECT
        COUNT(DISTINCT CASE WHEN event_type = 'view' THEN user_id END) AS viewed,
        COUNT(DISTINCT CASE WHEN event_type = 'click' THEN user_id END) AS clicked,
        COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN user_id END) AS added_to_cart,
        COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN user_id END) AS purchased
    FROM user_events
),
dropoffs AS (
    SELECT
        viewed, clicked, added_to_cart, purchased,
        viewed - clicked AS dropoff_view_to_click,
        clicked - added_to_cart AS dropoff_click_to_cart,
        added_to_cart - purchased AS dropoff_cart_to_purchase
    FROM stage_counts
)
SELECT
    ROUND(dropoff_view_to_click * 100.0 / viewed, 2) AS dropoff_view_to_click_pct,
    ROUND(dropoff_click_to_cart * 100.0 / clicked, 2) AS dropoff_click_to_cart_pct,
    ROUND(dropoff_cart_to_purchase * 100.0 / added_to_cart, 2) AS dropoff_cart_to_purchase_pct
FROM dropoffs;


-- CTE 3: Buyer Segment Conversion
WITH segment_cvr AS (
    SELECT
        u.primary_segment,
        COUNT(DISTINCT CASE WHEN ue.event_type = 'purchase' THEN ue.user_id END) AS purchases,
        ROUND(
            COUNT(DISTINCT CASE WHEN ue.event_type = 'purchase' THEN ue.user_id END) * 100.0 /
            COUNT(DISTINCT CASE WHEN ue.event_type = 'view' THEN ue.user_id END),
        2) AS conversion_rate
    FROM users u
    INNER JOIN user_events ue ON u.user_id = ue.user_id
    GROUP BY u.primary_segment
)
SELECT primary_segment, purchases, conversion_rate
FROM segment_cvr
ORDER BY purchases DESC, conversion_rate DESC;


-- CTE 4: Device Conversion Rate
WITH device_cvr AS (
    SELECT
        u.preferred_device,
        COUNT(DISTINCT u.user_id) AS total_users,
        COUNT(DISTINCT CASE WHEN ue.event_type = 'purchase' THEN ue.user_id END) AS purchases,
        ROUND(COUNT(DISTINCT CASE WHEN ue.event_type = 'purchase' THEN ue.user_id END) * 100.0 /
        COUNT(DISTINCT u.user_id), 2) AS conversion_rate
    FROM users u
    JOIN user_events ue ON u.user_id = ue.user_id
    GROUP BY u.preferred_device
)
SELECT preferred_device, total_users, purchases, conversion_rate
FROM device_cvr
ORDER BY conversion_rate DESC;


-- CTE 5: Top Advertised Products
WITH ad_purchases AS (
    SELECT
        a.product_id,
        a.ad_title,
        p.title AS product_name,
        p.price,
        p.stars,
        COUNT(*) AS total_purchases
    FROM ads a
    JOIN user_events ue ON a.product_id = ue.asin
    JOIN products p ON ue.asin = p.asin
    WHERE ue.event_type = 'purchase'
    GROUP BY a.product_id, a.ad_title, p.title, p.price, p.stars
)
SELECT * FROM ad_purchases
ORDER BY total_purchases DESC
LIMIT 10;


-- CTE 6: Best Seller Impact
WITH bestseller_cvr AS (
    SELECT
        p.isBestSeller,
        COUNT(DISTINCT ue.user_id) AS total_users,
        COUNT(DISTINCT CASE WHEN ue.event_type = 'purchase' THEN ue.user_id END) AS purchases,
        ROUND(
            COUNT(DISTINCT CASE WHEN ue.event_type = 'purchase' THEN ue.user_id END) * 100.0 /
            COUNT(DISTINCT ue.user_id),
        2) AS CVR
    FROM user_events ue
    JOIN products p ON ue.asin = p.asin
    GROUP BY p.isBestSeller
)
SELECT * FROM bestseller_cvr
ORDER BY CVR DESC;


-- CTE 7: Discount Impact
WITH discount_analysis AS (
    SELECT
        CASE
            WHEN p.discount_pct = 0 THEN 'No Discount'
            WHEN p.discount_pct < 20 THEN 'Low (0-20%)'
            WHEN p.discount_pct < 40 THEN 'Medium (20-40%)'
            ELSE 'High (40%+)'
        END AS discount_bucket,
        COUNT(*) AS total_purchases,
        ROUND(AVG(p.discount_pct), 2) AS avg_discount_pct,
        ROUND(AVG(p.price), 2) AS avg_price
    FROM user_events ue
    JOIN products p ON ue.asin = p.asin
    WHERE ue.event_type = 'purchase'
    GROUP BY discount_bucket
)
SELECT * FROM discount_analysis
ORDER BY total_purchases DESC;


-- CTE 8: Country Comparison
WITH country_cvr AS (
    SELECT
        u.country,
        COUNT(DISTINCT u.user_id) AS total_users,
        COUNT(DISTINCT CASE WHEN ue.event_type = 'purchase' THEN ue.user_id END) AS purchasers,
        ROUND(
            COUNT(DISTINCT CASE WHEN ue.event_type = 'purchase' THEN ue.user_id END) * 100.0 /
            COUNT(DISTINCT u.user_id),
        2) AS conversion_rate
    FROM users u
    JOIN user_events ue ON u.user_id = ue.user_id
    GROUP BY u.country
)
SELECT * FROM country_cvr
ORDER BY conversion_rate DESC;


-- ================================================
-- SECTION 2: WINDOW FUNCTIONS
-- ================================================

-- Window Function 1: RANK() and ROW_NUMBER()
-- Rank products by purchases within each category
-- ------------------------------------------------
-- RANK()      — tied products get same rank,
--               next rank is skipped (1,1,3)
-- ROW_NUMBER() — every row gets unique number
--               regardless of ties (1,2,3)
-- PARTITION BY — divides data into groups
--               like GROUP BY but keeps all rows
-- ------------------------------------------------
-- USE CASE: Find top performing products per
-- category for category-level reporting
-- ================================================

SELECT
    c.category_name,
    p.asin,
    p.title,
    COUNT(*) AS purchases,
    RANK() OVER (PARTITION BY c.id ORDER BY COUNT(*) DESC) AS rank_in_category,
    ROW_NUMBER() OVER (PARTITION BY c.id ORDER BY COUNT(*) DESC) AS row_num_in_category
FROM categories c
JOIN products p ON c.id = p.category_id
JOIN user_events ue ON p.asin = ue.asin
WHERE ue.event_type = 'purchase'
GROUP BY c.id, c.category_name, p.asin, p.title
ORDER BY c.category_name, rank_in_category
LIMIT 20;


-- Window Function 2: LAG()
-- Month over month purchase growth analysis
-- ------------------------------------------------
-- LAG() looks at the previous row's value
-- LAG(column) OVER (ORDER BY date) returns the
-- value from the row immediately before
-- January has no previous row so returns NULL
-- ------------------------------------------------
-- RESULT:
-- Jan  2,054  —       —       —
-- Feb  1,783  2,054  -271   -13.19%  (biggest drop)
-- Mar  2,077  1,783  +294   +16.49%  (strongest recovery)
-- Apr  1,978  2,077   -99    -4.77%
-- May  1,999  1,978   +21    +1.06%
-- Jun  1,978  1,999   -21    -1.05%
-- Jul  2,054  1,978   +76    +3.84%
-- Aug  1,910  2,054  -144    -7.01%
--
-- INSIGHT: Purchases stable between 1,783-2,077.
-- No clear seasonal trend in this 8-month window.
-- February biggest drop, March strongest recovery.
-- ================================================

WITH monthly_purchases AS (
    SELECT
        event_month,
        COUNT(*) AS total_purchases
    FROM user_events
    WHERE event_type = 'purchase'
    GROUP BY event_month
)
SELECT
    event_month,
    total_purchases,
    LAG(total_purchases) OVER (ORDER BY event_month) AS prev_month_purchases,
    total_purchases - LAG(total_purchases) OVER (ORDER BY event_month) AS month_over_month_change,
    ROUND(
        (total_purchases - LAG(total_purchases) OVER (ORDER BY event_month)) * 100.0 /
        LAG(total_purchases) OVER (ORDER BY event_month),
    2) AS growth_pct
FROM monthly_purchases
ORDER BY event_month;


-- Window Function 3: SUM() OVER — Running Total
-- Cumulative purchases growing month by month
-- ------------------------------------------------
-- SUM() OVER (ORDER BY date) adds all previous
-- rows to the current row as it moves forward
-- ------------------------------------------------
-- RESULT:
-- Jan  2,054   2,054  cumulative
-- Feb  1,783   3,837
-- Mar  2,077   5,914
-- Apr  1,978   7,892
-- May  1,999   9,891
-- Jun  1,978  11,869
-- Jul  2,054  13,923
-- Aug  1,910  15,833  total purchases
--
-- INSIGHT: Steady consistent growth each month.
-- Total of 15,833 purchases over 8 months.
-- Average ~1,979 purchases per month.
-- ================================================

WITH monthly AS (
    SELECT
        event_month,
        MONTHNAME(event_timestamp) AS month_name,
        COUNT(*) AS purchases
    FROM user_events
    WHERE event_type = 'purchase'
    GROUP BY event_month, MONTHNAME(event_timestamp)
)
SELECT
    event_month,
    month_name,
    purchases,
    SUM(purchases) OVER (ORDER BY event_month) AS cumulative_total
FROM monthly
ORDER BY event_month;


-- ================================================
-- SECTION 3: COHORT ANALYSIS
-- Purpose: Track repeat purchase behaviour by
--          first purchase month (cohort)
-- Tables:  user_events
-- ------------------------------------------------
-- HOW IT WORKS:
-- Step 1: Find each user's FIRST purchase month
--         → that month is their cohort label
-- Step 2: Join back to ALL their purchases
--         → calculate months since first purchase
-- Step 3: Pivot into grid — count unique users
--         who purchased at each time interval
-- ------------------------------------------------
-- RESULT:
-- Cohort  Size   M0     M1    M2    M3    M4
-- Jan     1,666  1,666  505   584   550   555
-- Feb       989    989  310   344   333   317
-- Mar       760    760  264   258   261   262
-- Apr       470    470  154   158   149   119
-- May       335    335  109   113   102     0
-- Jun       220    220   65    79     0     0
-- Jul       163    163   58     0     0     0
-- Aug        99     99    0     0     0     0
--
-- Note: 0 = data not available yet (cohort hasn't
-- had time to return — normal staircase pattern)
--
-- INSIGHT: ~30% of users returned to purchase in
-- the month after their first purchase. Retention
-- remains stable across months 1-4 for early
-- cohorts — a loyal repeat buyer segment exists.
-- August cohort shows no return data as the
-- dataset ends in August 2025.
-- ================================================

WITH first_purchase AS (
    -- Step 1: Find each user's cohort (first purchase month)
    SELECT
        user_id,
        MIN(event_month) AS cohort_month
    FROM user_events
    WHERE event_type = 'purchase'
    GROUP BY user_id
),
cohort_purchases AS (
    -- Step 2: Join all purchases, calculate months since first
    SELECT
        f.user_id,
        f.cohort_month,
        ue.event_month AS purchase_month,
        ue.event_month - f.cohort_month AS months_since_first
    FROM first_purchase f
    JOIN user_events ue ON f.user_id = ue.user_id
    WHERE ue.event_type = 'purchase'
)
-- Step 3: Pivot into cohort retention grid
SELECT
    cohort_month,
    COUNT(DISTINCT user_id) AS cohort_size,
    COUNT(DISTINCT CASE WHEN months_since_first = 0 THEN user_id END) AS month_0,
    COUNT(DISTINCT CASE WHEN months_since_first = 1 THEN user_id END) AS month_1,
    COUNT(DISTINCT CASE WHEN months_since_first = 2 THEN user_id END) AS month_2,
    COUNT(DISTINCT CASE WHEN months_since_first = 3 THEN user_id END) AS month_3,
    COUNT(DISTINCT CASE WHEN months_since_first = 4 THEN user_id END) AS month_4
FROM cohort_purchases
GROUP BY cohort_month
ORDER BY cohort_month;

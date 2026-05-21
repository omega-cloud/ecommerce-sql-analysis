-- ================================================
-- FILE: 03_analysis.sql
-- PROJECT: E-Commerce SQL Analysis
-- PURPOSE: 8 core business questions answered
--          using MySQL queries
-- AUTHOR: github.com/omega-cloud
-- DATASET: 2.3M rows across 7 tables
--          Jan 2025 - Aug 2025 (8 months)
-- NOTE: Synthetic data with uniform event distribution.
--       CVRs reflect this. Query structures are
--       designed for real production data.
-- ================================================

USE ecommerce_project;

-- ================================================
-- QUERY 1: User-Level Conversion Funnel
-- Purpose: Track unique users through each stage
--          of the purchase funnel
-- Tables:  user_events
-- ------------------------------------------------
-- RESULT:
-- Viewed        4,680 users
-- Clicked       4,729 users
-- Added to Cart 4,704 users
-- Purchased     4,702 users
--
-- View to Click    101.05%
-- Click to Cart     99.47%
-- Cart to Purchase  99.96%
-- Overall CVR      100.47%
--
-- INSIGHT: Near 100% conversion is expected for
-- synthetic data with uniform event distribution.
-- In real ecommerce: view-to-click 40-60%,
-- overall CVR 2-5%. The user-level approach using
-- COUNT DISTINCT user_id is more meaningful than
-- counting raw events as it tracks unique users.
-- ================================================

SELECT
    COUNT(DISTINCT CASE WHEN event_type = 'view' THEN user_id END) AS viewed,
    COUNT(DISTINCT CASE WHEN event_type = 'click' THEN user_id END) AS clicked,
    COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN user_id END) AS added_to_cart,
    COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN user_id END) AS purchased,
    ROUND(COUNT(DISTINCT CASE WHEN event_type = 'click' THEN user_id END) * 100.0 /
    COUNT(DISTINCT CASE WHEN event_type = 'view' THEN user_id END), 2) AS view_to_click_pct,
    ROUND(COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN user_id END) * 100.0 /
    COUNT(DISTINCT CASE WHEN event_type = 'click' THEN user_id END), 2) AS click_to_cart_pct,
    ROUND(COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN user_id END) * 100.0 /
    COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN user_id END), 2) AS cart_to_purchase_pct,
    ROUND(COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN user_id END) * 100.0 /
    COUNT(DISTINCT CASE WHEN event_type = 'view' THEN user_id END), 2) AS overall_conversion_pct
FROM user_events;


-- ================================================
-- QUERY 2: Funnel Drop-off Analysis
-- Purpose: Identify where users abandon the funnel
-- Tables:  user_events
-- ------------------------------------------------
-- RESULT:
-- View to Click     drop-off: -49 users (-1.05%)
-- Click to Cart     drop-off:  25 users  (0.53%)
-- Cart to Purchase  drop-off:   2 users  (0.04%)
--
-- INSIGHT: Biggest real drop-off at Click to Cart
-- (25 users, 0.53%). Cart to Purchase is nearly
-- perfect (only 2 users lost). Negative drop-off
-- at View to Click is a synthetic data artefact.
-- In real ecommerce, Cart to Purchase drop-off
-- is typically 30-40% and is the most critical
-- stage to optimise through cart abandonment
-- emails and retargeting campaigns.
-- ================================================

SELECT
    COUNT(DISTINCT CASE WHEN event_type = 'view' THEN user_id END) AS viewed,
    COUNT(DISTINCT CASE WHEN event_type = 'click' THEN user_id END) AS clicked,
    COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN user_id END) AS added_to_cart,
    COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN user_id END) AS purchased,
    COUNT(DISTINCT CASE WHEN event_type = 'view' THEN user_id END) -
    COUNT(DISTINCT CASE WHEN event_type = 'click' THEN user_id END) AS dropoff_view_to_click,
    COUNT(DISTINCT CASE WHEN event_type = 'click' THEN user_id END) -
    COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN user_id END) AS dropoff_click_to_cart,
    COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN user_id END) -
    COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN user_id END) AS dropoff_cart_to_purchase,
    ROUND((COUNT(DISTINCT CASE WHEN event_type = 'view' THEN user_id END) -
    COUNT(DISTINCT CASE WHEN event_type = 'click' THEN user_id END)) * 100.0 /
    COUNT(DISTINCT CASE WHEN event_type = 'view' THEN user_id END), 2) AS dropoff_view_to_click_pct,
    ROUND((COUNT(DISTINCT CASE WHEN event_type = 'click' THEN user_id END) -
    COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN user_id END)) * 100.0 /
    COUNT(DISTINCT CASE WHEN event_type = 'click' THEN user_id END), 2) AS dropoff_click_to_cart_pct,
    ROUND((COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN user_id END) -
    COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN user_id END)) * 100.0 /
    COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN user_id END), 2) AS dropoff_cart_to_purchase_pct
FROM user_events;


-- ================================================
-- QUERY 3: Buyer Segment Conversion Analysis
-- Purpose: Which buyer segment converts best?
-- Tables:  users, user_events
-- ------------------------------------------------
-- RESULT: Run query for full segment breakdown.
-- CVR calculated as purchases / views per segment.
--
-- INSIGHT: Conversion rates vary across buyer
-- segments. Segments with higher purchase counts
-- represent larger user bases. CVR comparison
-- reveals which segments are most efficient at
-- converting views to purchases — useful for
-- deciding where to focus ad spend and targeting.
-- ================================================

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
ORDER BY purchases DESC, conversion_rate DESC;


-- ================================================
-- QUERY 4: Device Conversion Rate
-- Purpose: Which device has the highest CVR?
-- Tables:  users, user_events
-- ------------------------------------------------
-- RESULT:
-- Device    Total Users   Purchasers   CVR
-- Tablet    1,670         1,579        94.55%
-- Desktop   1,634         1,541        94.31%
-- Mobile    1,676         1,563        93.26%
--
-- INSIGHT: Tablet converts best, mobile lowest.
-- Gap is small in synthetic data (1.29%) but in
-- real ecommerce mobile converts at 2-3% vs
-- desktop 4-5%. Pattern is consistent with
-- industry data — mobile users browse more and
-- purchase less due to smaller screens and
-- checkout friction. Key recommendation:
-- invest in mobile UX to close the gap.
-- ================================================

SELECT
    u.preferred_device,
    COUNT(DISTINCT u.user_id) AS total_users,
    COUNT(DISTINCT CASE WHEN ue.event_type = 'purchase' THEN ue.user_id END) AS purchases,
    ROUND(COUNT(DISTINCT CASE WHEN ue.event_type = 'purchase' THEN ue.user_id END) * 100.0 /
    COUNT(DISTINCT u.user_id), 2) AS conversion_rate
FROM users u
JOIN user_events ue ON u.user_id = ue.user_id
GROUP BY u.preferred_device
ORDER BY conversion_rate DESC;


-- ================================================
-- QUERY 5: Top Advertised Products by Purchases
-- Purpose: Which advertised products drove most
--          purchases?
-- Tables:  user_events, ads, products
-- ------------------------------------------------
-- RESULT (top 3):
-- Zerodis Boiler Water Thermostat  $24.57  0 stars  4 purchases
-- ecobee Smart Si Thermostat       $129.99 4 stars  4 purchases
-- Smart Radiators Thermostat       $32.49  0 stars  3 purchases
--
-- INSIGHT: Smart Home Thermostats appear 3 times
-- in top 5 — strong ad-to-purchase conversion in
-- this category. Products with ZERO star ratings
-- still drove purchases via ad exposure alone.
-- Ad copy quality matters more than social proof
-- for some categories. Price range $13.99-$220.50
-- shows ads drive conversions across all price points.
-- ================================================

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
ORDER BY total_purchases DESC
LIMIT 10;


-- ================================================
-- QUERY 6: Best Seller Impact on Conversion
-- Purpose: Do best seller products convert better?
-- Tables:  user_events, products
-- ------------------------------------------------
-- RESULT:
-- isBestSeller   Total Users   Purchases   CVR
-- 0 (No)         5,000         4,695       93.90%
-- 1 (Yes)        360           105         29.17%
--
-- INSIGHT: Best sellers show lower CVR (29.17%)
-- but this is a sample size issue, not a quality
-- issue. Best sellers had only 360 interactions
-- vs 5,000 for non-best sellers because they
-- represent a tiny fraction of the 1.4M catalog.
-- Full funnel breakdown shows:
-- Non-best sellers: view 93.44%, purchase 93.90%
-- Best sellers:     view 22.78%, purchase 29.17%
-- Conclusion: low reach, not low conversion
-- quality, explains the CVR difference.
-- ================================================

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
ORDER BY CVR DESC;


-- ================================================
-- QUERY 7: Discount Impact on Purchases
-- Purpose: Does higher discount = more purchases?
-- Tables:  user_events, products
-- ------------------------------------------------
-- RESULT:
-- Discount Level    Purchases   Avg Discount   Avg Price
-- No Discount       12,049      0.00%          $45.96
-- Low (0-20%)        2,097      11.14%         $45.94
-- Medium (20-40%)    1,261      27.87%         $40.37
-- High (40%+)          426      49.30%         $32.49
--
-- INSIGHT: 76% of purchases (12,049) came from
-- non-discounted products. This is catalog
-- composition effect — most products have no
-- list price set so they fall into No Discount.
-- Among discounted products: low discounts (0-20%)
-- drive 5x more purchases than heavy discounts
-- (40%+). Deeply discounted items have lower
-- avg prices suggesting they are lower-value
-- products. Price sensitivity is NOT the primary
-- purchase driver in this dataset.
-- ================================================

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
ORDER BY total_purchases DESC;


-- ================================================
-- QUERY 8: Purchase Behaviour by Country
-- Purpose: How does purchase behaviour differ
--          across 5 countries?
-- Tables:  users, user_events
-- ------------------------------------------------
-- RESULT:
-- Country   Total Users   Purchasers   CVR
-- UK        1,031         974          94.47%
-- AU        1,023         965          94.33%
-- CA        980           921          93.98%
-- IN        987           925          93.72%
-- US        959           898          93.64%
--
-- INSIGHT: UK converts best (94.47%), US lowest
-- (93.64%). Difference across all 5 countries
-- is less than 1% — geography alone is not a
-- strong purchase differentiator in this dataset.
-- All countries have roughly equal user counts
-- (~1,000 each) reflecting synthetic generation.
-- In real data, country differences would be more
-- pronounced due to cultural, economic, and
-- seasonal factors.
-- ================================================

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
ORDER BY conversion_rate DESC;

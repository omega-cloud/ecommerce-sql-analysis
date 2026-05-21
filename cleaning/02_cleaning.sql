-- ================================================
-- FILE: 02_cleaning.sql
-- PROJECT: E-Commerce SQL Analysis
-- PURPOSE: Data quality checks, cleaning, and enrichment
--          across all 7 tables before analysis begins
-- AUTHOR: github.com/omega-cloud
-- ================================================

USE ecommerce_project;

-- ================================================
-- SECTION 1: PRODUCTS TABLE
-- ================================================

-- STEP 1: Business Logic Checks
-- These checks validate that values make sense
-- from a business perspective before any cleaning

-- 1a. Any stars greater than 5? (impossible value)
SELECT COUNT(*) AS impossible_stars
FROM products 
WHERE stars > 5; 
-- Result: 0 — clean

-- 1b. Any negative prices? (impossible value)
SELECT COUNT(*) AS negative_prices
FROM products
WHERE price < 0;
-- Result: 0 — clean

-- 1c. Any listPrice LOWER than actual price?
-- Note: listPrice = original MSRP, price = current selling price
-- If listPrice < price, product sells ABOVE its original price
SELECT COUNT(*) AS inverted_prices
FROM products
WHERE listPrice > 0 AND listPrice < price;
-- Result: 451 rows found

-- Investigating the 451 inverted price rows
SELECT asin, title, price, listPrice, 
       (price - listPrice) AS difference
FROM products
WHERE listPrice > 0 AND listPrice < price
ORDER BY difference DESC
LIMIT 10;
-- DECISION: Keep these rows — they are discontinued/collectible items
-- (mostly old video games) where third party sellers price above MSRP.
-- This is valid Amazon marketplace behaviour, not dirty data.
-- These rows will be excluded from discount analysis queries.

-- 1d. Any negative reviews? (impossible value)
SELECT COUNT(*) AS negative_reviews
FROM products
WHERE reviews < 0;
-- Result: 0 — clean

-- 1e. Any negative boughtInLastMonth? (impossible value)
SELECT COUNT(*) AS negative_bought
FROM products
WHERE boughtInLastMonth < 0;
-- Result: 0 — clean

-- ------------------------------------------------
-- STEP 2: NULL Checks on Products
-- ------------------------------------------------
SELECT 
    COUNT(*) AS total_rows,
    SUM(CASE WHEN asin IS NULL THEN 1 ELSE 0 END) AS null_asin,
    SUM(CASE WHEN title IS NULL THEN 1 ELSE 0 END) AS null_title,
    SUM(CASE WHEN stars IS NULL THEN 1 ELSE 0 END) AS null_stars,
    SUM(CASE WHEN reviews IS NULL THEN 1 ELSE 0 END) AS null_reviews,
    SUM(CASE WHEN price IS NULL THEN 1 ELSE 0 END) AS null_price,
    SUM(CASE WHEN listPrice IS NULL THEN 1 ELSE 0 END) AS null_listprice,
    SUM(CASE WHEN category_id IS NULL THEN 1 ELSE 0 END) AS null_category,
    SUM(CASE WHEN isBestSeller IS NULL THEN 1 ELSE 0 END) AS null_bestseller,
    SUM(CASE WHEN boughtInLastMonth IS NULL THEN 1 ELSE 0 END) AS null_bought
FROM products;
-- Result: Zero nulls across all columns

-- ------------------------------------------------
-- STEP 3: Actual Cleaning on Products
-- ------------------------------------------------

-- 3a. Delete the 1 null title row (unusable without a product name)
SET FOREIGN_KEY_CHECKS = 0;
SET SQL_SAFE_UPDATES = 0;
DELETE FROM products WHERE title IS NULL;
SET FOREIGN_KEY_CHECKS = 1;

-- 3b. Trim whitespace from product titles
UPDATE products SET title = TRIM(title);
SET SQL_SAFE_UPDATES = 1;

-- 3c. Verify row count after cleaning
SELECT COUNT(*) FROM products;
-- Expected: 1,426,325 rows

-- ------------------------------------------------
-- STEP 4: Data Enrichment on Products
-- Adding calculated columns for easier analysis
-- ------------------------------------------------

-- 4a. Add new discount columns
ALTER TABLE products
ADD COLUMN discount_amount DECIMAL(10,2),
ADD COLUMN discount_pct DECIMAL(5,2),
ADD COLUMN is_discounted TINYINT(1);

-- 4b. Populate discount columns
SET SQL_SAFE_UPDATES = 0;

UPDATE products
SET 
    -- Dollar amount of discount
    discount_amount = CASE 
        WHEN listPrice > price THEN ROUND(listPrice - price, 2)
        ELSE 0 
    END,
    -- Discount as a percentage of original price
    discount_pct = CASE 
        WHEN listPrice > price THEN ROUND((listPrice - price) / listPrice * 100, 2)
        ELSE 0 
    END,
    -- Binary flag: 1 = discounted, 0 = not discounted
    is_discounted = CASE 
        WHEN listPrice > price THEN 1
        ELSE 0 
    END;

SET SQL_SAFE_UPDATES = 1;

-- 4c. Verify enrichment
SELECT asin, price, listPrice, discount_amount, discount_pct, is_discounted
FROM products
WHERE listPrice > price
LIMIT 5;


-- ================================================
-- SECTION 2: USER_EVENTS TABLE
-- ================================================

-- STEP 1: Business Logic Checks

-- 2a. Check for invalid event types (should only be 4 types)
SELECT event_type, COUNT(*) AS count
FROM user_events
GROUP BY event_type;
-- Expected: view, click, add_to_cart, purchase only

-- 2b. NULL check on critical columns
SELECT 
    SUM(CASE WHEN event_id IS NULL THEN 1 ELSE 0 END) AS null_event_id,
    SUM(CASE WHEN user_id IS NULL THEN 1 ELSE 0 END) AS null_user_id,
    SUM(CASE WHEN asin IS NULL THEN 1 ELSE 0 END) AS null_asin,
    SUM(CASE WHEN event_type IS NULL THEN 1 ELSE 0 END) AS null_event_type,
    SUM(CASE WHEN event_timestamp IS NULL THEN 1 ELSE 0 END) AS null_timestamp
FROM user_events;
-- Result: Zero nulls

-- 2c. Verify date range makes sense
SELECT MIN(event_timestamp), MAX(event_timestamp)
FROM user_events;
-- Result: 2025-01-01 to 2025-08-30 (8 months of data)

-- ------------------------------------------------
-- STEP 2: Data Enrichment on user_events
-- Adding time-based columns for trend analysis
-- ------------------------------------------------

-- 2d. Add new time columns
ALTER TABLE user_events
ADD COLUMN event_date DATE,
ADD COLUMN event_month INT,
ADD COLUMN event_hour INT;

-- 2e. Populate time columns
SET SQL_SAFE_UPDATES = 0;

UPDATE user_events
SET
    event_date = DATE(event_timestamp),   -- Date only, no time
    event_month = MONTH(event_timestamp), -- Month number (1-8)
    event_hour = HOUR(event_timestamp);   -- Hour of day (0-23)

SET SQL_SAFE_UPDATES = 1;

-- 2f. Verify enrichment
SELECT event_timestamp, event_date, event_month, event_hour
FROM user_events
LIMIT 5;


-- ================================================
-- SECTION 3: USERS TABLE
-- ================================================

-- STEP 1: Consistency checks on categorical columns
-- Looking for mixed casing, typos, or inconsistent values

SELECT gender, COUNT(*) FROM users GROUP BY gender;
-- Expected: Male, Female, Other only

SELECT country, COUNT(*) FROM users GROUP BY country;
-- Expected: UK, IN, CA, AU, US only

SELECT age_group, COUNT(*) FROM users GROUP BY age_group;
-- Expected: 18-24, 25-34, 35-44, 45-54, 55+ only

SELECT preferred_device, COUNT(*) FROM users GROUP BY preferred_device;
-- Expected: desktop, mobile, tablet only

-- STEP 2: NULL check
SELECT
    SUM(CASE WHEN user_id IS NULL THEN 1 ELSE 0 END) AS null_user_id,
    SUM(CASE WHEN age_group IS NULL THEN 1 ELSE 0 END) AS null_age_group,
    SUM(CASE WHEN gender IS NULL THEN 1 ELSE 0 END) AS null_gender,
    SUM(CASE WHEN country IS NULL THEN 1 ELSE 0 END) AS null_country,
    SUM(CASE WHEN preferred_device IS NULL THEN 1 ELSE 0 END) AS null_device,
    SUM(CASE WHEN primary_segment IS NULL THEN 1 ELSE 0 END) AS null_segment
FROM users;
-- Result: Zero nulls, all categorical values consistent


-- ================================================
-- SECTION 4: REMAINING TABLES
-- categories, category_segment_mapping, ads
-- ================================================

-- Categories — NULL check
SELECT COUNT(*) AS total, 
    SUM(CASE WHEN id IS NULL THEN 1 ELSE 0 END) AS null_id,
    SUM(CASE WHEN category_name IS NULL THEN 1 ELSE 0 END) AS null_name
FROM categories;
-- Result: 248 rows, zero nulls

-- Category segment mapping — NULL check
SELECT COUNT(*) AS total,
    SUM(CASE WHEN id IS NULL THEN 1 ELSE 0 END) AS null_id,
    SUM(CASE WHEN primary_segment IS NULL THEN 1 ELSE 0 END) AS null_primary,
    SUM(CASE WHEN secondary_segments IS NULL THEN 1 ELSE 0 END) AS null_secondary
FROM category_segment_mapping;
-- Note: 3 rows have null secondary_segments (Data Storage, Ironing Products,
-- Legacy Systems) — these categories only have one buyer segment so NULL is
-- the correct value here, not missing data.

-- Ads — NULL check
SELECT COUNT(*) AS total,
    SUM(CASE WHEN ad_id IS NULL THEN 1 ELSE 0 END) AS null_ad_id,
    SUM(CASE WHEN product_id IS NULL THEN 1 ELSE 0 END) AS null_product_id,
    SUM(CASE WHEN category_id IS NULL THEN 1 ELSE 0 END) AS null_category_id
FROM ads;
-- Result: 427,765 rows, zero nulls


-- ================================================
-- CLEANING COMPLETE
-- Summary of decisions made:
-- 1. Deleted 1 null title row in products
-- 2. Trimmed whitespace from product titles
-- 3. Kept 451 inverted price rows (valid marketplace data)
-- 4. Kept price=0 rows (valid Amazon listings)
-- 5. Kept stars=0 rows (products with no ratings yet)
-- 6. Kept 3 null secondary_segments in category_segment_mapping
-- 7. Added discount_amount, discount_pct, is_discounted to products
-- 8. Added event_date, event_month, event_hour to user_events
-- ================================================

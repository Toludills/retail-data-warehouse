-- ================================================================
--  RETAIL DATA WAREHOUSE — ADVANCED SQL ANALYTICS
--  Database: PostgreSQL | Schema: retail
--  Dataset: 22,847 orders | 2,000 customers | 48 products
--  Period: 2021–2024
-- ================================================================
--
-- CONCEPTS DEMONSTRATED:
--   CTEs (Common Table Expressions)   — organise complex logic
--   Window Functions                  — calculations across rows
--   RANK / DENSE_RANK / ROW_NUMBER    — ranking within groups
--   LAG / LEAD                        — access previous/next rows
--   NTILE                             — divide into percentile buckets
--   Rolling Aggregations              — moving averages/totals
--   Subqueries                        — nested SELECT statements
--   CASE WHEN                         — conditional logic
--   DATE_TRUNC / EXTRACT              — date manipulation
--   HAVING                            — filter aggregated results
--   Self-Joins                        — join a table to itself
-- ================================================================


-- ================================================================
-- SECTION 1: BUSINESS OVERVIEW KPIs
-- ================================================================

-- 1.1 Annual Business Summary
-- ---------------------------------------------------------------
-- DATE_TRUNC rounds a date down to the nearest year/month/week.
-- FILTER is a PostgreSQL-specific way to apply a condition
-- inside an aggregate function — cleaner than CASE WHEN.

SELECT
    EXTRACT(YEAR FROM o.order_date)::INT                            AS year,
    COUNT(DISTINCT o.order_id)                                      AS total_orders,
    COUNT(DISTINCT o.customer_id)                                   AS unique_customers,
    SUM(o.revenue)                                                  AS gross_revenue,
    SUM(o.profit)                                                   AS gross_profit,
    ROUND(SUM(o.profit) / NULLIF(SUM(o.revenue), 0) * 100, 1)      AS profit_margin_pct,
    ROUND(AVG(o.revenue), 2)                                        AS avg_order_value,
    COUNT(DISTINCT o.order_id) FILTER (WHERE o.status = 'Returned') AS returns,
    COUNT(DISTINCT o.order_id) FILTER (WHERE o.status = 'Cancelled') AS cancellations
FROM retail.fact_orders o
GROUP BY year
ORDER BY year;


-- 1.2 Year-over-Year Revenue Growth
-- ---------------------------------------------------------------
-- LAG() looks back at the previous row's value.
-- Here, partitioned by nothing (whole result set ordered by year)
-- so it simply fetches the previous year's revenue.
-- This lets us calculate % growth without a self-join.

WITH yearly_revenue AS (
    SELECT
        EXTRACT(YEAR FROM order_date)::INT  AS year,
        SUM(revenue)                        AS revenue
    FROM retail.fact_orders
    WHERE status = 'Completed'
    GROUP BY year
)
SELECT
    year,
    revenue,
    LAG(revenue) OVER (ORDER BY year)               AS prev_year_revenue,
    ROUND(
        (revenue - LAG(revenue) OVER (ORDER BY year))
        / NULLIF(LAG(revenue) OVER (ORDER BY year), 0) * 100
    , 1)                                             AS yoy_growth_pct
FROM yearly_revenue
ORDER BY year;


-- ================================================================
-- SECTION 2: TIME-SERIES & TREND ANALYSIS
-- ================================================================

-- 2.1 Monthly Revenue with 3-Month Rolling Average
-- ---------------------------------------------------------------
-- A rolling (moving) average smooths out noise in time series.
-- AVG(...) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)
-- means: average THIS row plus the 2 rows before it.
-- This reveals the underlying trend even when individual months spike.

WITH monthly AS (
    SELECT
        DATE_TRUNC('month', order_date)::DATE   AS month,
        SUM(revenue)                            AS revenue,
        COUNT(DISTINCT order_id)                AS orders
    FROM retail.fact_orders
    WHERE status = 'Completed'
    GROUP BY DATE_TRUNC('month', order_date)
)
SELECT
    month,
    revenue,
    orders,
    ROUND(AVG(revenue) OVER (
        ORDER BY month
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2)                                       AS rolling_3m_avg_revenue,
    SUM(revenue) OVER (
        PARTITION BY EXTRACT(YEAR FROM month)
        ORDER BY month
    )                                           AS ytd_revenue
FROM monthly
ORDER BY month;


-- 2.2 Revenue by Day of Week — Best Trading Days
-- ---------------------------------------------------------------
-- TO_CHAR extracts readable day/month names from dates.
-- ISODOW returns 1 (Monday) through 7 (Sunday) for sorting.

SELECT
    EXTRACT(ISODOW FROM order_date)::INT        AS day_num,
    TO_CHAR(order_date, 'Day')                  AS day_name,
    COUNT(DISTINCT order_id)                    AS orders,
    ROUND(SUM(revenue), 0)                      AS revenue,
    ROUND(AVG(revenue), 2)                      AS avg_order_value
FROM retail.fact_orders
WHERE status = 'Completed'
GROUP BY day_num, TO_CHAR(order_date, 'Day')
ORDER BY day_num;


-- 2.3 Quarter-over-Quarter Revenue Comparison
-- ---------------------------------------------------------------
-- CONCAT builds a readable label like "2023-Q2".
-- LAG with PARTITION BY year compares to the same quarter
-- in the prior year (year-over-year quarterly view).

WITH quarterly AS (
    SELECT
        EXTRACT(YEAR FROM order_date)::INT      AS year,
        EXTRACT(QUARTER FROM order_date)::INT   AS quarter,
        SUM(revenue)                            AS revenue
    FROM retail.fact_orders
    WHERE status = 'Completed'
    GROUP BY year, quarter
)
SELECT
    year,
    quarter,
    CONCAT(year, '-Q', quarter)                 AS period,
    revenue,
    LAG(revenue) OVER (
        PARTITION BY quarter ORDER BY year
    )                                           AS same_quarter_prev_year,
    ROUND(
        (revenue - LAG(revenue) OVER (PARTITION BY quarter ORDER BY year))
        / NULLIF(LAG(revenue) OVER (PARTITION BY quarter ORDER BY year),0) * 100
    , 1)                                        AS yoy_quarterly_growth_pct
FROM quarterly
ORDER BY year, quarter;


-- ================================================================
-- SECTION 3: PRODUCT & CATEGORY ANALYSIS
-- ================================================================

-- 3.1 Product Revenue Ranking with DENSE_RANK
-- ---------------------------------------------------------------
-- RANK() leaves gaps after ties (1,2,2,4).
-- DENSE_RANK() does not leave gaps (1,2,2,3).
-- ROW_NUMBER() always gives a unique number (1,2,3,4).
-- Here we rank products within their category by revenue.

WITH product_stats AS (
    SELECT
        p.category,
        p.product_name,
        p.brand,
        COUNT(DISTINCT o.order_id)              AS orders,
        SUM(o.quantity)                         AS units_sold,
        ROUND(SUM(o.revenue), 0)                AS revenue,
        ROUND(SUM(o.profit), 0)                 AS profit,
        ROUND(SUM(o.profit)/NULLIF(SUM(o.revenue),0)*100, 1) AS margin_pct
    FROM retail.fact_orders o
    JOIN retail.dim_product p USING (product_id)
    WHERE o.status = 'Completed'
    GROUP BY p.category, p.product_name, p.brand
)
SELECT
    category,
    product_name,
    brand,
    revenue,
    profit,
    margin_pct,
    DENSE_RANK() OVER (
        PARTITION BY category
        ORDER BY revenue DESC
    )                                           AS rank_in_category,
    ROUND(revenue * 100.0 / SUM(revenue) OVER (
        PARTITION BY category
    ), 1)                                       AS pct_of_category_revenue
FROM product_stats
ORDER BY category, rank_in_category;


-- 3.2 Pareto Analysis — Top 20% of Products Driving Revenue
-- ---------------------------------------------------------------
-- NTILE(5) divides all products into 5 equal buckets (quintiles).
-- Bucket 1 = top 20% by revenue. This proves the 80/20 rule.

WITH product_revenue AS (
    SELECT
        p.product_name,
        p.category,
        SUM(o.revenue)                          AS revenue
    FROM retail.fact_orders o
    JOIN retail.dim_product p USING (product_id)
    WHERE o.status = 'Completed'
    GROUP BY p.product_name, p.category
),
bucketed AS (
    SELECT *,
        NTILE(5) OVER (ORDER BY revenue DESC)   AS quintile
    FROM product_revenue
)
SELECT
    quintile,
    COUNT(*)                                    AS product_count,
    ROUND(SUM(revenue), 0)                      AS revenue,
    ROUND(SUM(revenue) * 100.0 / SUM(SUM(revenue)) OVER (), 1) AS revenue_pct
FROM bucketed
GROUP BY quintile
ORDER BY quintile;


-- 3.3 Category Contribution with Running Total
-- ---------------------------------------------------------------
-- SUM(...) OVER (ORDER BY ...) creates a cumulative running total.
-- This shows how quickly revenue accumulates across categories
-- when sorted highest to lowest.

WITH cat_rev AS (
    SELECT
        p.category,
        ROUND(SUM(o.revenue), 0)                AS revenue
    FROM retail.fact_orders o
    JOIN retail.dim_product p USING (product_id)
    WHERE o.status = 'Completed'
    GROUP BY p.category
)
SELECT
    category,
    revenue,
    ROUND(revenue * 100.0 / SUM(revenue) OVER (), 1)    AS revenue_pct,
    SUM(revenue) OVER (ORDER BY revenue DESC)            AS running_total,
    ROUND(SUM(revenue) OVER (ORDER BY revenue DESC) * 100.0
          / SUM(revenue) OVER (), 1)                     AS cumulative_pct
FROM cat_rev
ORDER BY revenue DESC;


-- ================================================================
-- SECTION 4: CUSTOMER ANALYTICS
-- ================================================================

-- 4.1 Customer Lifetime Value (CLV) Ranking
-- ---------------------------------------------------------------
-- CLV = total revenue generated by a customer over their lifetime.
-- PERCENT_RANK returns a value between 0 and 1 showing where
-- each customer falls relative to all others (0 = lowest, 1 = highest).

WITH customer_value AS (
    SELECT
        c.customer_id,
        c.first_name || ' ' || c.last_name       AS customer_name,
        c.segment,
        c.country,
        COUNT(DISTINCT o.order_id)               AS total_orders,
        SUM(o.revenue)                           AS lifetime_revenue,
        SUM(o.profit)                            AS lifetime_profit,
        MIN(o.order_date)                        AS first_order,
        MAX(o.order_date)                        AS last_order,
        MAX(o.order_date) - MIN(o.order_date)    AS customer_lifespan_days
    FROM retail.fact_orders o
    JOIN retail.dim_customer c USING (customer_id)
    WHERE o.status = 'Completed'
    GROUP BY c.customer_id, customer_name, c.segment, c.country
)
SELECT
    customer_name,
    segment,
    country,
    total_orders,
    ROUND(lifetime_revenue, 0)                   AS clv,
    ROUND(lifetime_profit, 0)                    AS lifetime_profit,
    customer_lifespan_days,
    ROUND(PERCENT_RANK() OVER (
        ORDER BY lifetime_revenue
    ) * 100, 1)                                  AS clv_percentile,
    DENSE_RANK() OVER (
        ORDER BY lifetime_revenue DESC
    )                                            AS clv_rank
FROM customer_value
ORDER BY clv_rank
LIMIT 20;


-- 4.2 Customer Segment Performance Comparison
-- ---------------------------------------------------------------
-- Compares Premium, Standard, and Budget segments across
-- multiple KPIs to justify segment-based marketing spend.

SELECT
    c.segment,
    COUNT(DISTINCT c.customer_id)               AS customers,
    COUNT(DISTINCT o.order_id)                  AS total_orders,
    ROUND(COUNT(DISTINCT o.order_id)::NUMERIC /
          COUNT(DISTINCT c.customer_id), 1)     AS orders_per_customer,
    ROUND(SUM(o.revenue), 0)                    AS total_revenue,
    ROUND(AVG(o.revenue), 2)                    AS avg_order_value,
    ROUND(SUM(o.revenue) / COUNT(DISTINCT c.customer_id), 0) AS revenue_per_customer,
    ROUND(SUM(o.profit) / NULLIF(SUM(o.revenue),0) * 100, 1) AS margin_pct
FROM retail.fact_orders o
JOIN retail.dim_customer c USING (customer_id)
WHERE o.status = 'Completed'
GROUP BY c.segment
ORDER BY revenue_per_customer DESC;


-- 4.3 New vs Returning Customer Revenue Split
-- ---------------------------------------------------------------
-- ROW_NUMBER() partitioned by customer_id and ordered by date
-- assigns 1 to each customer's first-ever order.
-- We use this to split revenue between new and returning customers.

WITH order_sequence AS (
    SELECT
        order_id,
        customer_id,
        order_date,
        revenue,
        ROW_NUMBER() OVER (
            PARTITION BY customer_id
            ORDER BY order_date
        )                                       AS order_seq
    FROM retail.fact_orders
    WHERE status = 'Completed'
),
classified AS (
    SELECT *,
        CASE WHEN order_seq = 1 THEN 'New Customer'
             ELSE 'Returning Customer' END      AS customer_type
    FROM order_sequence
)
SELECT
    EXTRACT(YEAR FROM order_date)::INT          AS year,
    customer_type,
    COUNT(DISTINCT customer_id)                 AS customers,
    COUNT(order_id)                             AS orders,
    ROUND(SUM(revenue), 0)                      AS revenue,
    ROUND(SUM(revenue) * 100.0 /
          SUM(SUM(revenue)) OVER (PARTITION BY EXTRACT(YEAR FROM order_date)), 1) AS revenue_pct
FROM classified
GROUP BY year, customer_type
ORDER BY year, customer_type;


-- 4.4 Purchase Frequency Distribution
-- ---------------------------------------------------------------
-- How many customers ordered once? Twice? 10+ times?
-- This tells us how loyal our customer base is.

WITH customer_orders AS (
    SELECT
        customer_id,
        COUNT(DISTINCT order_id)                AS order_count
    FROM retail.fact_orders
    WHERE status = 'Completed'
    GROUP BY customer_id
),
frequency_buckets AS (
    SELECT *,
        CASE
            WHEN order_count = 1  THEN '1 order (one-time)'
            WHEN order_count <= 3 THEN '2-3 orders'
            WHEN order_count <= 7 THEN '4-7 orders'
            WHEN order_count <= 15 THEN '8-15 orders'
            ELSE '16+ orders (loyal)'
        END                                     AS frequency_bucket
    FROM customer_orders
)
SELECT
    frequency_bucket,
    COUNT(*)                                    AS customers,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 1) AS pct_of_customers
FROM frequency_buckets
GROUP BY frequency_bucket
ORDER BY MIN(order_count);


-- ================================================================
-- SECTION 5: CHANNEL & GEOGRAPHY ANALYSIS
-- ================================================================

-- 5.1 Sales Channel Performance
-- ---------------------------------------------------------------

SELECT
    o.channel,
    COUNT(DISTINCT o.order_id)                  AS orders,
    COUNT(DISTINCT o.customer_id)               AS customers,
    ROUND(SUM(o.revenue), 0)                    AS revenue,
    ROUND(AVG(o.revenue), 2)                    AS avg_order_value,
    ROUND(SUM(o.revenue) * 100.0 /
          SUM(SUM(o.revenue)) OVER (), 1)       AS revenue_share_pct,
    ROUND(SUM(o.profit) / NULLIF(SUM(o.revenue),0) * 100, 1) AS margin_pct
FROM retail.fact_orders o
WHERE o.status = 'Completed'
GROUP BY o.channel
ORDER BY revenue DESC;


-- 5.2 Country Revenue with Rank and Running Total
-- ---------------------------------------------------------------

WITH country_rev AS (
    SELECT
        c.country,
        COUNT(DISTINCT o.order_id)              AS orders,
        COUNT(DISTINCT c.customer_id)           AS customers,
        ROUND(SUM(o.revenue), 0)                AS revenue
    FROM retail.fact_orders o
    JOIN retail.dim_customer c USING (customer_id)
    WHERE o.status = 'Completed'
    GROUP BY c.country
)
SELECT
    country,
    orders,
    customers,
    revenue,
    RANK() OVER (ORDER BY revenue DESC)         AS revenue_rank,
    ROUND(revenue * 100.0 / SUM(revenue) OVER (), 1) AS revenue_pct,
    ROUND(SUM(revenue) OVER (ORDER BY revenue DESC) * 100.0
          / SUM(revenue) OVER (), 1)            AS cumulative_pct
FROM country_rev
ORDER BY revenue_rank;


-- 5.3 Top Product per Country (Window Function in Subquery)
-- ---------------------------------------------------------------
-- A more advanced pattern: rank products within each country,
-- then filter to only the top-ranked product per country.

WITH product_country AS (
    SELECT
        c.country,
        p.product_name,
        p.category,
        ROUND(SUM(o.revenue), 0)                AS revenue,
        RANK() OVER (
            PARTITION BY c.country
            ORDER BY SUM(o.revenue) DESC
        )                                       AS rank_in_country
    FROM retail.fact_orders o
    JOIN retail.dim_customer c USING (customer_id)
    JOIN retail.dim_product  p USING (product_id)
    WHERE o.status = 'Completed'
    GROUP BY c.country, p.product_name, p.category
)
SELECT country, product_name, category, revenue
FROM product_country
WHERE rank_in_country = 1
ORDER BY revenue DESC;


-- ================================================================
-- SECTION 6: COHORT & RETENTION ANALYSIS
-- ================================================================

-- 6.1 Monthly Customer Cohort Retention
-- ---------------------------------------------------------------
-- A cohort is a group of customers who made their FIRST purchase
-- in the same month. We track how many return in subsequent months.
-- This is one of the most important metrics in subscription businesses.

WITH first_orders AS (
    -- Find each customer's first purchase month
    SELECT
        customer_id,
        DATE_TRUNC('month', MIN(order_date))::DATE  AS cohort_month
    FROM retail.fact_orders
    WHERE status = 'Completed'
    GROUP BY customer_id
),
order_months AS (
    -- Find all months each customer made a purchase
    SELECT DISTINCT
        o.customer_id,
        DATE_TRUNC('month', o.order_date)::DATE     AS order_month
    FROM retail.fact_orders o
    WHERE o.status = 'Completed'
),
cohort_data AS (
    SELECT
        f.cohort_month,
        o.order_month,
        -- Month number since joining: 0 = acquisition month, 1 = month after, etc.
        EXTRACT(YEAR FROM AGE(o.order_month, f.cohort_month)) * 12 +
        EXTRACT(MONTH FROM AGE(o.order_month, f.cohort_month)) AS months_since_join,
        COUNT(DISTINCT o.customer_id)               AS active_customers
    FROM first_orders f
    JOIN order_months o USING (customer_id)
    GROUP BY f.cohort_month, o.order_month, months_since_join
),
cohort_sizes AS (
    SELECT cohort_month, COUNT(DISTINCT customer_id) AS cohort_size
    FROM first_orders
    GROUP BY cohort_month
)
SELECT
    cd.cohort_month,
    cs.cohort_size,
    cd.months_since_join::INT,
    cd.active_customers,
    ROUND(cd.active_customers * 100.0 / cs.cohort_size, 1) AS retention_rate_pct
FROM cohort_data cd
JOIN cohort_sizes cs USING (cohort_month)
WHERE cd.months_since_join BETWEEN 0 AND 11
ORDER BY cd.cohort_month, cd.months_since_join;


-- 6.2 Average Retention Rate by Month Number
-- ---------------------------------------------------------------
-- Summarises the cohort table above into a single retention curve.
-- Month 0 should always be 100%. By month 6, what % remain?

WITH first_orders AS (
    SELECT customer_id,
           DATE_TRUNC('month', MIN(order_date))::DATE AS cohort_month
    FROM retail.fact_orders WHERE status='Completed' GROUP BY customer_id
),
order_months AS (
    SELECT DISTINCT customer_id,
           DATE_TRUNC('month', order_date)::DATE AS order_month
    FROM retail.fact_orders WHERE status='Completed'
),
cohort_data AS (
    SELECT f.cohort_month, o.order_month,
           EXTRACT(YEAR FROM AGE(o.order_month,f.cohort_month))*12 +
           EXTRACT(MONTH FROM AGE(o.order_month,f.cohort_month)) AS months_since_join,
           COUNT(DISTINCT o.customer_id) AS active_customers
    FROM first_orders f JOIN order_months o USING(customer_id)
    GROUP BY f.cohort_month, o.order_month, months_since_join
),
cohort_sizes AS (
    SELECT cohort_month, COUNT(DISTINCT customer_id) AS cohort_size
    FROM first_orders GROUP BY cohort_month
)
SELECT
    cd.months_since_join::INT,
    COUNT(DISTINCT cd.cohort_month)             AS cohorts_measured,
    ROUND(AVG(cd.active_customers * 100.0 / cs.cohort_size), 1) AS avg_retention_pct
FROM cohort_data cd JOIN cohort_sizes cs USING(cohort_month)
WHERE cd.months_since_join BETWEEN 0 AND 11
GROUP BY cd.months_since_join
ORDER BY cd.months_since_join;


-- ================================================================
-- SECTION 7: DISCOUNT ANALYSIS
-- ================================================================

-- 7.1 Impact of Discounts on Revenue and Margin
-- ---------------------------------------------------------------
-- Does discounting actually drive more revenue?
-- Or does it just erode margin without increasing volume?

SELECT
    CASE
        WHEN discount_pct = 0    THEN 'No Discount'
        WHEN discount_pct = 0.05 THEN '5% Discount'
        WHEN discount_pct = 0.10 THEN '10% Discount'
        WHEN discount_pct = 0.15 THEN '15% Discount'
        ELSE '20% Discount'
    END                                         AS discount_tier,
    COUNT(DISTINCT order_id)                    AS orders,
    SUM(quantity)                               AS units_sold,
    ROUND(AVG(revenue), 2)                      AS avg_order_value,
    ROUND(SUM(revenue), 0)                      AS total_revenue,
    ROUND(SUM(profit), 0)                       AS total_profit,
    ROUND(SUM(profit)/NULLIF(SUM(revenue),0)*100, 1) AS margin_pct
FROM retail.fact_orders
WHERE status = 'Completed'
GROUP BY discount_pct
ORDER BY discount_pct;


-- ================================================================
-- SECTION 8: EXECUTIVE SUMMARY (SINGLE QUERY)
-- ================================================================

-- 8.1 Full Business Health Check — one query, all key KPIs
-- ---------------------------------------------------------------
-- This is the type of query an analyst puts in a daily report.

SELECT
    (SELECT COUNT(DISTINCT order_id) FROM retail.fact_orders
     WHERE status='Completed')                  AS completed_orders,
    (SELECT COUNT(DISTINCT customer_id) FROM retail.fact_orders
     WHERE status='Completed')                  AS active_customers,
    (SELECT ROUND(SUM(revenue),0) FROM retail.fact_orders
     WHERE status='Completed')                  AS total_revenue,
    (SELECT ROUND(SUM(profit),0) FROM retail.fact_orders
     WHERE status='Completed')                  AS total_profit,
    (SELECT ROUND(SUM(profit)/SUM(revenue)*100,1) FROM retail.fact_orders
     WHERE status='Completed')                  AS overall_margin_pct,
    (SELECT ROUND(AVG(revenue),2) FROM retail.fact_orders
     WHERE status='Completed')                  AS avg_order_value,
    (SELECT COUNT(DISTINCT order_id) FROM retail.fact_orders
     WHERE status='Returned')                   AS returned_orders,
    (SELECT COUNT(DISTINCT order_id) FROM retail.fact_orders
     WHERE status='Cancelled')                  AS cancelled_orders,
    (SELECT category FROM retail.dim_product p
     JOIN retail.fact_orders o USING(product_id)
     WHERE o.status='Completed'
     GROUP BY category ORDER BY SUM(o.revenue) DESC LIMIT 1) AS top_category,
    (SELECT country FROM retail.dim_customer c
     JOIN retail.fact_orders o USING(customer_id)
     WHERE o.status='Completed'
     GROUP BY country ORDER BY SUM(o.revenue) DESC LIMIT 1) AS top_country;

-- ================================================================
-- END OF FILE
-- ================================================================
-- WINDOW FUNCTION QUICK REFERENCE:
--
--  ROW_NUMBER()  OVER (PARTITION BY x ORDER BY y)  — unique rank, no ties
--  RANK()        OVER (PARTITION BY x ORDER BY y)  — rank with gaps on ties
--  DENSE_RANK()  OVER (PARTITION BY x ORDER BY y)  — rank without gaps
--  NTILE(n)      OVER (ORDER BY y)                  — divide into n buckets
--  LAG(col, n)   OVER (ORDER BY y)                  — look n rows behind
--  LEAD(col, n)  OVER (ORDER BY y)                  — look n rows ahead
--  SUM(col)      OVER (ORDER BY y ROWS BETWEEN ...)  — rolling sum
--  AVG(col)      OVER (ORDER BY y ROWS BETWEEN ...)  — rolling average
--  PERCENT_RANK() OVER (ORDER BY y)                 — 0.0 to 1.0 position
--
-- FRAME CLAUSE OPTIONS:
--  ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW  — cumulative total
--  ROWS BETWEEN 2 PRECEDING AND CURRENT ROW          — 3-row rolling window
--  ROWS BETWEEN CURRENT ROW AND UNBOUNDED FOLLOWING  — reverse cumulative
-- ================================================================

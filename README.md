# 🏪 Retail Data Warehouse & Advanced SQL Analytics

![Python](https://img.shields.io/badge/Python-3.12-blue?logo=python)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-Data%20Warehouse-blue?logo=postgresql)
![SQL](https://img.shields.io/badge/SQL-Advanced%20Analytics-orange?logo=postgresql)
![pandas](https://img.shields.io/badge/pandas-ETL-green?logo=pandas)
![Status](https://img.shields.io/badge/Status-Complete-brightgreen)

> End-to-end data warehouse project: synthetic retail dataset → star schema design → PostgreSQL ETL → 20+ advanced SQL queries demonstrating window functions, CTEs, rolling aggregations, cohort analysis, and Pareto concentration.

---

## 📌 Project Overview

This project builds a **production-grade retail data warehouse** from scratch and demonstrates the advanced SQL skills required for senior data analyst and data engineering roles.

Most analysts can write basic GROUP BY queries. This project goes significantly further — implementing the analytical patterns used in real enterprise data warehouses at companies like Shopify, Amazon, and Walmart.

**The project covers:**
1. **Synthetic Data Generation** — realistic retail dataset using Python (Faker + pandas)
2. **Star Schema Design** — fact_orders + 3 dimension tables with proper keys and indexes
3. **PostgreSQL ETL** — batch-load via psycopg2 with foreign key constraints
4. **Advanced SQL Analytics** — 20+ queries using CTEs, window functions, cohort analysis
5. **Business Visualisations** — 7 publication-quality charts with key insights

---

## 📊 Dataset

**Generated using:** Python (Faker, NumPy, pandas)  
**Period:** 2021–2024

| Table | Rows | Description |
|-------|------|-------------|
| `fact_orders` | 22,847 | Central transaction table |
| `dim_customer` | 2,000 | Customer profiles across 8 countries |
| `dim_product` | 48 | Products across 6 categories |
| `dim_date` | 1,461 | Full date dimension (2021–2024) |

**Business metrics:**
- Total Revenue: **$11.9M** | Total Profit: **$5.6M** | Margin: **47.1%**
- 3 customer segments: Premium, Standard, Budget
- 6 product categories: Electronics, Clothing, Home & Garden, Sports, Beauty, Books
- 3 sales channels: Online, In-Store, Mobile App

---

## 🗃️ Data Warehouse Architecture

### Star Schema Design

```
                    ┌──────────────────┐
                    │   dim_customer   │
                    │  PK: customer_id │
                    └────────┬─────────┘
                             │ FK
┌──────────────┐    ┌────────┴─────────┐    ┌─────────────────┐
│   dim_date   │    │   fact_orders    │    │   dim_product   │
│ PK: date_id  ├────│ FK: customer_id  ├────│ PK: product_id  │
└──────────────┘    │ FK: product_id   │    └─────────────────┘
                    │ FK: date_id      │
                    │ revenue, profit  │
                    │ quantity, status │
                    └──────────────────┘
```

**Why star schema?**
- Queries run 10–100× faster vs flat files on large datasets
- Dimensions update independently (customer moves city → update once)
- Native support for BI tools (Power BI, Tableau, Looker)
- Industry standard in every major data warehouse (Snowflake, BigQuery, Redshift)

---

## 🔬 Advanced SQL Concepts Demonstrated

| Concept | Query | Business Use |
|---------|-------|-------------|
| `LAG()` / `LEAD()` | YoY revenue growth | Compare current vs prior period without self-join |
| `DENSE_RANK()` | Product ranking per category | Rank products within groups |
| `NTILE(5)` | Pareto analysis | Identify top 20% revenue drivers |
| `PERCENT_RANK()` | CLV percentile | Position each customer in distribution |
| `ROW_NUMBER()` | New vs returning customers | Identify first-ever purchase |
| Rolling `AVG()` | 3-month moving average | Smooth seasonal noise from trends |
| Cumulative `SUM()` | YTD revenue | Running totals within year |
| CTE chaining | Cohort retention | Multi-step analysis with readable logic |
| `PARTITION BY` | Revenue share per category | Window calculations within groups |
| `FILTER` clause | Order status KPIs | Conditional aggregation |

---

## 📈 Key Findings

| Finding | Detail |
|---------|--------|
| **Total Revenue 2021–2024** | $11.9M across 22,847 orders |
| **Best Year** | 2023 (highest YoY growth) |
| **Top Category** | Electronics (highest revenue per order) |
| **80/20 Rule** | Top 20% of products drive ~68% of revenue |
| **Premium vs Budget CLV** | Premium customers generate 3.1× more lifetime revenue |
| **Month 2 Retention** | ~35% average — intervention point identified |
| **Best Sales Channel** | Online (55% of revenue) |
| **Top Country** | United States |

---

## 📁 Project Structure

```
retail-data-warehouse/
│
├── notebooks/
│   └── retail_dw_analysis.ipynb     ← Main notebook (start here)
│
├── sql/
│   └── advanced_analytics.sql       ← 20+ production-ready SQL queries
│
├── data/
│   ├── raw/
│   │   ├── customers.csv            ← 2,000 customers
│   │   ├── products.csv             ← 48 products
│   │   └── orders.csv               ← 22,847 transactions
│   └── warehouse/
│       └── dim_date.csv             ← Date dimension
│
└── images/                          ← 7 analysis charts
    ├── dw_01_annual_revenue.png
    ├── dw_02_monthly_rolling.png
    ├── dw_03_category_analysis.png
    ├── dw_04_segment_analysis.png
    ├── dw_05_pareto.png
    ├── dw_06_cohort_retention.png
    └── dw_07_clv_analysis.png
```

---

## 🛠️ Tools & Technologies

| Tool | Purpose |
|------|---------|
| **Python 3.12** | Data generation, ETL, analysis |
| **Faker** | Realistic synthetic data generation |
| **pandas / numpy** | Data manipulation |
| **psycopg2** | PostgreSQL connector with batch inserts |
| **PostgreSQL** | Target data warehouse |
| **matplotlib / seaborn** | Business charts |
| **Jupyter Notebook** | Reproducible analysis |

---

## ⚙️ How to Run

### 1. Install dependencies
```bash
pip install pandas numpy faker psycopg2-binary matplotlib seaborn jupyter
```

### 2. Set up PostgreSQL
Create a database called `retail_dw` and update the connection in the notebook:
```python
conn = psycopg2.connect(
    host='localhost', database='retail_dw',
    user='your_username', password='your_password', port=5432
)
```

### 3. Run the notebook
```bash
jupyter notebook notebooks/retail_dw_analysis.ipynb
```
Call `run_etl()` in cell 4 to load data into PostgreSQL, then execute the SQL queries in `sql/advanced_analytics.sql`.

---

## 💡 Business Recommendations

1. **Re-engage lapsed Premium customers** — they generate 3× more revenue and are worth targeted recovery spend
2. **Discount cap at 10%** — 20% discounts erode margin without proportional volume uplift
3. **Month 2 retention campaign** — average retention drops from ~100% to ~35% by month 2; an automated email trigger at day 45 would recover significant revenue
4. **Review bottom quintile products** — bottom 20% of products generate only ~4% of revenue; simplifying the range reduces operational complexity

---

## 👤 Author

**Oluwatosin Eleja** — Data Engineer & Data Analyst

[![LinkedIn](https://img.shields.io/badge/LinkedIn-Connect-0077B5?style=flat&logo=linkedin&logoColor=white)](https://www.linkedin.com/in/oluwatosineleja)
[![GitHub](https://img.shields.io/badge/GitHub-Follow-black?style=flat&logo=github&logoColor=white)](https://github.com/Toludills)

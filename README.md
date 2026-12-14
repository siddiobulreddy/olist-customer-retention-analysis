# 📊 Olist E-commerce: Customer Retention and Delivery Analysis

**🛠️ SQL (PostgreSQL) · Python · Power BI**

📸 Dashboard overview

<img width="1617" height="902" alt="Screenshot 2026-12-14 134053" src="https://github.com/user-attachments/assets/6ce787af-bc29-49b4-a7ff-1754a8f2b6eb" />

<img width="1617" height="902" alt="image" src="https://github.com/user-attachments/assets/56b6bb3c-7b74-448e-8fd9-dde65273a12e" />

<img width="1610" height="897" alt="image" src="https://github.com/user-attachments/assets/0bee72b9-ea51-489d-b098-29f7dc00af48" />


Olist is a Brazilian online marketplace. This project analyses its order data to answer one business question: **why don’t customers come back?**

It looks at:

- 🔁 How many customers place a second order, and how many return on a different day
- 🚚 Whether late deliveries lower review scores
- 💰 How much more a repeat customer is worth than a one-time customer

## 📂 Dataset

**Brazilian E-Commerce Public Dataset by Olist** (Kaggle), made up of 9 CSV files covering orders, customers, payments, reviews, items, products, sellers, product categories and geolocation.

The raw files are not stored in this repository. Download them from [Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce).

## 🛠️ Tools

| Tool | Used for |
|---|---|
| 🐘 PostgreSQL (pgAdmin) | Storing the data, cleaning views and analysis queries |
| 💻 SQL | Joins, aggregations, views, CTEs and window functions |
| 🐍 Python (pandas, scipy) in Google Colab | Welch’s t-test on review scores |
| 📊 Power BI | 3-page dashboard |

## ⚙️ Steps

1. **📥 Load.** Loaded the 9 CSV files into PostgreSQL.
2. **🧹 Clean with SQL views.**
   - Kept only delivered orders that have a delivery date.
   - Kept one review per order and one total payment per order.
   - Counted real customers with `customer_unique_id`, because `customer_id` changes with every order.
3. **🔍 Analyse with SQL.** Joins, CTEs and window functions for repeat purchases, late deliveries, reviews and customer value.
4. **🧪 Test in Python.** Ran a Welch’s t-test in Google Colab on review scores of late and on-time orders.
5. **📈 Visualise in Power BI.** Built a 3-page dashboard on top of the SQL views.

## 📊 Dashboard

| Page 1: Overview | Page 2: Retention | Page 3: Delivery and money |
|---|---|---|
| 📊 Overview | 🔁 Retention | 🚚 Delivery and money |

## 📌 Results

| Metric | Result |
|---|---|
| 👥 Customers analysed | **93,350** |
| 🔁 Placed a second order | **3.00%** |
| 📅 Came back on a different day | **2.16%** |
| 🚚 Orders delivered late | **8.11%** |
| ⭐ Average review score, on time vs late | **4.29 vs 2.57 stars** |
| 💰 Value per customer, repeat vs one-time | **R$ 309 vs R$ 161** |

**💡 Takeaway:** almost everyone buys once. Late delivery clearly lowers review scores, and repeat customers are worth much more than one-time customers, so bringing customers back is valuable.

**⚠️ Limitations:** the data comes from one marketplace and is observational, so it shows links between delivery, reviews and repeat purchases, not proof of cause.

## ▶️ How to Run

1. 📥 Download the 9 CSV files from Kaggle.
2. 🗄️ Create a PostgreSQL database and run `sql/01_create_tables.sql`.
3. 📂 Import the CSV files with pgAdmin’s Import/Export tool (header on).
4. ⚙️ Run `sql/02_views.sql`, then the queries in `sql/03_analysis.sql`.
5. 🐍 Open `notebooks/olist_review_ttest.ipynb` in Google Colab to repeat the t-test.
6. 📊 Open `dashboard/olist_dashboard.pbix` in Power BI and point it at your database.

## 👤 Author

**Siddi Obulreddy** · Data Analyst · Hyderabad, India · [LinkedIn](https://linkedin.com/in/obulreddysiddi) · [siddiobulreddy@gmail.com](mailto:siddiobulreddy@gmail.com)

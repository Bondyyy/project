create schema gold 
go

CREATE OR ALTER PROCEDURE gold.loadGold AS
BEGIN
    SET NOCOUNT ON;
    IF OBJECT_ID('gold.dim_customer', 'U') IS NULL
    BEGIN
        CREATE TABLE gold.dim_customer (
            customer_sk INT IDENTITY(1,1) PRIMARY KEY,
            customer_id INT UNIQUE,
            number_of_orders INT
        );
        CREATE INDEX idx_gold_customer_id ON gold.dim_customer(customer_id);
    END

    INSERT INTO gold.dim_customer (customer_id, number_of_orders)
    SELECT user_id, MAX(order_number)
    FROM silver.orders s
    WHERE NOT EXISTS (SELECT 1 FROM gold.dim_customer g WHERE g.customer_id = s.user_id)
    GROUP BY user_id;

    IF OBJECT_ID('gold.dim_products', 'U') IS NULL
    BEGIN
        CREATE TABLE gold.dim_products (
            product_sk INT IDENTITY(1,1) PRIMARY KEY,
            product_id INT UNIQUE,
            product_name NVARCHAR(500),
            aisle_name NVARCHAR(500),
            department_name NVARCHAR(500)
        );
        CREATE INDEX idx_gold_product_id ON gold.dim_products(product_id);
    END

    INSERT INTO gold.dim_products (product_id, product_name, aisle_name, department_name)
    SELECT p.product_id, p.product_name,
           COALESCE(a.aisle_name, 'Unknown'),
           COALESCE(d.department_name, 'Unknown')
    FROM silver.products p
    LEFT JOIN silver.aisles a ON a.aisle_id = p.aisle_id
    LEFT JOIN silver.departments d ON d.department_id = p.department_id
    WHERE NOT EXISTS (SELECT 1 FROM gold.dim_products g WHERE g.product_id = p.product_id);

    IF OBJECT_ID('gold.fact_orders', 'U') IS NULL
    BEGIN
        CREATE TABLE gold.fact_orders (
            fact_sk BIGINT IDENTITY(1,1) PRIMARY KEY,
            order_id INT,
            customer_sk INT,
            product_sk INT,
            order_number INT,
            order_dow INT,
            order_hour_of_day INT,
            days_since_prior_order INT,
            add_to_cart_order INT,
            reordered BIT
        );
        CREATE INDEX idx_fact_customer_sk ON gold.fact_orders(customer_sk);
        CREATE INDEX idx_fact_product_sk ON gold.fact_orders(product_sk);
    END

    INSERT INTO gold.fact_orders (
        order_id, customer_sk, product_sk, order_number,
        order_dow, order_hour_of_day, days_since_prior_order,
        add_to_cart_order, reordered
    )
    SELECT
        op.order_id, dc.customer_sk, dp.product_sk, o.order_number,
        o.order_dow, o.order_hour_of_day, o.days_since_prior_order,
        op.add_to_cart_order, op.reordered
    FROM silver.order_products op
    JOIN silver.orders o ON o.order_id = op.order_id
    LEFT JOIN gold.dim_customer dc ON dc.customer_id = o.user_id
    LEFT JOIN gold.dim_products dp ON dp.product_id = op.product_id
    WHERE NOT EXISTS (
        SELECT 1 FROM gold.fact_orders f
        WHERE f.order_id = op.order_id AND f.product_sk = dp.product_sk
    );
END
GO

CREATE TABLE gold.predictions (
    prediction_id INT IDENTITY(1,1) PRIMARY KEY,
    order_id BIGINT NOT NULL,
    user_id INT,
    prediction FLOAT,
    confidence_score FLOAT, 
    prediction_at DATETIME DEFAULT GETDATE(),
    
    CONSTRAINT UQ_Order_Predict UNIQUE (order_id)
);

select * from gold.fact_orders
select top 100 * from gold.dim_products
select top 100* from gold.fact_orders
select top 100 * from gold.dim_customer
go

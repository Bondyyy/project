CREATE DATABASE DataWareHouse;
USE DataWareHouse;
GO
CREATE SCHEMA bronze
GO

IF OBJECT_ID('bronze.aisles','U') IS NOT NULL DROP TABLE bronze.aisles;
CREATE TABLE bronze.aisles (
    aisle_id INT ,
    aisle NVARCHAR(255) 
);


IF OBJECT_ID('bronze.departments','U') IS NOT NULL DROP TABLE bronze.departments;
CREATE TABLE bronze.departments (
    department_id INT NULL,
    department NVARCHAR(255) NULL
);

IF OBJECT_ID('bronze.order_products__prior','U') IS NOT NULL DROP TABLE bronze.order_products__prior;
CREATE TABLE bronze.order_products__prior (
    order_id INT NULL,
    product_id INT NULL,
    add_to_cart_order INT NULL,
    reordered BIT NULL
);

IF OBJECT_ID('bronze.order_products__train','U') IS NOT NULL DROP TABLE bronze.order_products__train;
CREATE TABLE bronze.order_products__train (
    order_id INT NULL,
    product_id INT NULL,
    add_to_cart_order INT NULL,
    reordered BIT NULL
);

IF OBJECT_ID('bronze.orders','U') IS NOT NULL DROP TABLE bronze.orders;
CREATE TABLE bronze.orders (
    order_id INT NULL,
    user_id INT NULL,
    eval_set NVARCHAR(50) NULL,
    order_number INT NULL,
    order_dow INT NULL,
    order_hour_of_day INT NULL,
    days_since_prior_order FLOAT NULL
);

IF OBJECT_ID('bronze.products','U') IS NOT NULL DROP TABLE bronze.products;
CREATE TABLE bronze.products (
    product_id INT NULL,
    product_name NVARCHAR(500) NULL,
    aisle_id INT NULL,
    department_id INT NULL
);

IF OBJECT_ID('bronze.load_audit','U') IS NOT NULL DROP TABLE bronze.load_audit;
CREATE TABLE bronze.load_audit (
    load_id BIGINT IDENTITY(1,1),
    source_file NVARCHAR(255),
    table_name NVARCHAR(100),
    load_start_time DATETIME2 DEFAULT SYSUTCDATETIME(),
    load_end_time DATETIME2 NULL,
    status NVARCHAR(50),
    error_message NVARCHAR(MAX)
);
GO

USE DataWareHouse;
GO
--CREATE SCHEMA silver
go

create or alter PROCEDURE silver.addData
AS
BEGIN
    IF OBJECT_ID('silver.load_audit','U') IS NULL 
    BEGIN
        CREATE TABLE silver.load_audit (
            load_id BIGINT IDENTITY(1,1) PRIMARY KEY,
            table_name NVARCHAR(100),
            load_start_time DATETIME2 DEFAULT SYSUTCDATETIME(),
            load_end_time DATETIME2 NULL,
            status NVARCHAR(50),
            error_message NVARCHAR(MAX)
        );
    END

    DECLARE @load_id BIGINT;
    DECLARE @inserted_rows INT;

    -- aisles
    IF OBJECT_ID('silver.aisles','U') IS NULL 
    BEGIN
        CREATE TABLE silver.aisles (
            aisle_id INT PRIMARY KEY,
            aisle_name NVARCHAR(255),
            processed_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
    END

    INSERT INTO silver.load_audit (table_name, status) VALUES ('silver.aisles', 'Running');
    SET @load_id = SCOPE_IDENTITY();

    BEGIN TRY
        INSERT INTO silver.aisles (aisle_id, aisle_name)
        SELECT CAST(aisle_id AS INT), TRIM(LOWER(aisle))
        FROM bronze.aisles b
        WHERE aisle_id IS NOT NULL 
          AND NOT EXISTS (
            SELECT 1 
            FROM silver.aisles s 
            WHERE s.aisle_id = CAST(b.aisle_id AS INT)
          );

        SET @inserted_rows = @@ROWCOUNT;
        UPDATE silver.load_audit SET status = 'Success', load_end_time = SYSUTCDATETIME(), 
               error_message = 'Newly inserted: ' + CAST(@inserted_rows AS VARCHAR) + ' rows' 
         WHERE load_id = @load_id;
    END TRY

    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
    END CATCH

    --DEPARTMENTS
    IF OBJECT_ID('silver.departments','U') IS NULL 
    BEGIN
        CREATE TABLE silver.departments (
            department_id INT PRIMARY KEY,
            department_name NVARCHAR(255),
            processed_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
    END

    INSERT INTO silver.load_audit (table_name, status) VALUES ('silver.departments', 'Running');
    SET @load_id = SCOPE_IDENTITY();

    BEGIN TRY
        INSERT INTO silver.departments (department_id, department_name)
        SELECT CAST(department_id AS INT), TRIM(LOWER(department))
        FROM bronze.departments b
        WHERE department_id IS NOT NULL
          AND NOT EXISTS (
            SELECT 1 
            FROM silver.departments s 
            WHERE s.department_id = CAST(b.department_id AS INT)
           );

        SET @inserted_rows = @@ROWCOUNT;
        UPDATE silver.load_audit SET status = 'Success', 
               load_end_time = SYSUTCDATETIME(), 
               error_message = 'Newly inserted: ' + CAST(@inserted_rows AS VARCHAR) + ' rows' 
        WHERE load_id = @load_id;
    END TRY
    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
         WHERE load_id = @load_id;
    END CATCH

    -- 3. PRODUCTS
    IF OBJECT_ID('silver.products','U') IS NULL 
    BEGIN
        CREATE TABLE silver.products (
            product_id INT PRIMARY KEY,
            product_name NVARCHAR(500),
            aisle_id INT,
            department_id INT,
            processed_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
    END

    INSERT INTO silver.load_audit (table_name, status) VALUES ('silver.products', 'Running');
    SET @load_id = SCOPE_IDENTITY();

    BEGIN TRY
        INSERT INTO silver.products (product_id, product_name, aisle_id, department_id)
        SELECT CAST(product_id AS INT), 
                TRIM(product_name), 
                CAST(aisle_id AS INT),
                CAST(department_id AS INT)
        FROM bronze.products b
        WHERE NOT EXISTS (SELECT 1 FROM silver.products s WHERE s.product_id = CAST(b.product_id AS INT));

        SET @inserted_rows = @@ROWCOUNT;
        UPDATE silver.load_audit 
        SET status = 'Success', 
            load_end_time = SYSUTCDATETIME(), 
            error_message = 'Newly inserted: ' + CAST(@inserted_rows AS VARCHAR) + ' rows' 
        WHERE load_id = @load_id;
    END TRY
    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
    END CATCH

    -- 4. BẢNG ORDERS

    IF OBJECT_ID('silver.orders','U') IS NULL 
    BEGIN
        CREATE TABLE silver.orders (
            order_id INT PRIMARY KEY,
            user_id INT,
            eval_set NVARCHAR(50),
            order_number INT,
            order_dow INT,
            order_hour_of_day INT,
            days_since_prior_order FLOAT,
            processed_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
    END

    INSERT INTO silver.load_audit (table_name, status) VALUES ('silver.orders', 'Running');
    SET @load_id = SCOPE_IDENTITY();

    BEGIN TRY
        INSERT INTO silver.orders (order_id, user_id, eval_set, order_number, order_dow, order_hour_of_day, days_since_prior_order)
        SELECT CAST(order_id AS INT), 
               CAST(user_id AS INT), 
               TRIM(LOWER(eval_set)), 
               CAST(order_number AS INT), 
               CAST(order_dow AS INT), 
               CAST(order_hour_of_day AS INT), 
               CASE 
                    WHEN days_since_prior_order IS NULL THEN 0
                    ELSE days_since_prior_order
                END
        FROM bronze.orders b
        WHERE NOT EXISTS (SELECT 1 FROM silver.orders s WHERE s.order_id = CAST(b.order_id AS INT));

        SET @inserted_rows = @@ROWCOUNT;
        UPDATE silver.load_audit 
        SET status = 'Success', 
            load_end_time = SYSUTCDATETIME(), 
              error_message = 'Newly inserted: ' + CAST(@inserted_rows AS VARCHAR) + ' rows' 
        WHERE load_id = @load_id;
    END TRY
    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
    END CATCH

    -- 5. order_products__prior
    IF OBJECT_ID('silver.order_products__prior','U') IS NULL 
    BEGIN
        CREATE TABLE silver.order_products__prior (
            order_id INT, 
            product_id INT, 
            add_to_cart_order INT, 
            reordered BIT,
            processed_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
    END

    INSERT INTO silver.load_audit (table_name, status) VALUES ('silver.order_products__prior', 'Running');
    SET @load_id = SCOPE_IDENTITY();

    BEGIN TRY
        INSERT INTO silver.order_products__prior (order_id, product_id, add_to_cart_order, reordered)
        SELECT CAST(order_id AS INT), 
                CAST(product_id AS INT), 
                CAST(add_to_cart_order AS INT), 
                CAST(reordered AS BIT)
        FROM bronze.order_products__prior b
        WHERE NOT EXISTS (
            SELECT 1 FROM silver.order_products__prior s 
            WHERE s.order_id = CAST(b.order_id AS INT) 
              AND s.product_id = CAST(b.product_id AS INT)
        );

        SET @inserted_rows = @@ROWCOUNT;
    
        UPDATE silver.load_audit 
        SET status = 'Success', 
            load_end_time = SYSUTCDATETIME(), 
            error_message = 'Newly inserted: ' + CAST(@inserted_rows AS VARCHAR) + ' rows' 
        WHERE load_id = @load_id;

    END TRY
    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
    END CATCH

    -- 6. order_products__train
    IF OBJECT_ID('silver.order_products__train','U') IS NULL 
    BEGIN
        CREATE TABLE silver.order_products__train (
            order_id INT, 
            product_id INT, 
            add_to_cart_order INT, 
            reordered BIT,
            processed_at DATETIME DEFAULT CURRENT_TIMESTAMP
        );
    END

    INSERT INTO silver.load_audit (table_name, status) VALUES ('silver.order_products__train', 'Running');
    SET @load_id = SCOPE_IDENTITY();

    BEGIN TRY
        INSERT INTO silver.order_products__train (order_id, product_id, add_to_cart_order, reordered)
        SELECT 
            CAST(order_id AS INT), 
            CAST(product_id AS INT), 
            CAST(add_to_cart_order AS INT), 
            CAST(reordered AS BIT)
        FROM bronze.order_products__train b
        WHERE NOT EXISTS (
            SELECT 1 FROM silver.order_products__train s 
            WHERE s.order_id = CAST(b.order_id AS INT) 
              AND s.product_id = CAST(b.product_id AS INT)
        );

        SET @inserted_rows = @@ROWCOUNT;
   
        UPDATE silver.load_audit 
        SET status = 'Success', 
            load_end_time = SYSUTCDATETIME(), 
            error_message = 'Newly inserted: ' + CAST(@inserted_rows AS VARCHAR) + ' rows' 
        WHERE load_id = @load_id;

    END TRY
    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
    END CATCH
END;
GO

exec silver.addData
SELECT * FROM silver.load_audit ORDER BY load_start_time DESC;



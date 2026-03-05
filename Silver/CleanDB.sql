--aislesClean
CREATE or alter PROCEDURE silver.aislesClean
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @load_id BIGINT;
    DECLARE @final_count INT;

    INSERT INTO silver.load_audit (table_name, status) 
    VALUES ('silver.aisles_cleaning', 'Running');
    SET @load_id = SCOPE_IDENTITY();
    
    BEGIN TRY
        UPDATE silver.aisles 
        SET aisle_name = TRIM(LOWER(aisle_name));

        WITH CTE_Duplicates AS (
            SELECT *,
                   ROW_NUMBER() OVER (PARTITION BY aisle_name ORDER BY aisle_id ASC) as stt
            FROM silver.aisles
        )
        DELETE FROM CTE_Duplicates WHERE stt > 1;

        SELECT @final_count = COUNT(*) FROM silver.aisles;

        UPDATE silver.load_audit 
        SET status = 'Success', 
            load_end_time = SYSUTCDATETIME(), 
            error_message = 'Cleaning finished. Final rows: ' + CAST(@final_count AS VARCHAR)
        WHERE load_id = @load_id;
    END TRY

    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = 'Clean Error: ' + ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
    END CATCH
END;
GO


-- departmentsClean
CREATE or alter PROCEDURE silver.departmentsClean
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @load_id BIGINT;
    DECLARE @final_count INT;

    INSERT INTO silver.load_audit (table_name, status) 
    VALUES ('silver.departments_cleaning', 'Running');
    SET @load_id = SCOPE_IDENTITY();
    
    BEGIN TRY
        UPDATE silver.departments 
        SET department_name = TRIM(LOWER(department_name));

        WITH CTE_Duplicates AS (
            SELECT *,
                   ROW_NUMBER() OVER (PARTITION BY department_name ORDER BY department_id ASC) as stt
            FROM silver.departments
        )
        DELETE FROM CTE_Duplicates WHERE stt > 1;

        SELECT @final_count = COUNT(*) FROM silver.departments;

        UPDATE silver.load_audit 
        SET status = 'Success', 
            load_end_time = SYSUTCDATETIME(), 
            error_message = 'Cleaning finished. Final rows: ' + CAST(@final_count AS VARCHAR)
        WHERE load_id = @load_id;
    END TRY

    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = 'Clean Error: ' + ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
    END CATCH
END;
GO

--ordersClean
CREATE OR ALTER PROCEDURE silver.ordersClean
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @load_id BIGINT;
    DECLARE @final_count INT;

    INSERT INTO silver.load_audit (table_name, status) VALUES ('silver.orders_cleaning', 'Running');
    SET @load_id = SCOPE_IDENTITY();

    BEGIN TRY
        UPDATE silver.orders 
        SET eval_set = TRIM(LOWER(eval_set));
        DELETE FROM silver.orders
        WHERE order_dow NOT BETWEEN 0 AND 6
           OR order_hour_of_day NOT BETWEEN 0 AND 23
           OR order_number <= 0
           OR (days_since_prior_order < 0);

        WITH CTE_DupOrders AS (
            SELECT *,
                   ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY processed_at DESC ) as stt
            FROM silver.orders
        )
        DELETE FROM CTE_DupOrders WHERE stt > 1;

        SELECT @final_count = COUNT(*) FROM silver.orders;

        UPDATE silver.load_audit 
        SET status = 'Success', 
            load_end_time = SYSUTCDATETIME(), 
            error_message = 'Cleaning finished. Final rows:  ' + CAST(@final_count AS VARCHAR)
        WHERE load_id = @load_id;

    END TRY
    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = 'Clean Error: ' + ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
    END CATCH
END;
GO


--productsClean
CREATE OR ALTER PROCEDURE silver.productsClean
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @load_id BIGINT;
    DECLARE @final_count INT;

    INSERT INTO silver.load_audit (table_name, status) VALUES ('silver.products_clean', 'Running');
    SET @load_id = SCOPE_IDENTITY();

    BEGIN TRY
        DELETE FROM silver.products 
        WHERE product_id <= 0 OR aisle_id <= 0 OR department_id <= 0;

        UPDATE silver.products 
        SET product_name = TRIM(product_name)
        WHERE product_name IS NOT NULL;

        UPDATE silver.products 
        SET product_name = 'Unknown Product'
        WHERE product_name IS NULL OR product_name = '';

        WITH CTE AS (
            SELECT ROW_NUMBER() OVER (PARTITION BY product_id ORDER BY processed_at DESC) as stt
            FROM silver.products
        )
        DELETE FROM CTE WHERE stt > 1;

        SELECT @final_count = COUNT(*) FROM silver.products;

        UPDATE silver.load_audit 
        SET status = 'Success', 
            load_end_time = SYSUTCDATETIME(), 
            error_message = 'Cleaning finished. Final rows:  ' + CAST(@final_count AS VARCHAR)
        where load_id = @load_id
    END TRY
    BEGIN CATCH
        UPDATE silver.load_audit SET status = 'Failed', 
                error_message = 'Clean Error: ' + ERROR_MESSAGE(), 
               load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
    END CATCH
END;
GO
--order_products__prior__trainClean
CREATE OR ALTER PROCEDURE silver.order_products__prior__trainClean
    @TargetTable NVARCHAR(100) -- Tham số truyền vào: 'prior' hoặc 'train'
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @load_id BIGINT;
    DECLARE @FullTableName NVARCHAR(150) = 'silver.order_products__' + @TargetTable;
    INSERT INTO silver.load_audit (table_name, status) VALUES (@FullTableName + '_clean', 'Running');
    SET @load_id = SCOPE_IDENTITY();

    BEGIN TRY
        DECLARE @Sql NVARCHAR(MAX);
        SET @Sql = N'
            DELETE FROM ' + @FullTableName + N'
            WHERE order_id IS NULL OR product_id IS NULL OR add_to_cart_order < 1 OR reordered NOT IN (0, 1);
            WITH CTE AS (
                SELECT ROW_NUMBER() OVER (PARTITION BY order_id, product_id ORDER BY processed_at DESC) as stt
                FROM ' + @FullTableName + N'
            )
            DELETE FROM CTE WHERE stt > 1;';
        EXEC sp_executesql @Sql;
        UPDATE silver.load_audit 
        SET status = 'Success', 
            load_end_time = SYSUTCDATETIME(), 
            error_message = 'Successfully cleaned ' + @TargetTable + ' data.'
        WHERE load_id = @load_id;

    END TRY
    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = 'Error cleaning ' + @TargetTable + ': ' + ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE silver.cleanData
AS
BEGIN
    SET NOCOUNT ON;
    -- 1. Don dep cac bang danh muc 
    EXEC silver.aislesClean;
    EXEC silver.departmentsClean;
    EXEC silver.productsClean;
    -- 2. Don dep cac bang giao dich 
    EXEC silver.ordersClean;
    -- 3. Don dep cac bang chi tiet 
    EXEC silver.order_products__prior__trainClean 'prior';
    EXEC silver.order_products__prior__trainClean 'train';
END;
GO

CREATE OR ALTER PROCEDURE silver.fixTable
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @load_id BIGINT;
    DECLARE @final_count INT;

    INSERT INTO silver.load_audit (table_name, status) 
    VALUES ('silver.fix_and_merge_order_products', 'Running');
    SET @load_id = SCOPE_IDENTITY();

    BEGIN TRY
        IF EXISTS (SELECT 1 FROM sys.columns 
                   WHERE Name = N'eval_set' 
                   AND Object_ID = OBJECT_ID(N'silver.orders'))
        BEGIN
            ALTER TABLE silver.orders DROP COLUMN eval_set;
        END
        IF OBJECT_ID('silver.order_products', 'U') IS NULL
        BEGIN
            CREATE TABLE silver.order_products (
                order_id INT,
                product_id INT,
                add_to_cart_order INT,
                reordered BIT,
                source_type NVARCHAR(10),
                processed_at DATETIME DEFAULT CURRENT_TIMESTAMP
            );
        END
        ELSE
        BEGIN
            TRUNCATE TABLE silver.order_products;
        END

        INSERT INTO silver.order_products (order_id, product_id, add_to_cart_order, reordered, source_type)
        SELECT order_id, product_id, add_to_cart_order, reordered, 'prior'
        FROM silver.order_products__prior
        UNION ALL
        SELECT order_id, product_id, add_to_cart_order, reordered, 'train'
        FROM silver.order_products__train;

        SELECT @final_count = COUNT(*) FROM silver.order_products;

        UPDATE silver.load_audit 
        SET status = 'Success', 
            load_end_time = SYSUTCDATETIME(), 
            error_message = 'Fixed Orders & Merged Product Details. Total rows: ' + CAST(@final_count AS VARCHAR)
        WHERE load_id = @load_id;

    END TRY
    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = 'FixTable Error: ' + ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER VIEW silver.vw_load_audit AS
SELECT 
    table_name, 
    DATEDIFF(second, load_start_time, load_end_time) AS duration_seconds, 
    status, 
    error_message
FROM silver.load_audit;
GO
exec silver.cleanData
select * from silver.vw_load_audit

select * from silver.order_products

select top 100 * from silver.order_products

SELECT 
    pro.product_name,SUM(CAST(p.reordered AS INT)) * 1.0 / COUNT(p.product_id), COUNT(p.product_id)
FROM silver.order_products p
join silver.products pro on p.product_id =pro.product_id
GROUP BY pro.product_name
go
select top 100 *from bronze.order_products__prior
select top 100  * from bronze.orders
go


CREATE OR ALTER PROCEDURE silver.loadSilver
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        EXEC silver.addData
        EXEC silver.cleanData;
        EXEC silver.fixTable;
    END TRY
    BEGIN CATCH
        THROW;
    END CATCH
END;
GO
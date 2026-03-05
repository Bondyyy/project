select * from silver.aisles
select * from silver.departments
select top 100 * from silver.order_products
where order_id is null or product_id is null
select * from silver.orders
select * from silver.products
go

CREATE OR ALTER PROCEDURE silver.addPriIndex
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @load_id BIGINT;

    INSERT INTO silver.load_audit (table_name, status) 
    VALUES ('silver.addPrimaryandIndex', 'Running');
    SET @load_id = SCOPE_IDENTITY();

    BEGIN TRY
        IF NOT EXISTS (SELECT * FROM sys.key_constraints WHERE type = 'PK' AND parent_object_id = OBJECT_ID('silver.aisles'))
        BEGIN
            EXEC('ALTER TABLE silver.aisles ALTER COLUMN aisle_id INT NOT NULL');
            EXEC('ALTER TABLE silver.aisles ADD PRIMARY KEY (aisle_id)');
        END

        IF NOT EXISTS (SELECT * FROM sys.key_constraints WHERE type = 'PK' AND parent_object_id = OBJECT_ID('silver.departments'))
        BEGIN
            EXEC('ALTER TABLE silver.departments ALTER COLUMN department_id INT NOT NULL');
            EXEC('ALTER TABLE silver.departments ADD PRIMARY KEY (department_id)');
        END

        IF NOT EXISTS (SELECT * FROM sys.key_constraints WHERE type = 'PK' AND parent_object_id = OBJECT_ID('silver.order_products'))
        BEGIN
            EXEC('ALTER TABLE silver.order_products ALTER COLUMN order_id INT NOT NULL');
            EXEC('ALTER TABLE silver.order_products ALTER COLUMN product_id INT NOT NULL');
            EXEC('ALTER TABLE silver.order_products ADD PRIMARY KEY (order_id, product_id)');
        END

        IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_reordered' AND object_id = OBJECT_ID('silver.order_products'))
            CREATE INDEX idx_reordered ON silver.order_products (reordered) WHERE reordered = 1;

        IF NOT EXISTS (SELECT * FROM sys.key_constraints WHERE type = 'PK' AND parent_object_id = OBJECT_ID('silver.orders'))
        BEGIN
            EXEC('ALTER TABLE silver.orders ALTER COLUMN order_id INT NOT NULL');
            EXEC('ALTER TABLE silver.orders ADD PRIMARY KEY (order_id)');
        END

        IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_user_id' AND object_id = OBJECT_ID('silver.orders'))
            CREATE INDEX idx_user_id ON silver.orders(user_id);

        IF NOT EXISTS (SELECT * FROM sys.indexes WHERE name = 'idx_order_dow_hour' AND object_id = OBJECT_ID('silver.orders'))
            CREATE INDEX idx_order_dow_hour ON silver.orders(order_dow, order_hour_of_day);

        IF NOT EXISTS (SELECT * FROM sys.key_constraints WHERE type = 'PK' AND parent_object_id = OBJECT_ID('silver.products'))
        BEGIN
            EXEC('ALTER TABLE silver.products ALTER COLUMN product_id INT NOT NULL');
            EXEC('ALTER TABLE silver.products ADD PRIMARY KEY (product_id)');
        END

        UPDATE silver.load_audit 
        SET status = 'Success', load_end_time = SYSUTCDATETIME(), error_message = 'Success'
        WHERE load_id = @load_id;

    END TRY
    BEGIN CATCH
        UPDATE silver.load_audit 
        SET status = 'Failed', 
            error_message = 'FixTable Error: ' + ERROR_MESSAGE(), 
            load_end_time = SYSUTCDATETIME() 
        WHERE load_id = @load_id;
        
        PRINT 'Failed: ' + ERROR_MESSAGE();
    END CATCH
END;
GO
exec silver.addPriIndex
select * from silver.load_audit
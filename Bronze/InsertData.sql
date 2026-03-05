CREATE OR ALTER PROCEDURE bronze.prepareData
    @file_path NVARCHAR(MAX),
    @table_name NVARCHAR(200),
    @truncate_before_load BIT = 0
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @SQL NVARCHAR(MAX);
    DECLARE @current_load_id BIGINT;

    INSERT INTO bronze.load_audit(source_file, table_name, status)
    VALUES (@file_path, @table_name, 'STARTED');

    SET @current_load_id = SCOPE_IDENTITY();

    BEGIN TRY

        IF @truncate_before_load = 1
        BEGIN
            SET @SQL = 'TRUNCATE TABLE ' + @table_name;
            EXEC(@SQL);
        END

        SET @SQL = '
        BULK INSERT ' + @table_name + '
        FROM ''' + @file_path + '''
        WITH (
            FORMAT = ''CSV'',
            FIRSTROW = 2,
            FIELDTERMINATOR = '','',
            ROWTERMINATOR = ''0x0a'',  
            CODEPAGE = ''65001'',      
            TABLOCK
        );';
        EXEC(@SQL);

        UPDATE bronze.load_audit
        SET load_end_time = SYSUTCDATETIME(),
            status = 'SUCCESS'
        WHERE load_id = @current_load_id;

    END TRY
    BEGIN CATCH

        UPDATE bronze.load_audit
        SET load_end_time = SYSUTCDATETIME(),
            status = 'FAILED',
            error_message = ERROR_MESSAGE()
        WHERE load_id = @current_load_id;
        THROW;
    END CATCH
END;
GO

CREATE OR ALTER PROCEDURE bronze.addData
    @OrdersFilePath NVARCHAR(MAX) = 'orders',      
    @OrderProductsTrainFilePath NVARCHAR(MAX) = 'order_products__prior',   
    @OrderProductsPriorFilePath NVARCHAR(MAX) ='order_products__train', 
    @DataFolderPath NVARCHAR(MAX) = 'D:\Project\Data\' 
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @filePath NVARCHAR(MAX);
    -- 1. SNAPSHOT 
    SET @filePath = @DataFolderPath + 'aisles.csv';
    EXEC bronze.prepareData @file_path = @filePath, @table_name = 'bronze.aisles', @truncate_before_load = 1;

    SET @filePath = @DataFolderPath + 'departments.csv';
    EXEC bronze.prepareData @file_path = @filePath, @table_name = 'bronze.departments', @truncate_before_load = 1;

    SET @filePath = @DataFolderPath + 'products.csv';
    EXEC bronze.prepareData @file_path = @filePath, @table_name = 'bronze.products', @truncate_before_load = 1;
    

    -- 2. APPEND
    SET @filePath = @DataFolderPath + @OrdersFilePath;
    EXEC bronze.prepareData @file_path = @filePath, @table_name = 'bronze.orders', @truncate_before_load = 0;

    SET @filePath = @DataFolderPath + @OrderProductsPriorFilePath;
    EXEC bronze.prepareData @file_path = @filePath, @table_name = 'bronze.order_products__prior', @truncate_before_load = 0;

    SET @filePath = @DataFolderPath + @OrderProductsTrainFilePath;
    EXEC bronze.prepareData @file_path = @filePath, @table_name = 'bronze.order_products__train', @truncate_before_load = 0;
END;
GO


CREATE OR ALTER PROCEDURE bronze.loadBronze
    @OrdersFile NVARCHAR(MAX),
    @OrderProductsTrainFile NVARCHAR(MAX),
    @OrderProductsPriorFile NVARCHAR(MAX),
    @BaseFolder NVARCHAR(MAX) = 'D:\Project\Data\'
AS
BEGIN
    SET NOCOUNT ON;
    
    BEGIN TRY
        EXEC bronze.addData 
            @OrdersFilePath = @OrdersFile,
            @OrderProductsTrainFilePath = @OrderProductsTrainFile,
            @OrderProductsPriorFilePath = @OrderProductsPriorFile,
            @DataFolderPath = @BaseFolder;
    END TRY
    BEGIN CATCH
        THROW;
    END CATCH
END;
GO

CREATE VIEW bronze.vw_load_file AS
SELECT load_id, source_file, table_name, load_end_time, datediff(second, load_start_time, load_end_time) as DurationSeconds, 
	CASE
		WHEN error_message IS NULL THEN 'No'
		ELSE error_message
	END AS error_message,
	sum(datediff(second, load_start_time, load_end_time)) over () as TotalSeconds,
    status
FROM bronze.load_audit


select * from bronze.aisles
SELECT * FROM bronze.vw_load_file

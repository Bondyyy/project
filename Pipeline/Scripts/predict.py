from pyspark.sql import SparkSession
from pyspark.ml import PipelineModel
from pyspark.sql import functions as F
from pyspark.sql.types import *
import os
import sys

def run_prediction():
    os.environ["PYSPARK_PYTHON"] = sys.executable
    os.environ["PYSPARK_DRIVER_PYTHON"] = sys.executable
    JDBC_JAR = "file:///C:/sqljdbc_13.2.1.0_enu/sqljdbc_13.2/enu/jars/mssql-jdbc-13.2.1.jre11.jar"
    AUTH_DLL = "C:/sqljdbc_13.2.1.0_enu/sqljdbc_13.2/enu/auth/x64"
    SERVER = "localhost\\SQLEXPRESS" 
    DATABASE = "DataWareHouse"
    TABLE = "gold.fact_orders"
    JDBC_URL = f"jdbc:sqlserver://{SERVER};databaseName={DATABASE};integratedSecurity=true;trustServerCertificate=true;"

    spark = SparkSession.builder \
        .appName('Bondy')\
        .config("spark.jars", JDBC_JAR)\
        .config("spark.driver.extraLibraryPath", AUTH_DLL)\
        .master("local[*]")\
        .config("spark.driver.memory", "8g")\
        .getOrCreate()
    spark.sparkContext.setLogLevel("ERROR")

    newOrders = """
    (
        SELECT g.* FROM gold.fact_orders g
        LEFT JOIN gold.fact_predictions p ON g.order_id = p.order_id
        WHERE p.order_id IS NULL
    ) AS new_orders
    """
    df = spark.read \
        .format('jdbc') \
        .option('url', JDBC_URL) \
        .option('dbtable', newOrders) \
        .option('driver', 'com.microsoft.sqlserver.jdbc.SQLServerDriver') \
        .load()
    df = df.withColumn('reordered', F.col('reordered').cast("double"))
    avg_reorder = df.groupby('product_sk').agg(F.avg('reordered').alias('avg_reordered'))
    df = df.join(avg_reorder, on='product_sk', how='left')

    model = PipelineModel.load("D:\\Project\\Model")
    predictions = model.transform(df)
    get_confidence = F.udf(lambda prob: float(prob[1]) if prob[1] > prob[0] else float(prob[0]), FloatType())
    
    final_results = predictions.withColumn("confidence_score", F.round(get_confidence(F.col("probability")) * 100, 2)) \
                               .withColumn("prediction_at", F.current_timestamp()) \
                               .select("order_id", "customer_sk", "prediction", "confidence_score", "prediction_at")

    final_results.write.format("jdbc") \
        .option("url", JDBC_URL) \
        .option("dbtable", "gold.fact_predictions") \
        .option("driver", "com.microsoft.sqlserver.jdbc.SQLServerDriver") \
        .mode("append") \
        .save() 

if __name__ == "__main__":
    run_prediction()

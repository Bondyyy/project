import os
import sys
from pyspark.sql import SparkSession
from pyspark.sql import functions as F
from pyspark.sql.types import FloatType
from pyspark.ml import Pipeline
from pyspark.ml.feature import VectorAssembler
from pyspark.ml.classification import RandomForestClassifier
from pyspark.ml.tuning import CrossValidator, ParamGridBuilder
from pyspark.ml.evaluation import BinaryClassificationEvaluator

# config
os.environ["HADOOP_HOME"] = "C:/hadoop" 
os.environ["PYSPARK_PYTHON"] = sys.executable
os.environ["PYSPARK_DRIVER_PYTHON"] = sys.executable

JDBC_JAR = "file:///C:/sqljdbc_13.2.1.0_enu/sqljdbc_13.2/enu/jars/mssql-jdbc-13.2.1.jre11.jar"
AUTH_DLL = "C:/sqljdbc_13.2.1.0_enu/sqljdbc_13.2/enu/auth/x64"

SERVER = "localhost\\SQLEXPRESS" 
DATABASE = "DataWareHouse"
TABLE = "gold.fact_orders"
JDBC_URL = f"jdbc:sqlserver://{SERVER};databaseName={DATABASE};integratedSecurity=true;trustServerCertificate=true;"

spark = SparkSession.builder \
    .appName("UIT_InformationSystems_Project_Bondy") \
    .config("spark.jars", JDBC_JAR) \
    .config("spark.driver.extraLibraryPath", AUTH_DLL) \
    .master("local[*]") \
    .config("spark.driver.memory", "8g") \
    .getOrCreate()
spark.sparkContext.setLogLevel("ERROR")

df_raw = spark.read \
    .format('jdbc') \
    .option("url", JDBC_URL) \
    .option("dbtable", TABLE) \
    .option("driver", "com.microsoft.sqlserver.jdbc.SQLServerDriver") \
    .load()

# Data preprocessing
df_clean = df_raw.drop('fact_sk', 'customer_sk', 'order_id') \
                 .withColumn("reordered", F.col("reordered").cast("double")) 
avg_reorder = df_clean.groupby('product_sk') \
    .agg(F.avg('reordered').alias('avg_reordered'))
df_final = df_clean.join(avg_reorder, on='product_sk', how='left')
features = ["order_number", "order_dow", "order_hour_of_day", 
            "days_since_prior_order", "add_to_cart_order", "avg_reordered"]

for col in features:
    corr_val = df_final.stat.corr(col, "reordered")
    print(f"Tương quan {col:25}: {corr_val:.4f}")

# pipeline
assembler = VectorAssembler(inputCols=features, outputCol="features")
rf = RandomForestClassifier(labelCol="reordered", featuresCol="features")
paramGrid = ParamGridBuilder() \
    .addGrid(rf.numTrees, [20, 50]) \
    .addGrid(rf.maxDepth, [5, 10]) \
    .build()
evaluator_roc = BinaryClassificationEvaluator(labelCol="reordered", 
                                              rawPredictionCol="probability", 
                                              metricName="areaUnderROC")
cv = CrossValidator(estimator=rf,
                    estimatorParamMaps=paramGrid,
                    evaluator=evaluator_roc,
                    numFolds=3)

pipeline = Pipeline(stages=[assembler, cv])

#Train
train_data, test_data = df_final.randomSplit([0.8, 0.2], seed=42)
pipeline_model = pipeline.fit(train_data)
best_model = pipeline_model.stages[-1].bestModel
print(f"Best model: {best_model}")
predictions = pipeline_model.transform(test_data)
get_confidence = F.udf(lambda prob: float(prob[1]) if prob[1] > prob[0] else float(prob[0]), FloatType())
predictions = predictions.withColumn("confidence_score", F.round(get_confidence(F.col("probability")) * 100, 2))
predictions.select("features", "reordered", "prediction", "confidence_score").show(5, truncate=False)

# model evaluation
tp = predictions.filter((F.col("reordered") == 1.0) & (F.col("prediction") == 1.0)).count()
tn = predictions.filter((F.col("reordered") == 0.0) & (F.col("prediction") == 0.0)).count()
fp = predictions.filter((F.col("reordered") == 0.0) & (F.col("prediction") == 1.0)).count()
fn = predictions.filter((F.col("reordered") == 1.0) & (F.col("prediction") == 0.0)).count()

accuracy = (tp + tn) / (tp + tn + fp + fn)
precision = tp / (tp + fp)
recall = tp / (tp + fn)
f1 = 2 * (precision * recall) / (precision + recall)
roc_auc = evaluator_roc.evaluate(predictions)

print("-" * 35)
print(f"{'True Positives (TP)':25}: {tp}")
print(f"{'True Negatives (TN)':25}: {tn}")
print(f"{'False Positives (FP)':25}: {fp}")
print(f"{'False Negatives (FN)':25}: {fn}")
print("-" * 35)
print(f"Accuracy : {accuracy * 100:.2f}%")
print(f"Precision: {precision:.4f}")
print(f"Recall   : {recall:.4f}")
print(f"F1-Score : {f1:.4f}")
print(f"ROC-AUC  : {roc_auc:.4f}")
print("-" * 35)

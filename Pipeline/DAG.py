from airflow import DAG
from airflow.operators.python_operator import PythonOperator
from airflow.operators.bash import BashOperator
from datetime import datetime, timedelta
import os

from scripts.sqlQuery import bronze, silver, gold

FAKE_DATA_DIR = 'D:/Project/fakeData/'
SPARK_SCRIPT = 'D:/Project/Pipeline/Scripts/predict.py'
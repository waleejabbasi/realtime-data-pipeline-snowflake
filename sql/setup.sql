@"
CREATE WAREHOUSE IF NOT EXISTS pipeline_wh WAREHOUSE_SIZE='XSMALL' AUTO_SUSPEND=60 AUTO_RESUME=TRUE;
CREATE DATABASE IF NOT EXISTS pipeline_db;
CREATE SCHEMA IF NOT EXISTS pipeline_db.raw_schema;
CREATE SCHEMA IF NOT EXISTS pipeline_db.scd_schema;
USE DATABASE pipeline_db;
USE SCHEMA raw_schema;
USE WAREHOUSE pipeline_wh;

CREATE STORAGE INTEGRATION s3_integration
  TYPE = EXTERNAL_STAGE
  STORAGE_PROVIDER = 'S3'
  ENABLED = TRUE
  STORAGE_AWS_ROLE_ARN = 'arn:aws:iam::<AWS_ACCOUNT_ID>:role/snowflake-access-role'
  STORAGE_ALLOWED_LOCATIONS = ('s3://<YOUR_BUCKET_NAME>/raw/');

DESC INTEGRATION s3_integration;

CREATE OR REPLACE FILE FORMAT csv_format
  TYPE = 'CSV' FIELD_DELIMITER = ',' SKIP_HEADER = 1 FIELD_OPTIONALLY_ENCLOSED_BY = '"';

CREATE STAGE my_s3_stage
  URL = 's3://<YOUR_BUCKET_NAME>/raw/'
  STORAGE_INTEGRATION = s3_integration
  FILE_FORMAT = csv_format;

LIST @my_s3_stage;

CREATE TABLE raw_customer_data (
  customer_id STRING, name STRING, email STRING, address STRING,
  phone STRING, signup_date DATE, status STRING,
  load_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP()
);

CREATE OR REPLACE PIPE customer_pipe
  AUTO_INGEST = TRUE AS
  COPY INTO raw_customer_data (customer_id, name, email, address, phone, signup_date, status)
  FROM @my_s3_stage
  FILE_FORMAT = (FORMAT_NAME = csv_format)
  PATTERN = '.*customer_data.*\.csv';

SHOW PIPES;

CREATE STREAM raw_customer_stream ON TABLE raw_customer_data;

USE SCHEMA scd_schema;

CREATE TABLE scd1_customer (
  customer_id STRING PRIMARY KEY, name STRING, email STRING,
  address STRING, phone STRING, status STRING, updated_at TIMESTAMP
);

CREATE TABLE scd2_customer (
  surrogate_key STRING DEFAULT UUID_STRING(),
  customer_id STRING, name STRING, email STRING, address STRING,
  phone STRING, status STRING, start_date TIMESTAMP, end_date TIMESTAMP, is_current BOOLEAN
);

CREATE TASK refresh_pipe_task
  WAREHOUSE = pipeline_wh SCHEDULE = '1 MINUTE'
AS ALTER PIPE raw_schema.customer_pipe REFRESH;

CREATE TASK scd1_task
  WAREHOUSE = pipeline_wh SCHEDULE = '5 MINUTE'
WHEN SYSTEM`$STREAM_HAS_DATA('raw_schema.raw_customer_stream')
AS
MERGE INTO scd_schema.scd1_customer AS target
USING raw_schema.raw_customer_stream AS src
ON target.customer_id = src.customer_id
WHEN MATCHED THEN UPDATE SET
  target.name=src.name, target.email=src.email, target.address=src.address,
  target.phone=src.phone, target.status=src.status, target.updated_at=CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (customer_id,name,email,address,phone,status,updated_at)
VALUES (src.customer_id,src.name,src.email,src.address,src.phone,src.status,CURRENT_TIMESTAMP());

CREATE TASK scd2_task
  WAREHOUSE = pipeline_wh SCHEDULE = '5 MINUTE'
WHEN SYSTEM`$STREAM_HAS_DATA('raw_schema.raw_customer_stream')
AS
BEGIN
  UPDATE scd_schema.scd2_customer AS target
  SET end_date = CURRENT_TIMESTAMP(), is_current = FALSE
  FROM raw_schema.raw_customer_stream AS src
  WHERE target.customer_id = src.customer_id AND target.is_current = TRUE;
  INSERT INTO scd_schema.scd2_customer
    (customer_id,name,email,address,phone,status,start_date,end_date,is_current)
  SELECT customer_id,name,email,address,phone,status,CURRENT_TIMESTAMP(),NULL,TRUE
  FROM raw_schema.raw_customer_stream;
END;

ALTER TASK refresh_pipe_task RESUME;
ALTER TASK scd1_task RESUME;
ALTER TASK scd2_task RESUME;
"@ | Out-File -Encoding utf8 sql\setup.sql

Write-Host "sql/setup.sql ban gaya"
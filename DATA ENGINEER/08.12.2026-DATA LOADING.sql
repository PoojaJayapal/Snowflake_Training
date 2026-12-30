use role data_engineer;
use warehouse de_wh;
use database project_db;


create schema project_db.schema1;

create table my_table(
Name varchar,
Email varchar
);

insert into my_table values (
'Pooja', 'pooja@gmail.com'
);

select * from project_db.schema1.my_table;

drop table project_db.schema1.my_table;


use database project_db;
use schema schema1;

create stage my_azure_stage1
url = 'azure://hxwdecstorageaccount.blob.core.windows.net/container1'
credentials = (azure_sas_token = 'sv=2026-02-06&ss=bfqt&srt=co&sp=rwdlacupiytfx&se=2026-12-25T19:27:45Z&st=2026-12-08T11:12:45Z&spr=https&sig=wUsxUDmKPaLmAD8T6Viqz41I274R2zygV%2BDsQ270FSo%3D');

show stages;


list @my_azure_stage1;   --> list all files avai;able in the stage 

select $1 from @my_azure_stage1 limit 10;
select $1,$2,$3 from @my_azure_stage1 limit 20;

create or replace table my_lineitems 
like SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.LINEITEM;

create table my_lineitems
like SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.LINEITEM;

--now we are loading the azure dataset files in the snowflake table
copy into my_lineitems
from @my_azure_stage1;

select * from my_lineitems;

select count(*) from my_lineitems;


-------------------lets load customer piped CSV files----------
--create another stage now

create stage my_azure_stage2
url = 'azure://hxwdecstorageaccount.blob.core.windows.net/container2'
credentials = (azure_sas_token = 'sv=2026-02-06&ss=bfqt&srt=co&sp=rwdlacupiytfx&se=2026-12-25T19:27:45Z&st=2026-12-08T11:12:45Z&spr=https&sig=wUsxUDmKPaLmAD8T6Viqz41I274R2zygV%2BDsQ270FSo%3D');

show stages;

list @my_azure_stage2;

select $1,$2,$3 from @my_azure_stage2 limit 10;

--lets create the table 
create table my_customer (
Customer_ID numeric,
Customer_Name varchar,
Customer_Email varchar,
Customer_City varchar,
Customer_State varchar,
Customer_DOB date
);



copy into my_customer
from @my_azure_stage2;

----------------------------------------------

---snowflake stage has a default file format--
desc stage my_azure_stage2;

----lets create a file format object to process this new customer files while loading
create file format my_csv_pipe_format
type = csv
field_delimiter = '|'
skip_header = 1;


--data loading using the file format object -- will process data and load
copy into my_customer
from @my_azure_stage2
file_format = my_csv_pipe_format;


-- certain columns of our choice-use subquery in copy command to load 
create table my_customer_subset2 (
C_Name varchar,  --2nd
C_Email varchar,  --3rd
C_DOB date   --6th
);

copy into my_customer_subset2
from
(select $2,$3,$6 from @my_azure_stage2)
file_format = my_csv_pipe_format;

select * from my_customer_subset2;

-------09.12.2026------------
select * from PROJECT_DB.INFORMATION_SCHEMA.LOAD_HISTORY;

------------------Data Load Validations ------------

create stage my_azure_stage3
url = 'azure://hxwdecstorageaccount.blob.core.windows.net/container3'
credentials = (azure_sas_token = 'sv=2026-02-06&ss=bfqt&srt=co&sp=rwdlacupiytfx&se=2026-12-25T19:27:45Z&st=2026-12-08T11:12:45Z&spr=https&sig=wUsxUDmKPaLmAD8T6Viqz41I274R2zygV%2BDsQ270FSo%3D');

list @my_azure_stage3;

 create or replace table emp (
         first_name string ,
         last_name string ,
         email string ,
         streetaddress string ,
         city string ,
         start_date date
);

copy into emp
from @my_azure_stage3
validation_mode = 'return_errors';  --just check for errors in the staged files. This option will not load actual data

select * from emp;

copy into emp
from @my_azure_stage3;  --not loading

copy into emp
from @my_azure_stage3
on_error = continue;


-------------getting to know rejected record in past COPY command -- 
SELECT * FROM TABLE(VALIDATE(emp, JOB_ID => '01c8f3e1-0002-6a76-0010-290e0003c0a2'));

create or replace table rejected_data
as
SELECT ERROR,FILE,REJECTED_RECORD FROM TABLE(VALIDATE(emp, JOB_ID => '01c8f3e1-0002-6a76-0010-290e0003c0a2'));





-----------------Using INFER SCHEMA Function to identify Column name and also Create a Table
list @my_azure_stage2;
select $1,$2 from @my_azure_stage2;

//parse header for CSV
create file format my_custom_csv_infer
type = csv 
field_delimiter = '|'
parse_header= true;

-- Query the INFER_SCHEMA function.
SELECT * FROM TABLE (INFER_SCHEMA
        (
            LOCATION=>'@my_azure_stage2', FILE_FORMAT=>'my_custom_csv_infer'
        )
    );


CREATE TABLE my_customer_table
  USING TEMPLATE (
    SELECT ARRAY_AGG(OBJECT_CONSTRUCT(*))
      FROM TABLE(
        INFER_SCHEMA(
          LOCATION=>'@my_azure_stage2',
          FILE_FORMAT=>'my_custom_csv_infer'
        )
      ));

select * from my_customer_table;

copy into my_customer_table
from @my_azure_stage2
FILE_FORMAT=my_custom_csv_infer
MATCH_BY_COLUMN_NAME = case_insensitive;

select * from my_customer_table;


-----------------------------------schema evolution testing-------
alter file format my_custom_csv_infer
set
type = csv 
field_delimiter = '|'
parse_header = true
error_on_column_count_mismatch=false;

ALTER TABLE my_customer_table 
SET ENABLE_SCHEMA_EVOLUTION = TRUE;

select * from my_customer_table;

copy into my_customer_table
from @my_azure_stage2
FILE_FORMAT=my_custom_csv_infer
MATCH_BY_COLUMN_NAME = case_insensitive;

select * from my_customer_table;


----------------------------Data loading JSON (Semi Structured Data)-------------------------
create schema schema2;
use schema schema2;

create stage my_azure_json_stage4
url = 'azure://hxwdecstorageaccount.blob.core.windows.net/container4-json'
credentials = (azure_sas_token = 'sv=2026-02-06&ss=bfqt&srt=co&sp=rwdlacupiytfx&se=2026-12-25T19:27:45Z&st=2026-12-08T11:12:45Z&spr=https&sig=wUsxUDmKPaLmAD8T6Viqz41I274R2zygV%2BDsQ270FSo%3D');

create file format my_json_format
type = JSON;

create table my_json_customer_t (
column1 VARIANT
);

select * from my_json_customer_t;

copy into my_json_customer_t
from @my_azure_json_stage4
file_format = my_json_format;

--type casting query to convert variant to respective native data types
select
COLUMN1:first_name::STRING as First_Name,
COLUMN1:phone::STRING as Contact_Number,
COLUMN1:city::STRING as Customers_City
from my_json_customer_t;                       

select COLUMN1:signup_date:: DATE as Date from my_json_customer_t;




--------------Complex NESTED JSON File Data Laoding-------
list @my_azure_json_stage4;

create table order_json_t (
column1 variant
);

copy into order_json_t
from @my_azure_json_stage4/orders_nested.json
file_format = my_json_format;

select * from order_json_t; 





---access nested array inside this table-----

SELECT 
  o.column1:order_id::INT AS order_id,
  o.column1:order_date::DATE AS order_date,
  myitems.value:product_id::INT AS product_id,
  myitems.value:product_name::STRING AS product_name,
  myitems.value:quantity::INT AS quantity,
  myitems.value:price::DECIMAL(10,2) AS price,
  (myitems.value:quantity::INT * myitems.value:price::DECIMAL(10,2)) AS line_total
FROM order_json_t o,
  LATERAL FLATTEN(input => o.column1:items) myitems;





   create view my_orders_view
  as
  SELECT 
  o.column1:order_id::INT AS order_id,
  o.column1:order_date::DATE AS order_date,
  myitems.value:product_id::INT AS product_id,
  myitems.value:product_name::STRING AS product_name,
  myitems.value:quantity::INT AS quantity,
  myitems.value:price::DECIMAL(10,2) AS price,
  (myitems.value:quantity::INT * myitems.value:price::DECIMAL(10,2)) AS line_total
FROM order_json_t o,
  LATERAL FLATTEN(input => o.column1:items) myitems;

  select * from my_orders_view;


  -- 

  -- ============================================================================
-- METHOD 6: HANDLING DEEPLY NESTED JSON
-- ============================================================================

-- Load complex transactions
CREATE OR REPLACE TABLE transactions_raw (
  json_data VARIANT
);

COPY INTO transactioBANKING_RT.RAW.RAW_CC_TRANSACTIONSns_raw
FROM @json_stage/transactions_complex.json
FILE_FORMAT = json_format_ndjson;

-- Extract multi-level nested data
SELECT 
  json_data:transaction_id::STRING AS transaction_id,
  json_data:timestamp::TIMESTAMP AS timestamp,
  -- User profile
  json_data:user.user_id::INT AS user_id,
  json_data:user.profile.full_name::STRING AS full_name,
  json_data:user.profile.age::INT AS age,
  json_data:user.loyalty.tier::STRING AS loyalty_tier,
  json_data:user.loyalty.points::INT AS loyalty_points,
  -- Preferences
  json_data:user.profile.preferences.newsletter::BOOLEAN AS newsletter_subscribed,
  json_data:user.profile.preferences.notifications.email::BOOLEAN AS email_notifications,
  -- Cart totals
  json_data:cart.totals.grand_total::DECIMAL(10,2) AS order_total,
  -- Device info
  json_data:metadata.device.type::STRING AS device_type,
  json_data:metadata.device.os::STRING AS device_os,
  -- Location
  json_data:metadata.location.country::STRING AS country,
  json_data:metadata.location.coordinates.latitude::DECIMAL(10,6) AS latitude,
  json_data:metadata.location.coordinates.longitude::DECIMAL(10,6) AS longitude
FROM transactions_raw;

-- Flatten cart items with categories
SELECT 
  t.json_data:transaction_id::STRING AS transaction_id,
  t.json_data:user.user_id::INT AS user_id,
  items.value:sku::STRING AS product_sku,
  items.value:name::STRING AS product_name,
  items.value:category.main::STRING AS main_category,
  items.value:category.sub::STRING AS sub_category,
  items.value:pricing.base_price::DECIMAL(10,2) AS base_price,
  items.value:pricing.final_price::DECIMAL(10,2) AS final_price,
  items.value:quantity::INT AS quantity
FROM transactions_raw t,
  LATERAL FLATTEN(input => t.json_data:cart.items) items;

-- Flatten tags array within items
SELECT 
  t.json_data:transaction_id::STRING AS transaction_id,
  items.value:name::STRING AS product_name,
  tags.value::STRING AS tag
FROM transactions_raw t,
  LATERAL FLATTEN(input => t.json_data:cart.items) items,
  LATERAL FLATTEN(input => items.value:category.tags) tags;

   ----------------------------
 use schema schema1;
 
 create table my_lineitems_local
 like my_lineitems;  //used for data load from local on premises 
 show stages;

 ----------------------------


-----------------
create stage my_int_stage1;

put file://C:\LOCAL_DATA_DE\*.* @my_int_stage1;
----------------------------

list @my_azure_stage1;
select $1,$2,$3 from @my_azure_stage1 limit 10;

list @my_int_stage1;
select $1,$2,$3 from @my_int_stage1 limit 10;

copy into my_lineitems_local
from @my_int_stage1;

select * from my_lineitems_local limit 100;




------------------------------Data Load Solution with Email Alerting for Rejected Records using Stored Procs------------
 create schema schema3;
 use schema schema3;

 CREATE OR REPLACE TABLE emp (
    first_name   VARCHAR(50),
    last_name    VARCHAR(50),
    email        VARCHAR(100),
    street       VARCHAR(200),
    city         VARCHAR(100),
    start_date   DATE
);

CREATE TABLE IF NOT EXISTS load_audit_log (
    log_id          NUMBER AUTOINCREMENT PRIMARY KEY,
    load_run_id     VARCHAR(200),
    source_file     VARCHAR(500),
    row_number      NUMBER,
    rejected_record VARIANT,
    error_message   VARCHAR(2000),
    error_column    VARCHAR(200),
    loaded_rows     NUMBER,
    failed_rows     NUMBER,
    logged_at       TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);





CREATE OR REPLACE PROCEDURE load_emp_with_audit(
    stage_path   STRING,
    admin_email  STRING
)
RETURNS VARIANT
LANGUAGE JAVASCRIPT
EXECUTE AS CALLER
AS
$$
  // ── STEP 1: createStatement first — needed for getQueryId() ─────────
  var copyStmt = snowflake.createStatement({ sqlText:
    "COPY INTO emp " +
    "FROM " + STAGE_PATH + " " +
    "FILE_FORMAT = (TYPE = CSV " +
    "               FIELD_OPTIONALLY_ENCLOSED_BY = '\"' " +
    "               DATE_FORMAT = 'MM/DD/YYYY' " +
    "               NULL_IF = ('NULL','null','')) " +
    "ON_ERROR = CONTINUE"
  });

  // ── STEP 2: Execute — positional indexes only ────────────────────────
  // COPY result columns: 1=file, 2=status, 3=rows_parsed,
  //                      4=rows_loaded, 5=error_limit, 6=errors_seen
  var copyResult = copyStmt.execute();
  copyResult.next();

  var sourceFile  = copyResult.getColumnValue(1);
  var rowsParsed  = copyResult.getColumnValue(3);
  var rowsLoaded  = copyResult.getColumnValue(4);
  var errorsCount = copyResult.getColumnValue(6);
  var jobId       = copyStmt.getQueryId();

  var summary = {
    job_id:       jobId,
    source_file:  sourceFile,
    rows_parsed:  rowsParsed,
    rows_loaded:  rowsLoaded,
    errors_found: errorsCount,
    status:       errorsCount > 0 ? 'COMPLETED_WITH_ERRORS' : 'SUCCESS'
  };

  // ── STEP 3: If errors — log and email ───────────────────────────────
  if (errorsCount > 0) {

    // KEY FIX: Let Snowflake SQL handle REJECTED_RECORD directly.
    // Never pull it into JavaScript — pass all values as SQL literals.
    // Only pull ERROR and ERROR_COLUMN_NAME into JS for the email body.
    snowflake.execute({ sqlText:
      "INSERT INTO load_audit_log " +
      "(load_run_id, source_file, row_number, " +
      " rejected_record, error_message, error_column, " +
      " loaded_rows, failed_rows) " +
      "SELECT " +
      "'" + jobId + "', " +
      "'" + sourceFile + "', " +
      "ROW_NUMBER, " +
      "TO_VARIANT(REJECTED_RECORD), " +
      "ERROR, " +
      "COLUMN_NAME, " +
      rowsLoaded + ", " +
      errorsCount + " " +
      "FROM TABLE(VALIDATE(emp, JOB_ID => '_last'))"
    });

    // Now pull just ERROR and ERROR_COLUMN_NAME into JS for the email
    // These are plain strings — safe to use in JavaScript
    var valResult = snowflake.execute({
      sqlText: "SELECT ROW_NUMBER, ERROR, COLUMN_NAME " +
               "FROM TABLE(VALIDATE(emp, JOB_ID => '_last'))"
    });

    var rejectedRows = [];
    while (valResult.next()) {
      rejectedRows.push({
        row:    valResult.getColumnValue(1),
        error:  String(valResult.getColumnValue(2) || 'UNKNOWN'),
        column: String(valResult.getColumnValue(3) || 'UNKNOWN')
      });
    }

    // ── STEP 4: Build email body ─────────────────────────────────────
    var errorLines = rejectedRows.map(function(r){
      return '  Row ' + r.row + ' | Column: ' + r.column + ' | ' + r.error;
    }).join('\n');

    var emailBody =
      'Snowflake Data Load - Error Notification\n' +
      '==========================================\n' +
      'Job ID       : ' + jobId       + '\n' +
      'Source File  : ' + sourceFile  + '\n' +
      'Rows Parsed  : ' + rowsParsed  + '\n' +
      'Rows Loaded  : ' + rowsLoaded  + '\n' +
      'Rows Rejected: ' + errorsCount + '\n\n' +
      'REJECTED ROW DETAILS:\n' +
      errorLines + '\n\n' +
      'Query audit log:\n' +
      "SELECT * FROM load_audit_log WHERE load_run_id = '" + jobId + "';";

    // ── STEP 5: Send email ───────────────────────────────────────────
    snowflake.execute({ sqlText:
      "CALL SYSTEM$SEND_EMAIL(" +
      "'email_notify_int', " +
      "'" + ADMIN_EMAIL + "', " +
      "'[SNOWFLAKE ALERT] Data Load Errors in EMP table', " +
      "'" + emailBody.replace(/'/g,"''").replace(/\n/g,'\\n') + "'" +
      ")"
    });

    summary.email_sent = true;
    summary.email_to   = ADMIN_EMAIL;
  }

  return summary;
$$;



----------------------------------
CALL load_emp_with_audit(
    '@MY_AZURE_JSON_STAGE5/employees_good.csv',
    'poojajayapal10@gmail.com'
);


----------------------using table stage-------------------------------------
use schema schema1;
select count(*) from my_lineitems_local;
list @%my_lineitems_local; ---table's stage

--put file://C:\localdata\*.* @%my_lineitems_local;

copy into my_lineitems_local
from @%my_lineitems_local;



----------------------using users stage-------------------------------------
use schema schema1;
select count(*) from my_lineitems_local;
list @~;    ---user's stage

--put file://C:\localdata\*.* @~;

copy into my_lineitems_local
from @~;





------------18.12.2026------------

use schema banking_rt.raw;

CREATE OR REPLACE STREAM STR_CC_TRANSACTIONS
ON TABLE BANKING_RT.RAW.RAW_CC_TRANSACTIONS;
----------------------
CREATE OR REPLACE SCHEMA CURATED; --De-Duplicated Data
CREATE OR REPLACE SCHEMA DT;  --Dynamic Table with business metrics for analysis
CREATE OR REPLACE SCHEMA MART; --BI /Analyst and analyze data
CREATE OR REPLACE SCHEMA UTILS; -- UDF for data analysis


-------------------
USE SCHEMA CURATED;
CREATE OR REPLACE TABLE CC_TRANSACTIONS like BANKING_RT.RAW.RAW_CC_TRANSACTIONS;

CREATE TASK MERGE_TASK
warehouse = DE_WH
SCHEDULE = '1 MINUTE'
    WHEN SYSTEM$STREAM_HAS_DATA('BANKING_RT.RAW.STR_CC_TRANSACTIONS')
as
MERGE INTO CURATED.CC_TRANSACTIONS T
USING RAW.STR_CC_TRANSACTIONS S
ON T.TRANSACTION_ID = S.TRANSACTION_ID

WHEN MATCHED THEN
UPDATE SET
    CARD_NUMBER        = S.CARD_NUMBER,
    CUSTOMER_ID        = S.CUSTOMER_ID,
    MERCHANT_ID        = S.MERCHANT_ID,
    MERCHANT_NAME      = S.MERCHANT_NAME,
    TERMINAL_ID        = S.TERMINAL_ID,
    CHANNEL            = S.CHANNEL,
    TRANSACTION_AMOUNT = S.TRANSACTION_AMOUNT,
    CURRENCY           = S.CURRENCY,
    CITY               = S.CITY,
    COUNTRY            = S.COUNTRY,
    TRANSACTION_TS     = S.TRANSACTION_TS,
    STATUS             = S.STATUS

WHEN NOT MATCHED THEN
INSERT (
    TRANSACTION_ID,
    CARD_NUMBER,
    CUSTOMER_ID,
    MERCHANT_ID,
    MERCHANT_NAME,
    TERMINAL_ID,
    CHANNEL,
    TRANSACTION_AMOUNT,
    CURRENCY,
    CITY,
    COUNTRY,
    TRANSACTION_TS,
    STATUS
)
VALUES (
    S.TRANSACTION_ID,
    S.CARD_NUMBER,
    S.CUSTOMER_ID,
    S.MERCHANT_ID,
    S.MERCHANT_NAME,
    S.TERMINAL_ID,
    S.CHANNEL,
    S.TRANSACTION_AMOUNT,
    S.CURRENCY,
    S.CITY,
    S.COUNTRY,
    S.TRANSACTION_TS,
    S.STATUS
);



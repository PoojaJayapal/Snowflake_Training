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










-----------------------------
USE SCHEMA DT;

CREATE OR REPLACE DYNAMIC TABLE DT_CUSTOMER_SPENDING
TARGET_LAG = '1 minute'
WAREHOUSE = DE_WH
AS
SELECT
    CUSTOMER_ID,
    COUNT(*)                         AS TRANSACTION_COUNT,
    SUM(TRANSACTION_AMOUNT)          AS TOTAL_SPEND,
    AVG(TRANSACTION_AMOUNT)          AS AVG_AMOUNT,
    MAX(TRANSACTION_TS)              AS LAST_TRANSACTION_TS
FROM CURATED.CC_TRANSACTIONS
GROUP BY CUSTOMER_ID;









CREATE OR REPLACE DYNAMIC TABLE DT_MERCHANT_SUMMARY
TARGET_LAG = '1 minute'
WAREHOUSE = DE_WH
AS
SELECT
    MERCHANT_NAME,
    COUNT(*)                    AS TRANSACTION_COUNT,
    SUM(TRANSACTION_AMOUNT)     AS TOTAL_REVENUE,
    AVG(TRANSACTION_AMOUNT)     AS AVG_TRANSACTION,
    MAX(TRANSACTION_TS)         AS LAST_TRANSACTION
FROM CURATED.CC_TRANSACTIONS
GROUP BY MERCHANT_NAME;


CREATE OR REPLACE DYNAMIC TABLE DT_CITY_SUMMARY
TARGET_LAG = '1 minute'
WAREHOUSE = DE_WH
AS
SELECT
    CITY,
    COUNT(*)                    AS TRANSACTION_COUNT,
    SUM(TRANSACTION_AMOUNT)     AS TOTAL_AMOUNT,
    AVG(TRANSACTION_AMOUNT)     AS AVG_TRANSACTION,
    MAX(TRANSACTION_TS)         AS LAST_TRANSACTION
FROM CURATED.CC_TRANSACTIONS
GROUP BY CITY;




-----------------
USE SCHEMA MART;

CREATE OR REPLACE VIEW VW_CUSTOMER_SPENDING
AS
SELECT *
FROM DT.DT_CUSTOMER_SPENDING;

CREATE OR REPLACE VIEW VW_MERCHANT_PERFORMANCE
AS
SELECT *
FROM DT.DT_MERCHANT_SUMMARY;

CREATE OR REPLACE VIEW VW_CITY_ANALYTICS
AS
SELECT *
FROM DT.DT_CITY_SUMMARY;




-----------------
show dynamic tables in schema DT;
show tasks in schema CURATED;
alter task BANKING_RT.CURATED.MERGE_TASK resume;
--------------------------
use role data_engineer;
use warehouse de_wh;

CREATE SCHEMA AUDIT;
CREATE SCHEMA ORCHESTRATION;
---------------------------
----------------ENHANCING BANKING PROJECT with Audit and Data Quality Checks-

--Create Audit Table
CREATE OR REPLACE TABLE BANKING_RT.AUDIT.PIPELINE_AUDIT
(
    RUN_TIME          TIMESTAMP,
    PIPELINE_NAME     STRING,
    TASK_NAME         STRING,
    STATUS            STRING,
    MESSAGE           STRING
);

--Create Data Quality Results Table
CREATE OR REPLACE TABLE BANKING_RT.AUDIT.DATA_QUALITY_RESULTS
(
    CHECK_TIME        TIMESTAMP,
    CHECK_NAME        STRING,
    RESULT            STRING,
    FAILED_RECORDS    NUMBER
);

select * from BANKING_RT.AUDIT.PIPELINE_AUDIT;
select * from BANKING_RT.AUDIT.DATA_QUALITY_RESULTS;
---------------

----------------THIS IS NOT WORKING FOR ME-----------
alter task BANKING_RT.CURATED.MERGE_TASK suspend;
drop task BANKING_RT.CURATED.MERGE_TASK;
alter dynamic table BANKING_RT.DT.DT_CITY_SUMMARY suspend;
alter dynamic table BANKING_RT.DT.DT_CUSTOMER_SPENDING suspend;
alter dynamic table BANKING_RT.DT.DT_MERCHANT_SUMMARY suspend;

----------------------------------------------------------------

--------------------------
USE SCHEMA ORCHESTRATION;

--Create the old Merge Task and new 2 audit tasks here
CREATE OR REPLACE TASK BANKING_RT.ORCHESTRATION.TASK_MERGE_TRANSACTIONS
WAREHOUSE = DE_WH
SCHEDULE = '1 MINUTE'
WHEN SYSTEM$STREAM_HAS_DATA('BANKING_RT.RAW.STR_CC_TRANSACTIONS')
AS

MERGE INTO BANKING_RT.CURATED.CC_TRANSACTIONS T
USING BANKING_RT.RAW.STR_CC_TRANSACTIONS S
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
INSERT
(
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

VALUES
(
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


CREATE OR REPLACE TASK BANKING_RT.ORCHESTRATION.TASK_PIPELINE_AUDIT
WAREHOUSE = DE_WH
AFTER BANKING_RT.ORCHESTRATION.TASK_MERGE_TRANSACTIONS
AS

INSERT INTO BANKING_RT.AUDIT.PIPELINE_AUDIT
(
    RUN_TIME,
    PIPELINE_NAME,
    TASK_NAME,
    STATUS,
    MESSAGE
)

SELECT
CURRENT_TIMESTAMP,
'SNOWPIPE STREAMING',
'TASK_PIPELINE_AUDIT',
'SUCCESS',
'Merge completed successfully';



----------------
ALTER TASK BANKING_RT.ORCHESTRATION.TASK_DATA_QUALITY_CHECK RESUME;
ALTER TASK BANKING_RT.ORCHESTRATION.TASK_PIPELINE_AUDIT RESUME;
ALTER TASK BANKING_RT.ORCHESTRATION.TASK_MERGE_TRANSACTIONS RESUME;

alter dynamic table BANKING_RT.DT.DT_CITY_SUMMARY resume;
alter dynamic table BANKING_RT.DT.DT_CUSTOMER_SPENDING resume;
alter dynamic table BANKING_RT.DT.DT_MERCHANT_SUMMARY resume;


select * from BANKING_RT.AUDIT.DATA_QUALITY_RESULTS;

//change the no.of rowsto 10 in app.py and upload again and check duplicates
//change id in app.py file and execute
//suspend all

ALTER TASK BANKING_RT.ORCHESTRATION.TASK_DATA_QUALITY_CHECK suspend;
ALTER TASK BANKING_RT.ORCHESTRATION.TASK_PIPELINE_AUDIT suspend;
ALTER TASK BANKING_RT.ORCHESTRATION.TASK_MERGE_TRANSACTIONS suspend;

alter dynamic table BANKING_RT.DT.DT_CITY_SUMMARY suspend;
alter dynamic table BANKING_RT.DT.DT_CUSTOMER_SPENDING suspend;
alter dynamic table BANKING_RT.DT.DT_MERCHANT_SUMMARY suspend;








-------------21.12.2026----------
CREATE OR REPLACE FUNCTION GET_DISCOUNT(amount FLOAT)
RETURNS FLOAT
LANGUAGE PYTHON
RUNTIME_VERSION='3.11'
PACKAGES=('pandas')
HANDLER='calculate_discount'
AS
$$
import pandas as pd

def calculate_discount(amounts: pd.Series) -> pd.Series:

    return amounts * 0.95
$$;

-----------
SELECT

TRANSACTION_ID,

TRANSACTION_AMOUNT,

GET_DISCOUNT(TRANSACTION_AMOUNT) AS DISCOUNTED_AMOUNT

FROM BANKING_RT.CURATED.CC_TRANSACTIONS;





---------------------------------
CREATE OR REPLACE PROCEDURE GET_TRANSACTION_COUNT()
RETURNS STRING
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
AS
$$
from snowflake.snowpark import Session

def run(session: Session):

    count = session.sql("""

        SELECT COUNT(*)

        FROM BANKING_RT.CURATED.CC_TRANSACTIONS

    """).collect()[0][0]

    return f"Total Transactions = {count}"
$$;
------------
CALL GET_TRANSACTION_COUNT();



----------------------------------
USE SCHEMA PROJECT_DB.SCHEMA1;

CREATE OR REPLACE TABLE Employee(emp_id INT, emp_name varchar,emp_address varchar);

create sequence if not exists emp_id;

CREATE OR REPLACE PROCEDURE employee_insert(name varchar, address varchar)
RETURNS VARCHAR
LANGUAGE JAVASCRIPT
AS
$$
var command = "INSERT INTO Employee (emp_id, emp_name, emp_address) VALUES (emp_id.nextval, '"+NAME+"','"+ADDRESS+"')";
var cmd_dict = {sqlText: command};
var stmt = snowflake.createStatement(cmd_dict);
var rs = stmt.execute();
return 'success';
$$;

//In the first section, we define the SPs name, parameters, return value, and language. Then between the $$, we write the actual code. Now that everything is setup, we can use the SP with the CALL command

CALL employee_insert('Lucas','Los Angeles');
CALL employee_insert('Lucas','Los Angeles');





-----------SCALAR FUNCTION----------------

-- Create and use a Scalar SQL User Defined Function (UDF).
-- ------------
-- Business Scenario

-- The bank wants to calculate GST (18%) on every transaction amount
-- -------------------
-- Instead of repeatedly writing:

-- TRANSACTION_AMOUNT * 1.18

-- developers create a reusable function.
-- -------------
USE DATABASE BANKING_RT;

USE SCHEMA UTILS;

CREATE OR REPLACE FUNCTION ADD_GST(amount NUMBER(10,2))
RETURNS NUMBER(10,2)

AS
$$
    amount * 1.18
$$;
-------------
SELECT

TRANSACTION_ID,

TRANSACTION_AMOUNT,

BANKING_RT.FUNCTIONS.ADD_GST(TRANSACTION_AMOUNT) AS AMOUNT_WITH_GST

FROM BANKING_RT.CURATED.CC_TRANSACTIONS;
------------------
| Type           | Language   | Returns       |
| -------------- | ---------- | ------------- |
| SQL Scalar UDF | SQL        | One value     |
| Python UDF     | Python     | One value     |
| Table Function | SQL/Python | Multiple rows |

------------------
-- Without UDF

SELECT
TRANSACTION_AMOUNT,
TRANSACTION_AMOUNT * 1.18
FROM CURATED.CC_TRANSACTIONS;

-- With UDF

SELECT
TRANSACTION_AMOUNT,
ADD_GST(TRANSACTION_AMOUNT)
FROM CURATED.CC_TRANSACTIONS;

------------
-- Summary

-- CREATE FUNCTION
-- Scalar SQL UDF
-- Calling a UDF
-- Reusing business logic
-----------


-- Objective

-- Create a Table Function that returns all transactions for a given city in the form of a table
-- --------------

-- Business Scenario

-- The Operations team wants to retrieve all transactions for a specific city.

-- Instead of writing:

SELECT *
FROM BANKING_RT.CURATED.CC_TRANSACTIONS
WHERE CITY='Hyderabad';

----------------they want to call a reusable function.
CREATE OR REPLACE FUNCTION GET_TRANSACTIONS_BY_CITY(city_name STRING)

RETURNS TABLE
(
    TRANSACTION_ID NUMBER,
    CUSTOMER_ID NUMBER,
    TRANSACTION_AMOUNT NUMBER(10,2),
    CITY STRING,
    STATUS STRING
)

AS
$$
SELECT
    TRANSACTION_ID,
    CUSTOMER_ID,
    TRANSACTION_AMOUNT,
    CITY,
    STATUS
FROM BANKING_RT.CURATED.CC_TRANSACTIONS
WHERE CITY = city_name
$$;

----------------
SELECT *
FROM TABLE(
    BANKING_RT.FUNCTIONS.GET_TRANSACTIONS_BY_CITY('Hyderabad')
);
-----------
SELECT *
FROM TABLE(
    BANKING_RT.FUNCTIONS.GET_TRANSACTIONS_BY_CITY('Mumbai')
);
-- ---------Diff between Scalar and Tabular 

-- Scalar Function:
-- SELECT
-- ADD_GST(1000);

-- Table Function:
-- SELECT *
-- FROM TABLE(
-- GET_TRANSACTIONS_BY_CITY('Hyderabad')
-- );

-- ------------
-- | Object           | Returns        | Invoked Using                             |
-- | ---------------- | -------------- | ----------------------------------------- |
-- | Scalar UDF       | One value      | `SELECT FUNCTION_NAME(...)`               |
-- | Python UDF       | One value      | `SELECT FUNCTION_NAME(...)`               |
-- | Table Function   | Multiple rows  | `SELECT * FROM TABLE(FUNCTION_NAME(...))` |
-- | Stored Procedure | Executes logic | `CALL PROCEDURE_NAME(...)`                |







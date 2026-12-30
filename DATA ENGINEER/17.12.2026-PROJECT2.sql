use role data_engineer;
use warehouse de_wh;

CREATE DATABASE IF NOT EXISTS project_db2;

-- Staging: transient means no Fail-Safe overhead
CREATE OR REPLACE TRANSIENT SCHEMA project_db2.staging_schema;

-- Prod: 90-day Time Travel for compliance
CREATE OR REPLACE SCHEMA project_db2.prod_schema
  DATA_RETENTION_TIME_IN_DAYS = 90;

USE SCHEMA project_db2.staging_schema;
---------------------------------------------
CREATE OR REPLACE TRANSIENT TABLE parking_new (
  Summons_Number                    NUMBER,
  Plate_ID                          VARCHAR,
  Registration_State                VARCHAR,
  Plate_Type                        VARCHAR,
  Issue_Date                        DATE,
  Violation_Code                    NUMBER,
  Vehicle_Body_Type                 VARCHAR,
  Vehicle_Make                      VARCHAR,
  Issuing_Agency                    VARCHAR,
  Street_Code1                      NUMBER,
  Street_Code2                      NUMBER,
  Street_Code3                      NUMBER,
  Vehicle_Expiration_Date           NUMBER,
  Violation_Location                VARCHAR,
  Violation_Precinct                NUMBER,
  Issuer_Precinct                   NUMBER,
  Issuer_Code                       NUMBER,
  Issuer_Command                    VARCHAR,
  Issuer_Squad                      VARCHAR,
  Violation_Time                    VARCHAR,
  Time_First_Observed               VARCHAR,
  Violation_County                  VARCHAR,
  Violation_In_Front_Of_Or_Opposite VARCHAR,
  House_Number                      VARCHAR,
  Street_Name                       VARCHAR,
  Intersecting_Street               VARCHAR,
  Date_First_Observed               NUMBER,
  Law_Section                       NUMBER,
  Sub_Division                      VARCHAR,
  Violation_Legal_Code              VARCHAR,
  Days_Parking_In_Effect            VARCHAR,
  From_Hours_In_Effect              VARCHAR,
  To_Hours_In_Effect                VARCHAR,
  Vehicle_Color                     VARCHAR,
  Unregistered_Vehicle              VARCHAR,
  Vehicle_Year                      NUMBER,
  Meter_Number                      VARCHAR,
  Feet_From_Curb                    NUMBER,
  Violation_Post_Code               VARCHAR,
  Violation_Description             VARCHAR,
  No_Standing_or_Stopping_Violation VARCHAR,
  Hydrant_Violation                 VARCHAR,
  Double_Parking_Violation          VARCHAR,
  Latitude                          VARCHAR,
  Longitude                         VARCHAR,
  Community_Board                   VARCHAR,
  Community_Council                 VARCHAR,
  Census_Tract                      VARCHAR,
  BIN                               VARCHAR,
  BBL                               VARCHAR,
  NTA                               VARCHAR
);
--------------------------
------------------prepare for cloud data ingestion into staging parking table

create stage my_azure_parking_stage
url = 'azure://hxwdecstorageaccount.blob.core.windows.net/parking-data'
credentials = (azure_sas_token = 'sv=2026-02-06&ss=bfqt&srt=co&sp=rwdlacupiytfx&se=2026-12-25T19:27:45Z&st=2026-12-08T11:12:45Z&spr=https&sig=wUsxUDmKPaLmAD8T6Viqz41I274R2zygV%2BDsQ270FSo%3D');

list @my_azure_parking_stage;

CREATE OR REPLACE TASK AZURE_PARKING_DATA_LOAD_TASK
WAREHOUSE = de_wh
SCHEDULE = '1 minute'
AS
copy into PARKING_NEW
from @my_azure_parking_stage
ON_ERROR='CONTINUE'
file_format = (type = 'csv',error_on_column_count_mismatch=false);
------------------------------------------------------------------------


-- NY prod table
CREATE OR REPLACE TABLE project_db2.prod_schema.ny_parking_table
  LIKE project_db2.staging_schema.parking_new;

-- NJ prod table
CREATE OR REPLACE TABLE project_db2.prod_schema.nj_parking_table
  LIKE project_db2.staging_schema.parking_new;

CREATE OR REPLACE TABLE project_db2.staging_schema.parking_rejected (
  Reject_ID        NUMBER AUTOINCREMENT PRIMARY KEY,
  Reject_Timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP(),
  Reject_Reason    VARCHAR,   -- plain-English reason why this row was rejected
  Source_File      VARCHAR,   -- which file: xaa, xab, or xac
  Summons_Number   VARCHAR,
  Plate_ID         VARCHAR,
  Registration_State VARCHAR,
  Vehicle_Make     VARCHAR,
  Vehicle_Year     NUMBER
);

----------------------
use schema staging_schema;
-- Stream for the rejection task
CREATE OR REPLACE STREAM reject_check_stream ON TABLE parking_new;

-- Streams for the NY and NJ MERGE tasks (created in Part 2)
CREATE OR REPLACE STREAM ny_parking_stream   ON TABLE parking_new;
CREATE OR REPLACE STREAM nj_parking_stream   ON TABLE parking_new;

CREATE OR REPLACE TASK business_rule_reject_task
  WAREHOUSE = de_wh
  SCHEDULE  = '1 minute'
  WHEN SYSTEM$STREAM_HAS_DATA('reject_check_stream')
AS
INSERT INTO project_db2.staging_schema.parking_rejected (
  Reject_Reason,
  Summons_Number, Plate_ID, Registration_State, Vehicle_Make, Vehicle_Year
)
SELECT
  CASE
    WHEN Vehicle_Year = 0                        THEN 'Vehicle Year is 0 (unknown)'
    WHEN Vehicle_Make IS NULL OR Vehicle_Make='' THEN 'Vehicle Make is missing'
    WHEN Registration_State = '99'               THEN 'Invalid state code 99'
  END                    AS Reject_Reason,
  Summons_Number::VARCHAR,
  Plate_ID,
  Registration_State,
  Vehicle_Make,
  Vehicle_Year
FROM reject_check_stream
WHERE METADATA$ACTION = 'INSERT'
  AND (
        Vehicle_Year = 0
     OR Vehicle_Make IS NULL OR Vehicle_Make = ''
     OR Registration_State = '99'
  );

    CREATE OR REPLACE TASK ny_parking_new_task
  WAREHOUSE = de_wh
  SCHEDULE  = '1 minute'
  WHEN SYSTEM$STREAM_HAS_DATA('ny_parking_stream')
AS
MERGE INTO project_db2.prod_schema.ny_parking_table AS tgt
USING (
  SELECT * FROM ny_parking_stream
  WHERE  Registration_State = 'NY'
    AND  METADATA$ACTION    = 'INSERT'
    AND  Vehicle_Year      != 0
    AND  Vehicle_Make IS NOT NULL
    AND  Vehicle_Make      != ''
    AND  Registration_State != '99'
) AS src ON tgt.Summons_Number = src.Summons_Number

WHEN MATCHED THEN UPDATE SET
  tgt.Plate_ID              = src.Plate_ID,
  tgt.Issue_Date            = src.Issue_Date,
  tgt.Violation_Code        = src.Violation_Code,
  tgt.Vehicle_Make          = src.Vehicle_Make,
  tgt.Vehicle_Year          = src.Vehicle_Year,
  tgt.Street_Name           = src.Street_Name,
  tgt.Violation_Description = src.Violation_Description

WHEN NOT MATCHED THEN INSERT (
  Summons_Number, Plate_ID, Registration_State, Plate_Type, Issue_Date,
  Violation_Code, Vehicle_Body_Type, Vehicle_Make, Issuing_Agency,
  Street_Code1, Street_Code2, Street_Code3, Vehicle_Expiration_Date,
  Violation_Location, Violation_Precinct, Issuer_Precinct, Issuer_Code,
  Issuer_Command, Issuer_Squad, Violation_Time, Time_First_Observed,
  Violation_County, Violation_In_Front_Of_Or_Opposite, House_Number,
  Street_Name, Intersecting_Street, Date_First_Observed, Law_Section,
  Sub_Division, Violation_Legal_Code, Days_Parking_In_Effect,
  From_Hours_In_Effect, To_Hours_In_Effect, Vehicle_Color,
  Unregistered_Vehicle, Vehicle_Year, Meter_Number, Feet_From_Curb,
  Violation_Post_Code, Violation_Description,
  No_Standing_or_Stopping_Violation, Hydrant_Violation,
  Double_Parking_Violation, Latitude, Longitude, Community_Board,
  Community_Council, Census_Tract, BIN, BBL, NTA
) VALUES (
  src.Summons_Number, src.Plate_ID, src.Registration_State, src.Plate_Type, src.Issue_Date,
  src.Violation_Code, src.Vehicle_Body_Type, src.Vehicle_Make, src.Issuing_Agency,
  src.Street_Code1, src.Street_Code2, src.Street_Code3, src.Vehicle_Expiration_Date,
  src.Violation_Location, src.Violation_Precinct, src.Issuer_Precinct, src.Issuer_Code,
  src.Issuer_Command, src.Issuer_Squad, src.Violation_Time, src.Time_First_Observed,
  src.Violation_County, src.Violation_In_Front_Of_Or_Opposite, src.House_Number,
  src.Street_Name, src.Intersecting_Street, src.Date_First_Observed, src.Law_Section,
  src.Sub_Division, src.Violation_Legal_Code, src.Days_Parking_In_Effect,
  src.From_Hours_In_Effect, src.To_Hours_In_Effect, src.Vehicle_Color,
  src.Unregistered_Vehicle, src.Vehicle_Year, src.Meter_Number, src.Feet_From_Curb,
  src.Violation_Post_Code, src.Violation_Description,
  src.No_Standing_or_Stopping_Violation, src.Hydrant_Violation,
  src.Double_Parking_Violation, src.Latitude, src.Longitude, src.Community_Board,
  src.Community_Council, src.Census_Tract, src.BIN, src.BBL, src.NTA
);

CREATE OR REPLACE TASK nj_parking_new_task
  WAREHOUSE = de_wh
  SCHEDULE  = '1 minute'
  WHEN SYSTEM$STREAM_HAS_DATA('nj_parking_stream')
AS
MERGE INTO project_db2.prod_schema.nj_parking_table AS tgt
USING (
  SELECT * FROM nj_parking_stream
  WHERE  Registration_State = 'NJ'
    AND  METADATA$ACTION    = 'INSERT'
    AND  Vehicle_Year      != 0
    AND  Vehicle_Make IS NOT NULL
    AND  Vehicle_Make      != ''
    AND  Registration_State != '99'
) AS src ON tgt.Summons_Number = src.Summons_Number

WHEN MATCHED THEN UPDATE SET
  tgt.Plate_ID              = src.Plate_ID,
  tgt.Issue_Date            = src.Issue_Date,
  tgt.Violation_Code        = src.Violation_Code,
  tgt.Vehicle_Make          = src.Vehicle_Make,
  tgt.Vehicle_Year          = src.Vehicle_Year,
  tgt.Street_Name           = src.Street_Name,
  tgt.Violation_Description = src.Violation_Description

WHEN NOT MATCHED THEN INSERT (
  Summons_Number, Plate_ID, Registration_State, Plate_Type, Issue_Date,
  Violation_Code, Vehicle_Body_Type, Vehicle_Make, Issuing_Agency,
  Street_Code1, Street_Code2, Street_Code3, Vehicle_Expiration_Date,
  Violation_Location, Violation_Precinct, Issuer_Precinct, Issuer_Code,
  Issuer_Command, Issuer_Squad, Violation_Time, Time_First_Observed,
  Violation_County, Violation_In_Front_Of_Or_Opposite, House_Number,
  Street_Name, Intersecting_Street, Date_First_Observed, Law_Section,
  Sub_Division, Violation_Legal_Code, Days_Parking_In_Effect,
  From_Hours_In_Effect, To_Hours_In_Effect, Vehicle_Color,
  Unregistered_Vehicle, Vehicle_Year, Meter_Number, Feet_From_Curb,
  Violation_Post_Code, Violation_Description,
  No_Standing_or_Stopping_Violation, Hydrant_Violation,
  Double_Parking_Violation, Latitude, Longitude, Community_Board,
  Community_Council, Census_Tract, BIN, BBL, NTA
) VALUES (
  src.Summons_Number, src.Plate_ID, src.Registration_State, src.Plate_Type, src.Issue_Date,
  src.Violation_Code, src.Vehicle_Body_Type, src.Vehicle_Make, src.Issuing_Agency,
  src.Street_Code1, src.Street_Code2, src.Street_Code3, src.Vehicle_Expiration_Date,
  src.Violation_Location, src.Violation_Precinct, src.Issuer_Precinct, src.Issuer_Code,
  src.Issuer_Command, src.Issuer_Squad, src.Violation_Time, src.Time_First_Observed,
  src.Violation_County, src.Violation_In_Front_Of_Or_Opposite, src.House_Number,
  src.Street_Name, src.Intersecting_Street, src.Date_First_Observed, src.Law_Section,
  src.Sub_Division, src.Violation_Legal_Code, src.Days_Parking_In_Effect,
  src.From_Hours_In_Effect, src.To_Hours_In_Effect, src.Vehicle_Color,
  src.Unregistered_Vehicle, src.Vehicle_Year, src.Meter_Number, src.Feet_From_Curb,
  src.Violation_Post_Code, src.Violation_Description,
  src.No_Standing_or_Stopping_Violation, src.Hydrant_Violation,
  src.Double_Parking_Violation, src.Latitude, src.Longitude, src.Community_Board,
  src.Community_Council, src.Census_Tract, src.BIN, src.BBL, src.NTA
);
--Data loading TASK
ALTER TASK AZURE_PARKING_DATA_LOAD_TASK RESUME;
-- 1. Rejection task first
ALTER TASK business_rule_reject_task RESUME;

-- 2. Then the MERGE tasks
ALTER TASK ny_parking_new_task       RESUME;
ALTER TASK nj_parking_new_task       RESUME;
show tasks;

select * from PROJECT_DB2.STAGING_SCHEMA.PARKING_NEW;
select * from PROJECT_DB2.STAGING_SCHEMA.PARKING_REJECTED;
select * from PROJECT_DB2.PROD_SCHEMA.NJ_PARKING_TABLE;
select * from PROJECT_DB2.PROD_SCHEMA.NY_PARKING_TABLE;

alter task PROJECT_DB2.STAGING_SCHEMA.AZURE_PARKING_DATA_LOAD_TASK suspend;
alter task PROJECT_DB2.STAGING_SCHEMA.BUSINESS_RULE_REJECT_TASK suspend;
alter task PROJECT_DB2.STAGING_SCHEMA.NJ_PARKING_NEW_TASK suspend;
alter task PROJECT_DB2.STAGING_SCHEMA.NJ_PARKING_NEW_TASK suspend;

show tasks;

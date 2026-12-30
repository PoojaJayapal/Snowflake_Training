--BUILDING THE DATA PIPELINE TO PROCESS NY AND NY REGISTERED VEHICLE for DATA ANALYSIS FROM 'KAGGLE' RAW DATA--
use role data_engineer;
use warehouse de_wh;
---------------------------------
create database parking_db;
use database parking_db;
----------------------------
create schema staging_sch;
create schema prod_sch;
drop schema public;
-------------------------
-------------------------
alter schema prod_sch set data_retention_time_in_days = 10;
-------------------------
use schema staging_sch;

create or replace table parking_NEW
(
Summons_Number Number ,
Plate_ID Varchar ,
Registration_State Varchar ,
Plate_Type Varchar ,
Issue_Date DATE ,
Violation_Code Number ,
Vehicle_Body_Type Varchar ,
Vehicle_Make Varchar ,
Issuing_Agency Varchar ,
Street_Code1 Number ,
Street_Code2 Number ,
Street_Code3 Number ,
Vehicle_Expiration_Date Number ,
Violation_Location Varchar ,
Violation_Precinct Number ,
Issuer_Precinct Number ,
Issuer_Code Number ,
Issuer_Command Varchar ,
Issuer_Squad Varchar ,
Violation_Time Varchar ,
Time_First_Observed Varchar ,
Violation_County Varchar ,
Violation_In_Front_Of_Or_Opposite Varchar ,
House_Number Varchar ,
Street_Name Varchar ,
Intersecting_Street Varchar ,
Date_First_Observed Number ,
Law_Section Number ,
Sub_Division Varchar ,
Violation_Legal_Code Varchar ,
Days_Parking_In_Effect Varchar ,
From_Hours_In_Effect Varchar ,
To_Hours_In_Effect Varchar ,
Vehicle_Color Varchar ,
Unregistered_Vehicle Varchar ,
Vehicle_Year Number ,
Meter_Number Varchar ,
Feet_From_Curb Number ,
Violation_Post_Code Varchar ,
Violation_Description Varchar ,
No_Standing_or_Stopping_Violation Varchar ,
Hydrant_Violation Varchar ,
Double_Parking_Violation Varchar ,
Latitude Varchar,
Longitude Varchar,
Community_Board Varchar,
Community_Council Varchar,
Census_Tract Varchar,
BIN Varchar,
BBL Varchar,
NTA Varchar
);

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


---------------prepare for on-prem server data ingestion into staging parking table
create stage int_stage;

CREATE OR REPLACE TASK ON_PREM_PARKING_DATA_LOAD_TASK
WAREHOUSE = de_wh
SCHEDULE = '1 minute'
AS
copy into PARKING_NEW
from @int_stage
ON_ERROR='CONTINUE'
file_format = (type = 'csv',error_on_column_count_mismatch=false);

show tasks;

-----------------------create NY AND NJ tables in PROD SCHEMA---
create table PARKING_DB.PROD_SCH.NY_PARKING_TABLE like PARKING_DB.STAGING_SCH.PARKING_NEW;

create table PARKING_DB.PROD_SCH.NJ_PARKING_TABLE like PARKING_DB.STAGING_SCH.PARKING_NEW;

use schema staging_sch;

create or replace stream NY_STREAM on table parking_new append_only = true;
create or replace stream NJ_STREAM on table parking_new append_only = true;

---------------
use schema staging_sch;

CREATE OR REPLACE TASK NY_PARKING_NEW_TASK
WAREHOUSE = de_wh
SCHEDULE = '1 minute'
WHEN
SYSTEM$STREAM_HAS_DATA('NY_STREAM')
AS
INSERT INTO PARKING_DB.PROD_SCH.NY_PARKING_TABLE
(
Summons_Number, Plate_ID, Registration_State, Plate_Type, Issue_Date, Violation_Code, Vehicle_Body_Type, Vehicle_Make,
Issuing_Agency, Street_Code1, Street_Code2, Street_Code3, Vehicle_Expiration_Date, Violation_Location, Violation_Precinct,
Issuer_Precinct, Issuer_Code, Issuer_Command, Issuer_Squad, Violation_Time, Time_First_Observed, Violation_County,
Violation_In_Front_Of_Or_Opposite, House_Number, Street_Name, Intersecting_Street, Date_First_Observed, Law_Section,
Sub_Division, Violation_Legal_Code, Days_Parking_In_Effect, From_Hours_In_Effect, To_Hours_In_Effect, Vehicle_Color,
Unregistered_Vehicle, Vehicle_Year, Meter_Number, Feet_From_Curb, Violation_Post_Code, Violation_Description,
No_Standing_or_Stopping_Violation, Hydrant_Violation, Double_Parking_Violation, Latitude, Longitude, Community_Board,
Community_Council, Census_Tract, BIN, BBL, NTA
)
SELECT
Summons_Number, Plate_ID, Registration_State, Plate_Type, Issue_Date, Violation_Code, Vehicle_Body_Type, Vehicle_Make,
Issuing_Agency, Street_Code1, Street_Code2, Street_Code3, Vehicle_Expiration_Date, Violation_Location, Violation_Precinct,
Issuer_Precinct, Issuer_Code, Issuer_Command, Issuer_Squad, Violation_Time, Time_First_Observed, Violation_County,
Violation_In_Front_Of_Or_Opposite, House_Number, Street_Name, Intersecting_Street, Date_First_Observed, Law_Section,
Sub_Division, Violation_Legal_Code, Days_Parking_In_Effect, From_Hours_In_Effect, To_Hours_In_Effect, Vehicle_Color,
Unregistered_Vehicle, Vehicle_Year, Meter_Number, Feet_From_Curb, Violation_Post_Code, Violation_Description,
No_Standing_or_Stopping_Violation, Hydrant_Violation, Double_Parking_Violation, Latitude, Longitude, Community_Board,
Community_Council, Census_Tract, BIN, BBL, NTA
FROM NY_STREAM WHERE Registration_State='NY' AND metadata$action = 'INSERT';

-------NEW JERSEY-----------

CREATE OR REPLACE TASK NJ_PARKING_NEW_TASK
WAREHOUSE = de_wh
SCHEDULE = '1 minute'
WHEN
SYSTEM$STREAM_HAS_DATA('NJ_STREAM')
AS
INSERT INTO PARKING_DB.PROD_SCH.NJ_PARKING_TABLE
(
Summons_Number, Plate_ID, Registration_State, Plate_Type, Issue_Date, Violation_Code, Vehicle_Body_Type, Vehicle_Make,
Issuing_Agency, Street_Code1, Street_Code2, Street_Code3, Vehicle_Expiration_Date, Violation_Location, Violation_Precinct,
Issuer_Precinct, Issuer_Code, Issuer_Command, Issuer_Squad, Violation_Time, Time_First_Observed, Violation_County,
Violation_In_Front_Of_Or_Opposite, House_Number, Street_Name, Intersecting_Street, Date_First_Observed, Law_Section,
Sub_Division, Violation_Legal_Code, Days_Parking_In_Effect, From_Hours_In_Effect, To_Hours_In_Effect, Vehicle_Color,
Unregistered_Vehicle, Vehicle_Year, Meter_Number, Feet_From_Curb, Violation_Post_Code, Violation_Description,
No_Standing_or_Stopping_Violation, Hydrant_Violation, Double_Parking_Violation, Latitude, Longitude, Community_Board,
Community_Council, Census_Tract, BIN, BBL, NTA
)
SELECT
Summons_Number, Plate_ID, Registration_State, Plate_Type, Issue_Date, Violation_Code, Vehicle_Body_Type, Vehicle_Make,
Issuing_Agency, Street_Code1, Street_Code2, Street_Code3, Vehicle_Expiration_Date, Violation_Location, Violation_Precinct,
Issuer_Precinct, Issuer_Code, Issuer_Command, Issuer_Squad, Violation_Time, Time_First_Observed, Violation_County,
Violation_In_Front_Of_Or_Opposite, House_Number, Street_Name, Intersecting_Street, Date_First_Observed, Law_Section,
Sub_Division, Violation_Legal_Code, Days_Parking_In_Effect, From_Hours_In_Effect, To_Hours_In_Effect, Vehicle_Color,
Unregistered_Vehicle, Vehicle_Year, Meter_Number, Feet_From_Curb, Violation_Post_Code, Violation_Description,
No_Standing_or_Stopping_Violation, Hydrant_Violation, Double_Parking_Violation, Latitude, Longitude, Community_Board,
Community_Council, Census_Tract, BIN, BBL, NTA
FROM NJ_STREAM WHERE Registration_State='NJ' AND metadata$action = 'INSERT';

--------------------------------------------
show tasks;
alter task AZURE_PARKING_DATA_LOAD_TASK resume;
alter task ON_PREM_PARKING_DATA_LOAD_TASK resume;
alter task NY_PARKING_NEW_TASK resume;
alter task NJ_PARKING_NEW_TASK resume;

------------------------monitoring-------
select * from PARKING_DB.STAGING_SCH.PARKING_NEW; ---54043(1st time -ex stage) ---106432(2nd time -ex stage )---153788(3rd time--internal stage )
select * from PARKING_DB.PROD_SCH.NY_PARKING_TABLE; ---37568---75472--108443
select * from PARKING_DB.PROD_SCH.NJ_PARKING_TABLE; ---5641---12161---18403

alter task AZURE_PARKING_DATA_LOAD_TASK suspend;
alter task ON_PREM_PARKING_DATA_LOAD_TASK suspend;
alter task NY_PARKING_NEW_TASK suspend;
alter task NJ_PARKING_NEW_TASK suspend;
show tasks;


-------DYNAMIC TABLES----------

create schema NY_SCHEMA;
use schema NY_SCHEMA;


create or replace table parking (Summons_Number Number ,
Plate_ID Varchar ,
Registration_State Varchar ,
Plate_Type Varchar ,
Issue_Date DATE ,
Violation_Code Number ,
Vehicle_Body_Type Varchar ,
Vehicle_Make Varchar ,
Issuing_Agency Varchar ,
Street_Code1 Number ,
Street_Code2 Number ,
Street_Code3 Number ,
Vehicle_Expiration_Date Number ,
Violation_Location Varchar ,
Violation_Precinct Number ,
Issuer_Precinct Number ,
Issuer_Code Number ,
Issuer_Command Varchar ,
Issuer_Squad Varchar ,
Violation_Time Varchar ,
Time_First_Observed Varchar ,
Violation_County Varchar ,
Violation_In_Front_Of_Or_Opposite Varchar ,
House_Number Varchar ,
Street_Name Varchar ,
Intersecting_Street Varchar ,
Date_First_Observed Number ,
Law_Section Number ,
Sub_Division Varchar ,
Violation_Legal_Code Varchar ,
Days_Parking_In_Effect Varchar ,
From_Hours_In_Effect Varchar ,
To_Hours_In_Effect Varchar ,
Vehicle_Color Varchar ,
Unregistered_Vehicle Varchar ,
Vehicle_Year Number ,
Meter_Number Varchar ,
Feet_From_Curb Number ,
Violation_Post_Code Varchar ,
Violation_Description Varchar ,
No_Standing_or_Stopping_Violation Varchar ,
Hydrant_Violation Varchar ,
Double_Parking_Violation Varchar ,
Latitude Varchar,
Longitude Varchar,
Community_Board Varchar,
Community_Council Varchar,
Census_Tract Varchar,
BIN Varchar,
BBL Varchar,
NTA Varchar
);

copy into parking
from @PARKING_DB.STAGING_SCH.MY_AZURE_PARKING_STAGE
on_error=continue;

create DYNAMIC table NY_DYNAMIC_TABLE
target_lag = '1 Minute'
warehouse = de_wh
as
select * from parking  
where Registration_State='NY';

create DYNAMIC table NJ_DYNAMIC_TABLE
target_lag = '1 Minute'
warehouse = de_wh
as
select * from parking  
where Registration_State='NJ';


select * from NY_DYNAMIC_TABLE;
select * from NJ_DYNAMIC_TABLE;

alter dynamic table NY_DYNAMIC_TABLE suspend;
alter dynamic table NJ_DYNAMIC_TABLE suspend;

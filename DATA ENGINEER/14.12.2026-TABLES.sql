use role data_engineer;
use warehouse de_wh;
use database project_db;
----------------------------
create schema tables_schema;
use schema tables_schema;
----------------------------
create stage my_azure_ext_stage
url = 'azure://hxwdecstorageaccount.blob.core.windows.net/container6'
credentials = (azure_sas_token = 'sv=2026-02-06&ss=bfqt&srt=co&sp=rwdlacupiytfx&se=2026-12-25T19:27:45Z&st=2026-12-08T11:12:45Z&spr=https&sig=wUsxUDmKPaLmAD8T6Viqz41I274R2zygV%2BDsQ270FSo%3D');

list @my_azure_ext_stage;
-------------------------------
----------------createing external table---------------
CREATE EXTERNAL TABLE ext_lineitems_t
  with location=@my_azure_ext_stage
  auto_refresh = false
  file_format = (type = csv);

  select * from ext_lineitems_t limit 100;
  -----------------------------------------------
  ---while querying we can give proper column names ----------
  
select
VALUE:c1::INT as L_ORDERKEY,
VALUE:c2::  INT as L_PARTKEY,
VALUE:c3::INT as L_SUPPKEY,
VALUE:c4::INT as L_LINENUMBER,
VALUE:c5::INT as L_QUANTITY
from ext_lineitems_t limit 100;
----------------------------------------

CREATE OR REPLACE EXTERNAL TABLE ext_lineitems_t
(
        ORDERKEY number AS (value:c1::number),
        PARTKEY number AS (value:c2::number),
        SUPPKEY number AS (value:c3::number),
        LINENUMBER number AS (value:c4::number),
        QTY number AS (value:c5::number),
        PRICE number AS (value:c6::number)

)
  with location=@my_azure_ext_stage
  auto_refresh = false
  file_format = (type = csv);

  select * from ext_lineitems_t limit 100;
  select orderkey,partkey,qty from ext_lineitems_t limit 100;-----NO type casting needed as we have directly embedded the column names in the external table only alongwith VALUE column
 -----------
  select count(*) from ext_lineitems_t;
  alter external table ext_lineitems_t refresh;


  ----------------------------------EXTERNAL TABLE WITH STAGE2 ---------------------
  list @my_azure_stage2;
  list @project_db.schema1.my_azure_stage2;


  -----------------
  CREATE EXTERNAL TABLE customer_ext_t
  with location= @project_db.schema1.my_azure_stage2
  auto_refresh = false
  file_format = (type = csv);


  select * from customer_ext_t limit 100;
  
  -----------------------------------------

  --2nd
create or replace external table customer_ext_t
  with location = @project_db.schema1.my_azure_stage2
  auto_refresh = false
  file_format = PROJECT_DB.SCHEMA1.MY_CSV_PIPE_FORMAT;

    select * from customer_ext_t;


--3rd
create or replace external table customer_ext_t
(
        Cust_ID number AS (value:c1::number),
        Cust_Name VARCHAR AS (value:c2::VARcHAR),
        Cust_EMail VARCHAR AS (value:c3::VARCHAR),
        Cust_City VARCHAR AS (value:c4::VARCHAR),
        Cust_State VARCHAR AS (value:c5::VARCHAR),
        Cust_DOB date AS (value:c6::date)
        
)
  with location = @project_db.schema1.my_azure_stage2
  auto_refresh = false
  file_format = PROJECT_DB.SCHEMA1.MY_CSV_PIPE_FORMAT;

    select * from customer_ext_t limit 100;

    ------------------------------

---------------TEMPORARY-------
create TEMPORARY table my_lineitems_tmp
like PROJECT_DB.SCHEMA1.MY_LINEITEMS;

select * from my_lineitems_tmp;

insert into my_lineitems_tmp
select * from PROJECT_DB.SCHEMA1.MY_LINEITEMS;----------access it from another worksheet(session) 
--logout and again login and see


------------TIME TRAVEl - DATA PROTECTION from accidental DELETE or UPDATE----
create schema time_schema;
use schema time_schema;
select current_timestamp();
alter session set TIMEZONE = 'UTC'; //set ur session time to UTC
----------------------
create table customer_t like PROJECT_DB.SCHEMA1.MY_CUSTOMER;  --01:17 PM IST //07:47 AM UTC

list @PROJECT_DB.SCHEMA1.MY_AZURE_STAGE2;

copy into customer_t
from @PROJECT_DB.SCHEMA1.MY_AZURE_STAGE2/generated_customer_data.csv
file_format = PROJECT_DB.SCHEMA1.MY_CSV_PIPE_FORMAT;  --100

copy into customer_t
from @PROJECT_DB.SCHEMA1.MY_AZURE_STAGE2/generated_customer_data2.csv
file_format = PROJECT_DB.SCHEMA1.MY_CSV_PIPE_FORMAT; --112 (total 212)

copy into customer_t
from @PROJECT_DB.SCHEMA1.MY_AZURE_STAGE2/generated_customer_data3.csv
file_format = PROJECT_DB.SCHEMA1.MY_CSV_PIPE_FORMAT; --103 (total 315)

-------------lets modify the data---
select * from customer_t;
delete from customer_t where CUSTOMER_STATE = 'New South Wales';  --54

-------------------------HOW TO USE TIME TRAVEL--------------
select * from customer_t;

select * from customer_t at(timestamp => '2026-12-14 07:50:32.649 +0000'::timestamp);


drop table PROJECT_DB.SCHEMA2.ORDER_JSON_T;

------TIME TRAVEL USING QUERY ID----------------

--DROP:01c90f80-0002-691f-0010-290e000583ce
--SELECT (315 total): 01c90f75-0002-6d5d-0010-290e00054b12
--01c90f7d-0002-691f-0010-290e000583a2
--01c90f78-0002-6d5d-0010-290e00054b7e


select * from customer_t before(statement => '01c90f75-0002-6d5d-0010-290e00054b12'); --before the query executed
select * from customer_t at(statement => '01c90f75-0002-6d5d-0010-290e00054b12'); --at /after the moment the query executed


-------------------How to recover the modified or deleted data-------------
create TEMPORARY table my_recovered_t
clone
customer_t before(statement => '01c90f76-0002-6d5d-0010-290e00054b26');

select * from my_recovered_t;

insert into customer_t
select * from my_recovered_t where CUSTOMER_STATE = 'New South Wales';

select * from customer_t;

drop table my_recovered_t;
-----------------------------

------RECOVER ORDER_JSON_T-----------------
use schema schema2;
show tables history;
show tables history like '%ORDER%';
undrop table ORDER_JSON_T;
select * from order_json_t;

-----------------SETTING THE RECOVERY PERIOD-----------
use schema time_schema;
show tables;

alter table customer_t 
set
data_retention_time_in_days = 30;


----------------ZERo-COPY Cloning Test for our Database : Project_DB------------
use schema tables_schema;

create TEMPORARY table my_tmp like PROJECT_DB.SCHEMA1.MY_LINEITEMS;

insert into my_tmp
select * from PROJECT_DB.SCHEMA1.MY_LINEITEMS_LOCAL;

select * from my_tmp; 

--------------------------
--------Table data Swapping--------
use schema schema1;
show tables;

select * from my_customer;

create table my_customer_clone
clone my_customer;

select * from my_customer_clone;

update my_customer_clone
set CUSTOMER_STATE = 'New Delhi'
where CUSTOMER_STATE = 'NSW';

alter table my_customer
swap with my_customer_clone; --run this twice

drop table my_customer_clone;
--------------------

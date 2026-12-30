select current_role();
show roles;

use role useradmin;
select current_role();

create role data_engineer;
show roles;

create user de_1 
password='abc'
must_change_password=false;

select current_role();

grant role data_engineer to user de_1;
alter user de_1 
set default_role=data_engineer;

grant role data_engineer to role sysadmin;

use role sysadmin;
select current_role();

create database project_db;
grant all on database project_db to role data_engineer;

create warehouse de_wh 
warehouse_size='Medium'
auto_suspend=60;

grant all on warehouse de_wh to role data_engineer;


use role useradmin;
desc user de_1;

alter user de_1 
set email='poojajayapal10@gmail.com';

----------------
use role accountadmin;

-- Run as ACCOUNTADMIN
CREATE OR REPLACE NOTIFICATION INTEGRATION email_notify_int
  TYPE    = EMAIL
  ENABLED = TRUE
  ALLOWED_RECIPIENTS = ('poojajayapal10@gmail.com');

 USE ROLE DATA_ENGINEER;
LIST @PROJECT_DB.SCHEMA2.MY_AZURE_JSON_STAGE4;


-------------11.12.2026---------
use role sysadmin;
create database banking_rt;
grant all on database banking_rt to role data_engineer;
use role sysadmin;

-------------15.12.2026-----------

create database project_db_clone
clone project_db;



drop database project_db_clone;

--then verify the internal stage and external table not bing cloned!!

--------    TASKS ------------------
-----to give permission on task execution to role data engineer from account admin--------

use role accountadmin;
grant execute task on account to role data_engineer;

-----------16.12.2026- THE PROJECT BEGINS-----------
-------------------
use role sysadmin;
grant create database on account to role data_engineer;
----------------------
--------17.12.2026------------
use role useradmin;
select current_role();

create role data_analyst;
show roles;

create user da_1 
password='abc'
must_change_password=false;

select current_role();

grant role data_analyst to user da_1;
alter user da_1 
set default_role=data_analyst;

grant role data_analyst to role sysadmin;

use role sysadmin;

grant usage on database parking_db to role data_analyst;
grant usage on schema parking_db.prod_sch to role data_analyst;
grant select on all tables in schema parking_db.prod_sch to role data_analyst;  

create warehouse analyst_wh
warehouse_size = 'LARGE'
auto_suspend = 60;

grant usage on warehouse analyst_wh to role data_analyst;

use role sysadmin;


------18.12.2026----------
-- database and schema
grant usage on database banking_rt      to role data_analyst;
grant usage on schema   banking_rt.mart to role data_analyst;

-- the three views (and any future ones)
grant select on all views    in schema banking_rt.mart to role data_analyst;
grant select on future views in schema banking_rt.mart to role data_analyst;

-- compute, so the analyst can run queries
grant usage on warehouse de_wh to role data_analyst;  -- or analyst_wh, whichever the analyst uses

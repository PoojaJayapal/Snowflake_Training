
use role useradmin;
create role customer_support;

create user cs_1
password='DOE'
must_change_password=false;

grant role customer_support to user cs_1;

alter user cs_1 set default_role= customer_support;

use role sysadmin;
grant usage on database banking_rt to role customer_support;
grant usage on schema banking_rt.raw to role customer_support;
grant select on all tables in schema banking_rt.raw to role customer_support;    
grant usage  on warehouse de_wh  to role customer_support;

grant select on table    banking_rt.raw.raw_cc_transactions to role customer_support;


------DATA MASKING on COLUMNS------
use role sysadmin;
use schema banking_rt.raw;

//lets creata a masking policy first  
select * from BANKING_RT.RAW.RAW_CC_TRANSACTIONS;

CREATE MASKING POLICY CARD_MASK_POLICY
    AS (card STRING)
    RETURNS STRING ->
    CASE
    WHEN CURRENT_ROLE() IN ('DATA_ENGINEER')
    THEN card
    ELSE 'XXXXXXXXXXXX' || RIGHT(card,3)
    END;

show masking policies;
desc masking policy CARD_MASK_POLICY;

----------------------------------------lets apply this policy to a particular column of a table------
    ALTER TABLE BANKING_RT.RAW.RAW_CC_TRANSACTIONS
    MODIFY COLUMN CARD_NUMBER
    SET MASKING POLICY CARD_MASK_POLICY;


    


USE ROLE ACCOUNTADMIN;

-- 1. Grant access to the database, schema, and table
GRANT USAGE ON DATABASE BANKING_RT TO ROLE SYSADMIN;
GRANT USAGE ON SCHEMA BANKING_RT.RAW TO ROLE SYSADMIN;
GRANT SELECT ON ALL TABLES IN SCHEMA BANKING_RT.RAW TO ROLE SYSADMIN;

-- 2. Grant privileges to create and apply masking policies
GRANT CREATE MASKING POLICY ON SCHEMA BANKING_RT.RAW TO ROLE SYSADMIN;
GRANT APPLY MASKING POLICY ON ACCOUNT TO ROLE SYSADMIN;

------------------------------
--------------
use role useradmin;

create role local_hyderabad_manager;
create role local_mumbai_manager;

create user hyd_1
password = 'doe'
default_role = local_hyderabad_manager
must_change_password = false;

grant role local_hyderabad_manager to user hyd_1;

create user mb_1
password = 'doe'
default_role = local_mumbai_manager
must_change_password = false;

grant role local_mumbai_manager to user mb_1;
-----------------------------------------------------------
use role sysadmin;

grant usage on database banking_rt to role local_hyderabad_manager;
grant usage on schema banking_rt.raw to role local_hyderabad_manager;
grant select on all tables in schema banking_rt.raw to role local_hyderabad_manager; 

grant usage on database banking_rt to role local_mumbai_manager;
grant usage on schema banking_rt.raw to role local_mumbai_manager;
grant select on all tables in schema banking_rt.raw to role local_mumbai_manager; 
-------------------------------------------------------------------------------------
---------------------
use role sysadmin;
use schema banking_rt.raw;

    CREATE OR REPLACE ROW ACCESS POLICY CITY_POLICY
    AS (CITY STRING)
    RETURNS BOOLEAN ->

    CASE
        WHEN CURRENT_ROLE()='DATA_ENGINEER' THEN TRUE
        WHEN CURRENT_ROLE()='LOCAL_HYDERABAD_MANAGER' THEN CITY='Hyderabad'
        WHEN CURRENT_ROLE()='LOCAL_MUMBAI_MANAGER' THEN CITY='Mumbai'
        ELSE FALSE
    END;

    ALTER TABLE BANKING_RT.RAW.RAW_CC_TRANSACTIONS
    ADD ROW ACCESS POLICY CITY_POLICY
    ON (CITY);

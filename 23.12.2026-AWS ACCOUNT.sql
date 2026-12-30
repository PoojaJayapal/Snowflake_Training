use role orgadmin;
show accounts;
----NSUWFIQ	HH10321
----NSUWFIQ	USBACKUP

SELECT SYSTEM$GLOBAL_ACCOUNT_SET_PARAMETER('NSUWFIQ.HH10321', 'ENABLE_ACCOUNT_DATABASE_REPLICATION', 'true');
SELECT SYSTEM$GLOBAL_ACCOUNT_SET_PARAMETER('NSUWFIQ.USBACKUP', 'ENABLE_ACCOUNT_DATABASE_REPLICATION', 'true');

use role accountadmin;

CREATE FAILOVER GROUP dr_failover_group
    OBJECT_TYPES =
        DATABASES,
        ROLES,
        USERS,
        WAREHOUSES,
        INTEGRATIONS,
        NETWORK POLICIES,
        RESOURCE MONITORS
    ALLOWED_INTEGRATION_TYPES =
        STORAGE INTEGRATIONS,
        NOTIFICATION INTEGRATIONS,
        API INTEGRATIONS,
        SECURITY INTEGRATIONS
    ALLOWED_DATABASES = BANKING_RT,PARKING_DB,PROJECT_DB,PROJECT_DB2
    ALLOWED_ACCOUNTS = NSUWFIQ.USBACKUP;


    use role accountadmin;

    create user pooja2
    password = 'Pooja11122004!'
    default_role = accountadmin
    must_change_password = false;

    grant role accountadmin to user pooja2;

    use role data_engineer;
use schema parking_db.prod_sch;

create table customer1
as
select * from SNOWFLAKE_SAMPLE_DATA.TPCH_SF1.CUSTOMER;

show tables;

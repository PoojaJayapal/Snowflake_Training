use role sysadmin;

create database my_database;

create table customer
as
select * from SNOWFLAKE_SAMPLE_DATA.TPCDS_SF10TCL.CUSTOMER;
-------------------------------
use role accountadmin;

create share producer_account_share;

grant usage on database my_database to share producer_account_share;
grant usage on schema my_database.public to share producer_account_share;
grant select on table my_database.public.customer to share producer_account_share;
-------------------



















-----------------SCENARIO 2 ---------------------

CREATE MANAGED ACCOUNT tcs_reader_account
ADMIN_NAME = tcsadmin, 
ADMIN_PASSWORD = 'ShinyNewP@ssword123',
TYPE = READER;
------"url":"https://nsuwfiq-tcs_reader_account.snowflakecomputing.com"

alter share producer_account_share add account = nsuwfiq.tcs_reader_account;

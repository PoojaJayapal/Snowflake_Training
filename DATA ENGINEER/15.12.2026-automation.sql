use role data_engineer;
use warehouse de_wh;
use database project_db;
-------------------------
create schema automation_schema;
use schema automation_schema;

----------------
CREATE TABLE EMPLOYEES(EMPLOYEE_NAME VARCHAR DEFAULT 'Instructor',
                       LOAD_TIME timestamp);

select * from EMPLOYEES;
                       
CREATE OR REPLACE TASK EMPLOYEES_TASK
  WAREHOUSE = DE_WH
  SCHEDULE = '1 MINUTE'
AS
 INSERT INTO EMPLOYEES(LOAD_TIME) VALUES(CURRENT_TIMESTAMP); --command

 show tasks;---UP or STOPPED

 alter task EMPLOYEES_TASK resume;

 select * from EMPLOYEES;

 -------monitor the task---we use TASK HISTORY Function --if up, past and next schedule monitoring
select *  from table(information_schema.task_history())
  order by scheduled_time;


----TO MAKE THE TASK FAIL AND VERIFY AUTO SUSPEND IS WORKING--
DROP TABLE  employees;

--------------
create or replace schema automation_schema;
use schema automation_schema;
----------------
--task1 - table 1
CREATE TABLE EMPLOYEES(EMPLOYEE_NAME VARCHAR DEFAULT 'Instructor',
                       LOAD_TIME timestamp);
                       
CREATE OR REPLACE TASK EMPLOYEES_TASK
  WAREHOUSE = de_wh
  SCHEDULE = '1 MINUTE'
AS
 INSERT INTO EMPLOYEES(LOAD_TIME) VALUES(CURRENT_TIMESTAMP);
---------------------------------------
-- Child Task2
CREATE TABLE EMPLOYEES_COPY(EMPLOYEE_NAME VARCHAR,
                       LOAD_TIME timestamp);

CREATE OR REPLACE TASK EMPLOYEES_COPY_TASK
  WAREHOUSE = de_wh
  AFTER EMPLOYEES_TASK
AS
INSERT INTO EMPLOYEES_COPY(EMPLOYEE_NAME, LOAD_TIME) SELECT * FROM EMPLOYEES;

show tasks;

--TO START: 1st start child, then parent
alter task EMPLOYEES_COPY_TASK resume;
alter task EMPLOYEES_TASK resume;


 -------monitor the task---we use TASK HISTORY Function --if up, past and next schedule monitoring
select *  from table(information_schema.task_history())
  order by scheduled_time;

select * from employees;

-------------TO STOP THE TASK :WE HAVE TO COME FROM TOP TO BOTTOM ------------
alter task EMPLOYEES_TASK suspend;
alter task EMPLOYEES_COPY_TASK suspend;

show tasks;

----------TASKS SCHEDULING  USING CRON OPTION --------------
select current_timestamp();
alter session set TIMEZONE = 'UTC';

------------------------------
create table my_lineitems like PROJECT_DB.SCHEMA1.MY_LINEITEMS;

list @PROJECT_DB.SCHEMA1.MY_AZURE_STAGE1;

CREATE TASK DB_LOAD
WAREHOUSE = DE_WH
SCHEDULE = 'USING CRON 45 07 * * * UTC'
AS
copy into my_lineitems
from @PROJECT_DB.SCHEMA1.MY_AZURE_STAGE1;

alter task db_load resume;


 -------monitor the task---we use TASK HISTORY Function --if up, past and next schedule monitoring
select *  from table(information_schema.task_history())
  order by scheduled_time;
  
------SUSPEND THE TASKS TO SAVE COST ------
alter task db_load suspend;


---------16.12.2026--CDC-----------
use role data_engineer;
use database project_db;
use warehouse de_wh;
------------------------------------------
create schema cdc_schema;
use schema cdc_schema;
-----------------------------------
create or replace table members (
  id number(8),
  name varchar(255),
  fee number(3)
);

create or replace stream member_check on table members;

select * from members;
select * from member_check;  --stream  -insert or update or delete record

------------------------
create or replace table members_prod (
  id number(8),
  name varchar(255),
  fee number(3)
);

select * from members_prod;
---------------
insert into members (id,name,fee)
values
(1,'Joe',0);

-------------------lets consume the stream 
insert into members_prod(id,name,fee) 
select id, name, fee from member_check where metadata$action = 'INSERT' and metadata$isupdate = 'FALSE';

insert into members (id,name,fee)
values
(2,'Jane',0),
(3,'George',0);


insert into members (id,name,fee)
values
(4,'Betty',0),
(5,'Sally',0);


insert into members (id,name,fee)
values
(6,'Branco',0),
(7,'Hamilton',0);

----------------update fee
update members
set fee = 100
where id = 1;

UPDATE MEMBERS_PROD P
SET
    P.NAME = S.NAME,
    P.FEE = S.FEE
FROM MEMBER_CHECK S
WHERE P.ID = S.ID
  AND S.METADATA$ACTION = 'INSERT'
  AND S.METADATA$ISUPDATE = 'TRUE';


update members
set fee = 100
where id = 2;

------------
delete from members where id = 7;


DELETE FROM MEMBERS_PROD WHERE ID IN (select DISTINCT ID
                                from member_check
                                where METADATA$ACTION = 'DELETE' and METADATA$ISUPDATE = 'FALSE');

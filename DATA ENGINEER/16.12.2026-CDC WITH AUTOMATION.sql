use role data_engineer;
use warehouse de_wh;
use database project_db;
---------------------cdc with automation between tables-----
create schema cdc2_schema;
use schema cdc2_schema;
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
-----------------------------
create task my_merge_task
warehouse = de_wh
schedule = '1 Minute'
when system$stream_has_data('member_check')
as
MERGE INTO members_prod a 
USING member_check b 
ON a.ID = b.ID
  WHEN MATCHED AND metadata$action = 'DELETE' AND metadata$isupdate = 'FALSE' 
    THEN DELETE
  WHEN MATCHED AND metadata$action = 'INSERT' AND metadata$isupdate = 'TRUE' 
    THEN UPDATE SET a.FEE = b. FEE, a.NAME = b.NAME
  WHEN NOT MATCHED AND metadata$action = 'INSERT' AND metadata$isupdate = 'FALSE'
    THEN INSERT (ID, NAME, FEE) VALUES (b.ID, b.NAME, b.FEE);

show tasks;
alter task my_merge_task resume;
alter task my_merge_task suspend;
---------------------------------------------------
select * from members;
select * from members_prod;
-------------------------------------------
insert into members (id,name,fee)
values
(1,'Joe',0);

insert into members (id,name,fee)
values
(2,'Jane',0),
(3,'George',0),
(4,'Betty',0),
(5,'Sally',0),
(6,'Branco',0),
(7,'Hamilton',0);

update members
set fee = 100
where id in (1,2);

delete from members where id in (6,7);


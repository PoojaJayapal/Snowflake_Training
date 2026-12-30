use role data_engineer;
use warehouse de_wh;
use database project_db;
------------------INSTEAD OF USING STREAMS / MERGE / TASKS to capture changes we can also use DYNAMIC TABLES-------
create schema cdc_dynamic_schema;
use schema cdc_dynamic_schema;

create or replace table members (
  id number(8),
  name varchar(255),
  fee number(3)
);

--NO STREAM, NO MERGE, NO TASK-----
create DYNAMIC table members_prod
target_lag = '1 Minute'
warehouse = de_wh
as
select * from members;

select * from members;
select * from members_prod;

insert into members (id,name,fee)
values
(1,'Joe',0),
(2,'Jane',0),
(3,'George',0),
(4,'Betty',0),
(5,'Sally',0),
(6,'Branco',0),
(7,'Hamilton',0);

update members
set fee = 100
where id in (1,2);

alter dynamic table members_prod suspend;

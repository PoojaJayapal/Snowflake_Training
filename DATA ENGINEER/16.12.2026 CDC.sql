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


DELETE FROM MEMBERS_PROD WHERE ID IN (select DISTINCT ID from member_check
where METADATA$ACTION = 'DELETE' and METADATA$ISUPDATE = 'FALSE');

MERGE INTO members_prod a 
USING member_check b 
ON a.ID = b.ID
  WHEN MATCHED AND metadata$action = 'DELETE' AND metadata$isupdate = 'FALSE' 
    THEN DELETE
  WHEN MATCHED AND metadata$action = 'INSERT' AND metadata$isupdate = 'TRUE' 
    THEN UPDATE SET a.FEE = b. FEE, a.NAME = b.NAME
  WHEN NOT MATCHED AND metadata$action = 'INSERT' AND metadata$isupdate = 'FALSE'
    THEN INSERT (ID, NAME, FEE) VALUES (b.ID, b.NAME, b.FEE);

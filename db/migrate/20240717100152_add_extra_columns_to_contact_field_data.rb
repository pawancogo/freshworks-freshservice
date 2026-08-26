class AddExtraColumnsToContactFieldData < ActiveRecord::Migration[5.2]
  shard :none
  
  def self.up
    alter_table_sql = "alter table contact_field_data
    add column `cf_date11` datetime DEFAULT NULL,
    add column `cf_date12` datetime DEFAULT NULL,
    add column `cf_date13` datetime DEFAULT NULL,
    add column `cf_date14` datetime DEFAULT NULL,
    add column `cf_date15` datetime DEFAULT NULL,
    add column `cf_date16` datetime DEFAULT NULL,
    add column `cf_date17` datetime DEFAULT NULL,
    add column `cf_date18` datetime DEFAULT NULL,
    add column `cf_date19` datetime DEFAULT NULL, 
    add column `cf_date20` datetime DEFAULT NULL,
    add column `cf_text11` text,
    add column `cf_text12` text,
    add column `cf_text13` text,
    add column `cf_text14` text,
    add column `cf_text15` text,
    modify column `cf_decimal01` decimal(10,2),
    modify column `cf_decimal02` decimal(10,2),
    modify column `cf_decimal03` decimal(10,2),
    modify column `cf_decimal04` decimal(10,2),
    modify column `cf_decimal05` decimal(10,2),
    modify column `cf_decimal06` decimal(10,2),
    modify column `cf_decimal07` decimal(10,2),
    modify column `cf_decimal08` decimal(10,2),
    modify column `cf_decimal09` decimal(10,2),
    modify column `cf_decimal10` decimal(10,2);"

    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end
  
  def self.down
    alter_table_sql = "alter table contact_field_data
    drop column `cf_date11` datetime DEFAULT NULL,
    drop column `cf_date12` datetime DEFAULT NULL,
    drop column `cf_date13` datetime DEFAULT NULL,
    drop column `cf_date14` datetime DEFAULT NULL,
    drop column `cf_date15` datetime DEFAULT NULL,
    drop column `cf_date16` datetime DEFAULT NULL,
    drop column `cf_date17` datetime DEFAULT NULL,
    drop column `cf_date18` datetime DEFAULT NULL,
    drop column `cf_date19` datetime DEFAULT NULL, 
    drop column `cf_date20` datetime DEFAULT NULL,
    drop column `cf_text11` text,
    drop column `cf_text12` text,
    drop column `cf_text13` text,
    drop column `cf_text14` text,
    drop column `cf_text15` text,
    modify column `cf_decimal01` decimal(15,4),
    modify column `cf_decimal02` decimal(15,4),
    modify column `cf_decimal03` decimal(15,4),
    modify column `cf_decimal04` decimal(15,4),
    modify column `cf_decimal05` decimal(15,4),
    modify column `cf_decimal06` decimal(15,4),
    modify column `cf_decimal07` decimal(15,4),
    modify column `cf_decimal08` decimal(15,4),
    modify column `cf_decimal09` decimal(15,4),
    modify column `cf_decimal10` decimal(15,4);"

    MigrationTemplates.execute!('alter_table', sql: alter_table_sql)
  end  
end
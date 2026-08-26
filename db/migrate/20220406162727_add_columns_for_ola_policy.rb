class AddColumnsForOlaPolicy < ActiveRecord::Migration[5.2]
  shard :none

  def self.up
    sql = "alter table sla_policies add column policy_type tinyint(1) NOT NULL DEFAULT 0,
    add column parent_entity tinyint(2) NOT NULL DEFAULT 0,
    drop index index_on_account_id_and_position ,
    add index index_on_account_id_and_policy_type_and_position (account_id,policy_type,position),
    add unique index index_on_account_id_and_policy_type_and_parent_entity_and_name (account_id,policy_type,parent_entity,name),
    drop index index_helpdesk_sla_policies_on_account_id_and_name;"
    MigrationTemplates.execute!("alter_table", sql: sql)
  end

  def self.down
    sql = "alter table sla_policies drop column policy_type ,
    drop column parent_entity ,
    add index index_on_account_id_and_position (account_id,position) ,
    drop index index_on_account_id_and_policy_type_and_position,
    drop index index_on_account_id_and_policy_type_and_parent_entity_and_name,
    add unique index index_helpdesk_sla_policies_on_account_id_and_name (account_id,name);"
    MigrationTemplates.execute!("alter_table", sql: sql)
  end
end

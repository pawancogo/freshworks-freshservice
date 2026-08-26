class AddMysql8Indexes < ActiveRecord::Migration[5.2]
  shard :none
  def self.up
    index_add_queries = ["alter table user_roles add index idx_acid_roid_uid( account_id , role_id , user_id);", 
      "alter table cmdb_config_items add index idx_acid_creat_disid ( account_id, created_at , display_id);",
      "alter table support_scores add index idx_accid_score_trigger_created_at (account_id,score_trigger,created_at) ;",
      "alter table helpdesk_tickets add index index_status_account_id_and_workspace_id_created_desc (`account_id`,`status`,`workspace_id`,`created_at` DESC);",
      "alter table helpdesk_tickets add  INDEX id_account_id_group_id_status_updated_at (account_id, group_id, status, updated_at);",
      "alter table helpdesk_tag_uses add index idx_acc_tag_wrospace_id_tagable_type(account_id,tag_id,workspace_id,taggable_type) ;",
      "alter table catalog_group_visibilities add index idx_acc_item_group_grp_type  ( account_id, item_id, group_id,group_type );",
      "alter table catalog_items add index idx_acc_wrokspace_visib_del(account_id,workspace_id,visibility ,deleted  ) ;",
      "alter table users add index idx_acc_help_agent_user_role_name (account_id, helpdesk_agent, user_role,name ) ;",
      "alter table helpdesk_schema_less_tickets add index idx_accont_id_long_tc06( account_id,long_tc06) ;",
      "alter table cmdb_contracts add index idx_account_id_contract_id( account_id ,contract_id );",
      "alter table cmdb_application_installations add index idx_account_id_app_id_created_at(account_id,application_id,created_at desc );"]
    index_add_queries.each do |indx_query|
      Sharding.all_shards.each do |shard_name|
        MigrationTemplates.execute!("alter_table", sql: indx_query, shards: [shard_name])
      rescue
        puts "Error in running, Could be added already as part of Mysql Upgrade, hence marking as completed"
      end
    end
  end

  def self.down
    index_drop_queries = ["alter table user_roles drop index idx_acid_roid_uid;",
      "alter table cmdb_config_items drop index idx_acid_creat_disid;",
      "alter table support_scores drop index idx_accid_score_trigger_created_at;",
      "alter table helpdesk_tickets drop index index_status_account_id_and_workspace_id_created_desc;",
      "alter table helpdesk_tickets add  INDEX id_account_id_group_id_status_updated_at (account_id, group_id, status, updated_at);",
      "alter table helpdesk_tag_uses drop index idx_acc_tag_wrospace_id_tagable_type;",
      "alter table catalog_group_visibilities drop index idx_acc_item_group_grp_type;",
      "alter table catalog_items drop index idx_acc_wrokspace_visib_del;",
      "alter table users drop index idx_acc_help_agent_user_role_name;",
      "alter table helpdesk_schema_less_tickets drop index idx_accont_id_long_tc06;",
      "alter table cmdb_contracts drop index idx_account_id_contract_id;",
      "alter table cmdb_application_installations drop index idx_account_id_app_id_created_at;"]
    index_drop_queries.each do |indx_query|
      MigrationTemplates.execute!("alter_table", sql: indx_query)
    rescue
      puts "Failed to drop index #{indx_query}, index might not be added already"
    end
  end
end

class AddCompositeIndexesToWorkflowRelatedTables < ActiveRecord::Migration[6.1]
  shard :none

  def self.up
    add_index :helpdesk_schema_less_tickets, [:long_tc09, :account_id], name: "index_helpdesk_schema_less_tickets_on_account_id_and_longtc09"
    add_index :itil_changes, [:wf_event_id, :account_id], name: "index_itil_changes_on_account_id_and_wf_event_id"
    add_index :itil_problems, [:wf_event_id, :account_id], name: "index_itil_problems_on_account_id_and_wf_event_id"
    add_index :itil_releases, [:wf_event_id, :account_id], name: "index_itil_releases_on_account_id_and_wf_event_id"
    add_index :itil_tasks, [:wf_event_id, :account_id], name: "index_itil_tasks_on_account_id_and_wf_event_id"
    add_index :cmdb_config_items, [:wf_event_id, :account_id], name: "index_cmdb_config_items_on_account_id_and_wf_event_id"
    add_index :cmdb_application_users, [:wf_event_id, :account_id], name: "index_cmdb_application_users_on_account_id_and_wf_event_id"
  end

  def self.down
    remove_index :helpdesk_schema_less_tickets, name: "index_helpdesk_schema_less_tickets_on_account_id_and_longtc09"
    remove_index :itil_changes, name: "index_itil_changes_on_account_id_and_wf_event_id"
    remove_index :itil_problems, name: "index_itil_problems_on_account_id_and_wf_event_id"
    remove_index :itil_releases, name: "index_itil_releases_on_account_id_and_wf_event_id"
    remove_index :itil_tasks, name: "index_itil_tasks_on_account_id_and_wf_event_id"
    remove_index :cmdb_config_items, name: "index_cmdb_config_items_on_account_id_and_wf_event_id"
    remove_index :cmdb_application_users, name: "index_cmdb_application_users_on_account_id_and_wf_event_id"
  end
end
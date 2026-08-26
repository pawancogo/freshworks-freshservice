module PerformItilPartition

  PARTITION_TABLES = %w[itil_tickets itil_problems itil_problem_bodies itil_problem_states itil_problem_cust_fields
    itil_notes itil_tasks itil_task_states cmdb_config_items cmdb_ci_level_0_fields cmdb_ci_level_1_fields cmdb_ci_level_2_fields
    cmdb_ci_level_3_fields cmdb_ci_level_4_fields cmdb_components cmdb_ci_relationships cmdb_requests cmdb_software
    itil_requester_group_mappings itil_attachments catalog_items catalog_requested_item_values catalog_requested_items
    catalog_item_fields itil_scan_agents cmdb_contract_items cmdb_applications cmdb_application_installations cmdb_application_users
    lookup_field_values cmdb_application_field_data cmdb_application_text_field_data cmdb_application_user_additional_data
    itil_task_field_data catalog_requested_item_additional_values catalog_requested_item_ms_values itil_problem_additional_data asset_assignment_histories itil_scan_agent_data_trends itil_probe_data_trends
    cmdb_contracts cmdb_contract_renewals signature_requests signature_usage ticket_archived_data language_mappings translated_field_data catalog_category_hierarchy user_module_load_configs assignment_policies skills policies policy_details risk_profiles]
  PARTITION_SIZE = 128

  PARTITION_COLUMN = "account_id"


  def self.add_auto_increment
    PARTITION_TABLES.each do |table_name|
      ActiveRecord::Base.connection.execute("alter table #{table_name} MODIFY COLUMN id bigint(20) UNSIGNED NOT NULL AUTO_INCREMENT;")
    end
  end

  def self.process
    PARTITION_TABLES.each do |table_name|
      ActiveRecord::Base.connection.execute("alter table #{table_name} partition by hash(#{PARTITION_COLUMN}) partitions #{PARTITION_SIZE};")
    end
  end

end

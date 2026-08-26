class CreateInstanceServiceAndModuleMappingsTable < ActiveRecord::Migration[5.2]
  shard :none

  MODULE_MAPPING_COLUMNS = %w(module_name instance_service_id module_configuration_name module_configuration_data previous_module_configuration status remote_module).freeze

  CONFIG_MODEL_NAME_MAP = {
    AccountAdditionalConfiguration: "AccountAdditionalSettings",
    UserFieldGroupConfiguration: "UserFieldGroup",
    UserFieldConfiguration: "ContactField",
    DepartmentFieldConfiguration: "DepartmentFormField",
    PurchaseOrderFieldConfiguration: "Pom::PurchaseOrderFormField ",
    VendorFieldConfiguration: "Itil::VendorFormField",
    SoftwareFieldConfiguration: "Cmdb::ApplicationForm",
    RelationshipTypeConfiguration: "Cmdb::RelationshipType",
    VendorConfiguration: "Itil::Vendor",
    AssetDepreciationConfiguration: "Cmdb::Finance::Depreciation",
    AssetTypeConfiguration: "Cmdb::CiType",
    AssetTypeFieldConfiguration: "Cmdb::CiTypeField",
    ProductConfiguration: "Itil::Product",
    RoleConfiguration: "Role",
    LocationConfiguration: "Cmdb::Location",
    DepartmentConfiguration: "Itil::Department",
    UserConfiguration: "User",
    AgentConfiguration: "Agent",
    RequesterGroupConfiguration: "Itil::RequesterGroup",
    CabConfiguration: "Itil::Cab",
    WorkspaceConfiguration: "Workspace",
    BusinessCalendarConfiguration: "BusinessCalendar",
    AgentGroupConfiguration: "AgentGroup",
    WorkspacePermissionConfiguration: "WorkspacePrivilege",
    TicketClosureRulesConfiguration: "Config",
    ProblemClosureRulesConfiguration: "Config",
    ItilCredentialConfiguration: "Itil::Credentials",
    TicketFieldConfiguration: "Helpdesk::TicketField",
    ChangeFieldConfiguration: "Itil::ChangeField",
    ChangeAnalysisFieldConfiguration: "Itil::ChangeAnalysisField",
    ReleaseFieldConfiguration: "Itil::ReleaseField",
    ProblemFieldConfiguration: "Itil::ProblemField",
    TicketTaskFieldConfiguration: "Itil::ItTaskFormField ",
    ProblemTaskFieldConfiguration: "Itil::ItTaskFormField ",
    ChangeTaskFieldConfiguration: "Itil::ItTaskFormField ",
    ReleaseTaskFieldConfiguration: "Itil::ItTaskFormField ",
    AssetConfiguration: "Asset",
    DocumentTemplateConfiguration: "DocumentTemplate",
    CatalogCategoryConfiguration: "Catalog::Category",
    CatalogItemConfiguration: "Catalog::Item",
    TicketBusinessCalendarPolicyConfiguration: "BusinessCalendarPolicy",
    ChangeBusinessCalendarPolicyConfiguration: "BusinessCalendarPolicy",
    ProblemBusinessCalendarPolicyConfiguration: "BusinessCalendarPolicy",
    BusinessObjectConfiguration: "Itil::BusinessObject",
    TicketSlaPolicyConfiguration: "Helpdesk::SlaPolicy",
    ChangeSlaPolicyConfiguration: "Helpdesk::SlaPolicy",
    ProblemSlaPolicyConfiguration: "Helpdesk::SlaPolicy",
    TicketOlaPolicyConfiguration: "Helpdesk::OlaPolicy",
    ChangeOlaPolicyConfiguration: "Helpdesk::OlaPolicy",
    ProblemOlaPolicyConfiguration: "Helpdesk::OlaPolicy",
    ReleaseOlaPolicyConfiguration: "Helpdesk::OlaPolicy",
    TicketBusinessRuleConfiguration: "BusinessRule",
    ChangeBusinessRuleConfiguration: "BusinessRule",
    ServiceRequestBusinessRuleConfiguration: "BusinessRule",
    StateFlowConfiguration: "StateMachine::StateFlow",
    TicketEventWorkflowConfiguration: "Workflow::WfBase",
    TicketScheduleWorkflowConfiguration: "Workflow::WfBase",
    ChangeEventWorkflowConfiguration: "Workflow::WfBase",
    ChangeScheduleWorkflowConfiguration: "Workflow::WfBase",
    ProblemEventWorkflowConfiguration: "Workflow::WfBase",
    ProblemScheduleWorkflowConfiguration: "Workflow::WfBase",
    ReleaseEventWorkflowConfiguration: "Workflow::WfBase",
    ReleaseScheduleWorkflowConfiguration: "Workflow::WfBase",
    AssetEventWorkflowConfiguration: "Workflow::WfBase",
    AssetScheduleWorkflowConfiguration: "Workflow::WfBase",
    IttaskEventWorkflowConfiguration: "Itil::ItTask",
    IttaskScheduleWorkflowConfiguration: "Itil::ItTask",
    SupervisorRuleConfiguration: "VaRule",
    TicketEmailNotificationConfiguration: "Itil::EmailNotification",
    ProblemEmailNotificationConfiguration: "Itil::EmailNotification",
    ChangeEmailNotificationConfiguration: "Itil::EmailNotification",
    ReleaseEmailNotificationConfiguration: "Itil::EmailNotification",
    CmdbEmailNotificationConfiguration: "Itil::EmailNotification",
    ContractEmailNotificationConfiguration: "Itil::EmailNotification",
    TaskEmailNotificationConfiguration: "Itil::EmailNotification",
    PurchaseOrderEmailNotificationConfiguration: "Itil::EmailNotification",
    OncallSchedulingEmailNotificationConfiguration: "Itil::EmailNotification",
    StatusPageEmailNotificationConfiguration: "Itil::EmailNotification",
    ProjectEmailNotificationConfiguration: "Itil::EmailNotification",
    FrProjectEmailNotificationConfiguration: "Itil::EmailNotification",
    WorkspaceEmailNotificationConfiguration: "Itil::EmailNotification",
    ContactFieldChoiceConfiguration: "ContactFieldChoice",
    AssetStateConfiguration: "Cmdb::CiTypeField",
    CatalogItemFormFieldConfiguration: "Catalog::Item",
    TicketPicklistConfiguration: "Helpdesk::TicketField",
    TicketSourceChoiceConfiguration: "Helpdesk::TicketField",
    TicketStatusChoiceConfiguration: "Helpdesk::TicketField",
    ChangePicklistConfiguration: "Itil::ChangeField",
    ChangeFieldStatusConfiguration: "Itil::ChangeField",
    ProblemPicklistConfiguration: "Itil::ProblemField",
    ProblemFieldStatusConfiguration: "Itil::ProblemField",
    ReleasePicklistConfiguration: "Itil::ReleaseField",
    ReleaseFieldStatusConfiguration: "Itil::ReleaseField",
    LegoFieldConfiguration: "Itil::BusinessObject",
    ServiceCatalogMultiLingualConfiguration: "MultiLingual::LanguageMapping",
    SurveyConfiguration: "Survey",
    SurveyTriggerConfiguration: "Csat::SurveyTrigger"
  }
  
  def self.up
    begin
      MigrationTemplates.execute!('create_table', { sql: instance_services_table, table_name: 'instance_services' })
    rescue => ex
      puts "Exception in creating instance_services table: #{ex.message}"
    end
    begin
      MigrationTemplates.execute!('create_table', { sql: instance_service_module_mappings_table, table_name: 'instance_service_module_mappings' })
    rescue => ex
      puts "Exception in creating instance_service_module_mappings_table table: #{ex.message}, #{ex.backtrace}"
    end
    begin
      InstanceService.destroy_all
      InstanceServiceModuleMapping.destroy_all
      instance_service = populate_instance_service
      populate_instance_service_module_mappings(instance_service)
    rescue => ex
      puts "Exception in creating instance_service_module_mappings_table table: #{ex.message}, #{ex.backtrace}"
    end
  end

  def self.down
    begin
      drop_table_sql = "DROP TABLE `instance_services`;"
      MigrationTemplates.execute!("alter_table", { sql: drop_table_sql })
    rescue => ex
      puts "Exception in creating instance_services table: #{ex.message}, #{ex.backtrace}"
    end
    begin
      drop_table_sql = "DROP TABLE `instance_service_module_mappings`;"
      MigrationTemplates.execute!("alter_table", { sql: drop_table_sql })
    rescue => ex
      puts "Exception in creating instance_service_module_mappings_table table: #{ex.message}, #{ex.backtrace}"
    end
  end

  def self.instance_service_module_mappings_table
    "CREATE TABLE `instance_service_module_mappings` (
      `id` bigint NOT NULL AUTO_INCREMENT,
      `module_name` varchar(255) CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci NOT NULL,
      `instance_service_id` bigint NOT NULL,
      `module_configuration_name` varchar(255) CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci NOT NULL,
      `module_configuration_data` json DEFAULT NULL,
      `previous_module_configuration` varchar(255) CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci DEFAULT NULL,
      `status` tinyint NOT NULL DEFAULT '0',
      `remote_module` tinyint(1) NOT NULL DEFAULT '0',
      `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
      `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
      PRIMARY KEY (`id`),
      UNIQUE KEY `ismm_idx_module_configuration_name` (`module_configuration_name`),
      KEY `ismm_idx_instance_service_id` (`instance_service_id`),
      KEY `ismm_idx_status` (`status`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8 COLLATE=utf8_unicode_ci;"
  end

  def self.instance_services_table
    "CREATE TABLE `instance_services` (
    `id` bigint NOT NULL AUTO_INCREMENT,
    `name` varchar(255) CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci DEFAULT NULL,
    `host_url` varchar(255) CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci NOT NULL,
    `primary_token` varchar(255) CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci NOT NULL,
    `secondary_token` varchar(255) CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci DEFAULT NULL,
    `verified` tinyint(1) NOT NULL DEFAULT '0',
    `last_error_msg` varchar(255) CHARACTER SET utf8mb3 COLLATE utf8mb3_unicode_ci DEFAULT NULL,
    `created_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
    `updated_at` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb3 COLLATE=utf8mb3_unicode_ci;"
  end

  def self.populate_instance_service
    InstanceService.find_or_create_by(name: 'Freshservice', host_url: 'admin.freshservice.com/instance_management/sdk', verified: false)
  end

  def self.populate_instance_service_module_mappings(instance_service)
    module_mapping_rows = []
    failed_configurations = []
    previous_module_configuration = nil
    InstanceManagement::Constants::CONFIGURATIONS.each do |module_config_name, module_config_data|
      module_name = CONFIG_MODEL_NAME_MAP[module_config_name.to_sym]
      if module_name.nil?
        failed_configurations << module_config_name
        next
      end
      module_mapping_row = []
      module_config_data[:admin_home_exclude] = !InstanceManagement::Constants::ADMIN_HOME_ORDER.include?(module_config_name)
      module_mapping_row << module_name
      module_mapping_row << instance_service.id
      module_mapping_row << module_config_name
      module_mapping_row << module_config_data
      module_mapping_row << previous_module_configuration
      module_mapping_row << InstanceServiceModuleMapping.statuses[:active]
      module_mapping_row << false
      module_mapping_rows << module_mapping_row
      previous_module_configuration = module_config_name
    end
    InstanceServiceModuleMapping.import! MODULE_MAPPING_COLUMNS, module_mapping_rows, validate: false, on_duplicate_key_ignore: true
    puts "Failed configurations: #{failed_configurations.inspect}"
  end
end
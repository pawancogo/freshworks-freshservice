class AddPrevUiModuleConfigColumnToInstanceServiceModuleMapping < ActiveRecord::Migration[6.1]
  shard :none

  MODULE_MAPPING_COLUMNS = %w(module_name instance_service_id module_config_name module_config_data prev_module_config prev_ui_module_config status remote_module).freeze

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
    sql = 'ALTER TABLE instance_service_module_mappings 
              ADD COLUMN prev_ui_module_config varchar(255) DEFAULT NULL,
              DROP INDEX ismm_idx_module_configuration_name,
              RENAME COLUMN previous_module_configuration TO prev_module_config,
              RENAME COLUMN module_configuration_name TO module_config_name,
              RENAME COLUMN module_configuration_data TO module_config_data,
              ADD UNIQUE INDEX ismm_idx_module_config_name (`module_config_name`);'
    MigrationTemplates.execute!('alter_table', sql: sql, shards: 'global')
    InstanceServiceModuleMapping.reset_column_information
    InstanceServiceModuleMapping.destroy_all
    instance_service = InstanceService.find_or_initialize_by(name: 'Freshservice')
    instance_service.host_url = 'prakash.freshtitans.com' + '/api/_/sandbox-management/sdk'
    instance_service.save!
    populate_instance_service_module_mappings(instance_service)
  end

  def self.down
    sql = 'ALTER TABLE instance_service_module_mappings 
              DROP COLUMN prev_ui_module_config,
              DROP INDEX ismm_idx_module_config_name,
              RENAME COLUMN module_config_name TO module_configuration_name,
              RENAME COLUMN module_config_data TO module_configuration_data,
              RENAME COLUMN prev_module_config TO previous_module_configuration,
              ADD UNIQUE INDEX ismm_idx_module_configuration_name (`module_configuration_name`);'
    MigrationTemplates.execute!('alter_table', sql: sql, shards: 'global')
    InstanceServiceModuleMapping.reset_column_information
  end

  def self.populate_instance_service_module_mappings(instance_service)
    module_mapping_rows = []
    failed_configurations = []
    prev_module_config = nil
    InstanceManagement::Constants::CONFIGURATIONS.each do |module_config_name, module_config_data|
      module_name = CONFIG_MODEL_NAME_MAP[module_config_name.to_sym]
      if module_name.nil?
        failed_configurations << module_config_name
        next
      end
      module_mapping_row = []
      admin_home_index = InstanceManagement::Constants::ADMIN_HOME_ORDER.index(module_config_name)
      module_config_data[:admin_home_exclude] = admin_home_index.nil? ? true : false
      module_mapping_row << module_name
      module_mapping_row << instance_service.id
      module_mapping_row << module_config_name
      module_mapping_row << module_config_data
      module_mapping_row << prev_module_config
      if admin_home_index.to_i == 0
        module_mapping_row << nil
      else
        module_mapping_row << InstanceManagement::Constants::ADMIN_HOME_ORDER[admin_home_index - 1]
      end
      module_mapping_row << InstanceServiceModuleMapping.statuses[:active]
      module_mapping_row << false
      module_mapping_rows << module_mapping_row
      prev_module_config = module_config_name
    end
    InstanceServiceModuleMapping.import! MODULE_MAPPING_COLUMNS, module_mapping_rows, validate: false, on_duplicate_key_ignore: true
    puts "Failed configurations: #{failed_configurations.inspect}"
  end
end
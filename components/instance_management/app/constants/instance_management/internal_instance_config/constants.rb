# frozen_string_literal: true
module InstanceManagement
  module InternalInstanceConfig
    module Constants
      # INSTANCE_CONFIG_PARAMS are the mandatory params required to populate instance configuration for create/update action
      INSTANCE_CONFIG_PARAMS = %w(entity_api_name workspace_id title visible required parent_entity_api_name parent_module_type parent_ws_id).freeze
      # INSTANCE_CONFIG_UNIQUE_ID_PARAMS are the unique params required to populate/destroy instance configuration
      INSTANCE_CONFIG_UNIQUE_ID_PARAMS = %w(account_id model_id model_namespace model_config request_action_type).freeze
      FLOW_TYPES = %w(live clone).freeze
      CLONE_FLOW = 'clone'.freeze
      # INSTANCE_CONFIG_DEPENDENCY_UNIQUE_PARAMS are the unique params(present under primary data) required to populate instance configuration dependency
      INSTANCE_CONFIG_DEPENDENCY_UNIQUE_PARAMS = %w(model_id model_namespace model_config).freeze
      # INSTANCE_CONFIG_DEPENDENCY_PARAMS are the mandatory params required to populate instance configuration dependency
      INSTANCE_CONFIG_DEPENDENCY_PARAMS = %w(account_id request_action_type primary_data).freeze

      CLONE_EXCLUDED_UNIQUE_ID_PARAMS = %w(account_id model_namespace model_config request_action_type).freeze
      CLONE_EXCLUDED_CONFIG_PARAMS = %w(workspace_id).freeze
      CLONE_EXCLUDED_DEPENDENCY_PARAMS = %w(account_id request_action_type).freeze
      CLONE_EXCLUDED_DEPENDENCY_UNIQUE_PARAMS = %w(model_namespace model_config).freeze

      DESTROY_ACTION_TYPE = 'destroy'
      STATUS = {
        OPEN: 0,
        CONFIGURATION_SYNC_STARTED: 1,
        CONFIGURATION_SYNCED: 2,
        DATA_EXPORT_STARTED: 3,
        DATA_EXPORTED: 4,
        DATA_EXPORT_PROCESSED: 5,
        FAILED: 6
      }.freeze

      CLONE_TYPES = {
        CONFIGURATION_META: 'configuration_meta',
        CONFIGURATION_DATA: 'configuration_data'
      }.freeze

      MODULES_FOR_DEPENDENCY_CALCULATION = {
        'ServiceAssetConfiguration' => true
      }.freeze

      # Module names that require module_config_mappings in remote clone requests (modules with multiple config names)
      MODULES_REQUIRING_CONFIG_MAPPINGS = %w[BusinessRule].freeze

      ITAM_CONFIGURATION_MODULES = %w[D42AssetConfiguration D42DeviceConfiguration D42ResourceConfiguration D42BusinessAppConfiguration].freeze

      CHECKLIST_TEMPLATE_MODULE_CONFIG = 'ChecklistTemplateConfiguration'.freeze
      CHECKLIST_TEMPLATE_ENTITY_TYPE = 'ChecklistTemplate'.freeze

      CHECKLIST_CONFIGURATION_MODULES = %w[ChecklistTemplateConfiguration].freeze

      DEPENDENT_REFERENCE_MODULES = {
        # Risk policies reference risk profiles in action_data; export must pull profiles before policies sync.
        ChangeRiskPolicyConfiguration: ['ChangeRiskProfileConfiguration'],
        TicketEventWorkflowConfiguration: ITAM_CONFIGURATION_MODULES,
        ChangeEventWorkflowConfiguration: ITAM_CONFIGURATION_MODULES,
        ProblemEventWorkflowConfiguration: ITAM_CONFIGURATION_MODULES,
        ReleaseEventWorkflowConfiguration: ITAM_CONFIGURATION_MODULES,
        TicketScheduleWorkflowConfiguration: ITAM_CONFIGURATION_MODULES,
        ChangeScheduleWorkflowConfiguration: ITAM_CONFIGURATION_MODULES,
        ProblemScheduleWorkflowConfiguration: ITAM_CONFIGURATION_MODULES,
        ReleaseScheduleWorkflowConfiguration: ITAM_CONFIGURATION_MODULES,
        TicketSubflowConfiguration: ITAM_CONFIGURATION_MODULES,
        ChangeSubflowConfiguration: ITAM_CONFIGURATION_MODULES,
        ProblemSubflowConfiguration: ITAM_CONFIGURATION_MODULES,
        ReleaseSubflowConfiguration: ITAM_CONFIGURATION_MODULES,
        ServiceRequestBusinessRuleConfiguration: ITAM_CONFIGURATION_MODULES,
        InventoryWorkflowServiceConfiguration: ITAM_CONFIGURATION_MODULES,
        D42AssetConfiguration: ['D42AssetConfiguration'],
        D42DeviceConfiguration: ['D42DeviceConfiguration'],
        D42ResourceConfiguration: ['D42ResourceConfiguration'],
        CatalogItemConfiguration: CHECKLIST_CONFIGURATION_MODULES
      }.freeze

      CHECKLIST_TEMPLATE_MAPPINGS_INCLUDE_TEMPLATE = 'checklist_template'.freeze

      # Remote field mapping for D42 integrations
      REMOTE_FIELD_ENTITY_MAP = {
        associated_d42_device_ids: { entity_type: 'Device', module_type: 'D42DeviceConfiguration' },
        associated_d42_resource_ids: { entity_type: 'Resource', module_type: 'D42ResourceConfiguration' },
        associated_d42_asset_ids: { entity_type: 'Asset', module_type: 'D42AssetConfiguration' },
        associated_d42_business_service_ids: { entity_type: 'BusinessApp', module_type: 'D42BusinessAppConfiguration' },
        impacted_d42_business_service_ids: { entity_type: 'BusinessApp', module_type: 'D42BusinessAppConfiguration' },
        itam_assets: { entity_type: 'Asset', module_type: 'D42AssetConfiguration' },
        itam_devices: { entity_type: 'Device', module_type: 'D42DeviceConfiguration' },
        itam_resources: { entity_type: 'Resource', module_type: 'D42ResourceConfiguration' },
        itam_business_services: { entity_type: 'BusinessApp', module_type: 'D42BusinessAppConfiguration' },
        physicalsubtype_id: { entity_type: 'physicalsubtype', module_type: 'D42PhysicalSubtypeConfiguration' },
        asset_type_id: { entity_type: 'AssetType', module_type: 'D42AssetTypeConfiguration' }
      }.freeze
    end
  end
end

# frozen_string_literal: true
module InstanceManagement
  module Constants
    CONFIGURATIONS = {
      'AccountAdditionalConfiguration' => {
        global: true,
        visible: false
      },
      'UserFieldGroupConfiguration' => {
        global: true,
        reorderable: true,
        group: 'UserFields',
        has_dependency: true
      },
      'UserFieldConfiguration' => {
        global: true,
        reorderable: true,
        group: 'UserFields',
        has_dependency: true
      },
      'DepartmentFieldConfiguration' => {
        global: true,
        reorderable: true,
        formserv: true
      },
      'PurchaseOrderFieldConfiguration' => {
        global: true,
        reorderable: true,
        formserv: true
      },
      'VendorFieldConfiguration' => {
        global: true,
        reorderable: true,
        formserv: true
      },
      'SoftwareFieldConfiguration' => {
        global: true,
        reorderable: true,
        formserv: true
      },
      'RelationshipTypeConfiguration' => {
        global: true
      },
      'VendorConfiguration' => {
        global: true
      },
      'AssetDepreciationConfiguration' => {
        global: true
      },
      'AssetTypeConfiguration' => {
        global: true,
        intra_dependent: true,
        has_dependency: true,
        multipass_max: 5
      },
      'AssetTypeFieldConfiguration' => {
        global: true,
        reorderable: true,
        has_dependency: true
      },
      'ProductConfiguration' => {
        global: true,
        has_dependency: true
      },
      'RoleConfiguration' => {
        global: true
      },
      'LocationConfiguration' => {
        global: true,
        has_dependency: true
      },
      'DepartmentConfiguration' => {
        global: true,
        has_dependency: true
      },
      'UserConfiguration' => {
        global: true,
        visible: false,
        copy_only_referred: true
      },
      'AgentConfiguration' => {
        global: true
      },
      'RequesterGroupConfiguration' => {
        global: true,
        has_dependency: true
      },
      'CabConfiguration' => {
        global: true,
        has_dependency: true
      },
      'WorkspaceConfiguration' => {
        global: true,
        visible: false
      },
      'BusinessCalendarConfiguration' => {
        global: true,
        local: true,
        group: 'BusinessCalendar',
        has_dependency: true
      },
      'WorkScheduleConfiguration' => {
        global: true,
        has_dependency: true,
        features_required: [:work_schedule]
      },
      'AgentGroupConfiguration' => {
        local: true,
        has_dependency: true
      },
      'WorkspacePermissionConfiguration' => {
        global: true,
        local: true,
        visible: false
      },
      'TicketClosureRulesConfiguration' => {
        local: true,
        group: 'ClosureRules'
      },
      'ProblemClosureRulesConfiguration' => {
        local: true,
        group: 'ClosureRules',
        non_bs_template: true
      },
      'ItilCredentialConfiguration' => {
        global: true,
        local: true
      },
      'TicketFieldConfiguration' => {
        global: true,
        local: true,
        group: 'FormFields',
        sub_group: 'TicketFields',
        reorderable: true,
        has_dependency: true
      },
      'ChangeFieldConfiguration' => {
        global: true,
        local: true,
        group: 'FormFields',
        sub_group: 'ChangeFields',
        reorderable: true,
        non_bs_template: true,
        has_dependency: true
      },
      'ChangeAnalysisFieldConfiguration' => {
        global: true,
        local: true,
        group: 'FormFields',
        sub_group: 'ChangeFields',
        reorderable: true,
        non_bs_template: true
      },
      'ReleaseFieldConfiguration' => {
        global: true,
        local: true,
        group: 'FormFields',
        sub_group: 'ReleaseFields',
        reorderable: true,
        non_bs_template: true
      },
      'ProblemFieldConfiguration' => {
        global: true,
        local: true,
        group: 'FormFields',
        sub_group: 'ProblemFields',
        reorderable: true,
        non_bs_template: true
      },
      'TicketTaskFieldConfiguration' => {
        global: true,
        reorderable: true,
        formserv: true,
        group: 'FormFields',
        sub_group: 'TicketFields'
      },
      'ProblemTaskFieldConfiguration' => {
        global: true,
        reorderable: true,
        formserv: true,
        group: 'FormFields',
        sub_group: 'ProblemFields'
      },
      'ChangeTaskFieldConfiguration' => {
        global: true,
        reorderable: true,
        formserv: true,
        group: 'FormFields',
        sub_group: 'ChangeFields'
      },
      'ReleaseTaskFieldConfiguration' => {
        global: true,
        reorderable: true,
        formserv: true,
        group: 'FormFields',
        sub_group: 'ReleaseFields'
      },
      'AssetConfiguration' => {
        local: true,
        visible: false,
        copy_only_referred: true,
        has_dependency: true
      },
      'D42AssetCustomKeyConfiguration' => {
        reorderable: true,
        intra_dependent: true,
        global: true,
        group: 'InventoryFields',
        url: '/itam/core/asset_custom_key/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42BuildingCustomKeyConfiguration' => {
        reorderable: true,
        intra_dependent: true,
        global: true,
        group: 'InventoryFields',
        url: '/itam/core/building_custom_key/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42CustomerCustomKeyConfiguration' => {
        reorderable: true,
        intra_dependent: true,
        global: true,
        group: 'InventoryFields',
        url: '/itam/core/customer_custom_key/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42DeviceCustomKeyConfiguration' => {
        reorderable: true,
        intra_dependent: true,
        global: true,
        group: 'InventoryFields',
        url: '/itam/core/device_custom_key/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42HardwareCustomKeyConfiguration' => {
        reorderable: true,
        intra_dependent: true,
        global: true,
        group: 'InventoryFields',
        url: '/itam/core/hardware_custom_key/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42OrganisationCustomKeyConfiguration' => {
        reorderable: true,
        intra_dependent: true,
        global: true,
        group: 'InventoryFields',
        url: '/itam/core/organisation_custom_key/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42RackCustomKeyConfiguration' => {
        reorderable: true,
        intra_dependent: true,
        global: true,
        group: 'InventoryFields',
        url: '/itam/core/rack_custom_key/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42ResourceCustomKeyConfiguration' => {
        reorderable: true,
        intra_dependent: true,
        global: true,
        group: 'InventoryFields',
        url: '/itam/core/resource_custom_key/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42RoomCustomKeyConfiguration' => {
        reorderable: true,
        intra_dependent: true,
        global: true,
        group: 'InventoryFields',
        url: '/itam/core/room_custom_key/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42CloudInfrastructureCustomKeyConfiguration' => {
        reorderable: true,
        intra_dependent: true,
        global: true,
        group: 'InventoryFields',
        url: '/itam/core/cloudinfrastructure_custom_key/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42AssetNumberProfileConfiguration' => {
        intra_dependent: true,
        global: true,
        visible: false,
        url: '/itam/rackraj/asset_number_profile/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42AssetTypeConfiguration' => {
        global: true,
        intra_dependent: true,
        multipass_max: 5,
        url: '/itam/core/assettype/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42AssetServiceLevelConfiguration' => {
        global: true,
        intra_dependent: true,
        multipass_max: 5,
        url: '/itam/core/asset_service_level/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42BuildingConfiguration' => {
        global: true,
        local: true,
        url: '/itam/core/building/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42CustomerTypeConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/core/customertype/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42CustomerConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/core/customer/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42OrganisationConfiguration' => {
        global: true,
        intra_dependent: true,
        url: '/itam/core/vendor/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42CloudInfrastructureConfiguration' => {
        global: true,
        intra_dependent: true,
        local: true,
        visible: false,
        url: '/itam/core/cloudinfrastructure/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42PatchPanelPortTypeConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/core/patchpanelporttype/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42PatchPanelModelConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/rackraj/patch_panel_model/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42PatchPanelPortConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/rackraj/patch_panel_port/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42PatchPanelModuleModelConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/rackraj/patch_panel_module_model/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42TapModuleModelConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/core/tap_module_model/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42PortsInTapModuleModelConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/core/tap_module_model/%{parent_entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42RoomConfiguration' => {
        global: true,
        intra_dependent: true,
        local: true,
        url: '/itam/core/room/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42RackConfiguration' => {
        global: true,
        intra_dependent: true,
        local: true,
        url: '/itam/core/rack/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42HardwareConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/core/hardware/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42ConnIdConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42DeviceCategoryConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/rackraj/devicecategory/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42ChassisSlotConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/core/hardware/%{parent_entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42PhysicalSubtypeConfiguration' => {
        global: true,
        intra_dependent: true,
        url: '/itam/core/physicalsubtype/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42ServiceLevelConfiguration' => {
        global: true,
        intra_dependent: true,
        url: '/itam/core/service_level/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42SwitchConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/autodiscover/snmp/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42DeviceConfiguration' => {
        local: true,
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/core/device/%{entity_id}',
        copy_only_referred: true,
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42AssetConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        url: '/itam/core/asset/%{entity_id}',
        local: true,
        copy_only_referred: true,
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42ResourceConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        local: true,
        url: '/itam/core/resource/%{entity_id}',
        copy_only_referred: true,
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42DeviceAliasConfiguration' => {
        local: true,
        global: true,
        visible: false,
        intra_dependent: true,
        copy_only_referred: true,
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42BusinessAppCustomKeyConfiguration' => {
        reorderable: true,
        intra_dependent: true,
        global: true,
        group: 'InventoryFields',
        url: '/itam/core/businessapp_custom_key/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42BusinessAppMigrationGroupConfiguration' => {
        global: true,
        intra_dependent: true,
        multipass_max: 5,
        url: '/itam/core/businessappmigrationgroup/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42BusinessAppCriticalityConfiguration' => {
        global: true,
        intra_dependent: true,
        multipass_max: 5,
        url: '/itam/rackraj/businessappcriticality/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42BusinessAppConfiguration' => {
        global: true,
        visible: false,
        intra_dependent: true,
        local: true,
        url: '/itam/core/businessservice/%{entity_id}',
        copy_only_referred: true,
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'D42BusinessServiceTypeConfiguration' => {
        global: true,
        intra_dependent: true,
        multipass_max: 5,
        url: '/itam/core/businessservicetype/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'DocumentTemplateConfiguration' => {
        local: true
      },
      'ServiceCatalogSharedFieldConfiguration' => {
        local: true,
        visible: true,
        group: 'ServiceCatalog',
        has_dependency: true,
        formserv: true
      },
      'CatalogCategoryConfiguration' => {
        local: true,
        group: 'ServiceCatalog',
        intra_dependent: true,
        has_dependency: true
      },
      'CatalogItemConfiguration' => {
        local: true,
        group: 'ServiceCatalog',
        has_dependency: true
      },
      'TicketBusinessCalendarPolicyConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'BusinessCalendar',
        sub_group: 'BusinessCalendarPolicy',
        has_dependency: true
      },
      'ChangeBusinessCalendarPolicyConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'BusinessCalendar',
        sub_group: 'BusinessCalendarPolicy',
        non_bs_template: true,
        has_dependency: true
      },
      'ProblemBusinessCalendarPolicyConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'BusinessCalendar',
        sub_group: 'BusinessCalendarPolicy',
        non_bs_template: true,
        has_dependency: true
      },
      'BusinessObjectConfiguration' => {
        global: true,
        local: true,
        has_dependency: true
      },
      'TicketSlaPolicyConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'SlaOlaPolicy',
        sub_group: 'SlaPolicy',
        has_dependency: true
      },
      'ChangeSlaPolicyConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'SlaOlaPolicy',
        sub_group: 'SlaPolicy',
        non_bs_template: true,
        has_dependency: true
      },
      'ProblemSlaPolicyConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'SlaOlaPolicy',
        sub_group: 'SlaPolicy',
        non_bs_template: true,
        has_dependency: true
      },
      'TicketOlaPolicyConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'SlaOlaPolicy',
        sub_group: 'OlaPolicy',
        has_dependency: true
      },
      'ChangeOlaPolicyConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'SlaOlaPolicy',
        sub_group: 'OlaPolicy',
        non_bs_template: true,
        has_dependency: true
      },
      'ProblemOlaPolicyConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'SlaOlaPolicy',
        sub_group: 'OlaPolicy',
        non_bs_template: true,
        has_dependency: true
      },
      'ReleaseOlaPolicyConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'SlaOlaPolicy',
        sub_group: 'OlaPolicy',
        non_bs_template: true,
        has_dependency: true
      },
      'TicketBusinessRuleConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'BusinessRule',
        has_dependency: true
      },
      'ChangeBusinessRuleConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'BusinessRule',
        non_bs_template: true,
        has_dependency: true
      },
      'ChangeRiskProfileConfiguration' => {
        url: '/b/ws/%{workspace_id}/admin/change-risk-policies/%{entity_id}/edit-risk-profile',
        fallback_url: '/b/ws/%{workspace_id}/admin/change-risk-policies',
        global: true,
        local: true,
        reorderable: true,
        group: 'ChangeRisk',
        non_bs_template: true,
        has_dependency: true,
        flags_required: [:itsm_change_risk_mgmt]
      },
      'ChangeRiskPolicyConfiguration' => {
        url: '/b/ws/%{workspace_id}/admin/change-risk-policies/%{entity_id}/edit-policy',
        fallback_url: '/b/ws/%{workspace_id}/admin/change-risk-policies',
        global: true,
        local: true,
        reorderable: true,
        group: 'ChangeRisk',
        non_bs_template: true,
        has_dependency: true,
        intra_dependent: true,
        flags_required: [:itsm_change_risk_mgmt]
      },
      'ServiceRequestBusinessRuleConfiguration' => {
        local: true,
        reorderable: true,
        group: 'BusinessRule',
        has_dependency: true
      },
      'StateFlowConfiguration' => {
        local: true,
        non_bs_template: true,
        has_dependency: true
      },
      'TicketEventWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'EventWorkflow',
        has_dependency: true
      },
      'TicketScheduleWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'ScheduleWorkflow',
        has_dependency: true
      },
      'TicketSubflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'Subflow',
        has_dependency: true,
        flags_required: [:er_subflows]
      },
      'ChangeEventWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'EventWorkflow',
        non_bs_template: true,
        has_dependency: true
      },
      'ChangeScheduleWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'ScheduleWorkflow',
        non_bs_template: true,
        has_dependency: true
      },
      'ChangeSubflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'Subflow',
        non_bs_template: true,
        has_dependency: true,
        flags_required: [:er_subflows]
      },
      'ProblemEventWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'EventWorkflow',
        non_bs_template: true,
        has_dependency: true
      },
      'ProblemScheduleWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'ScheduleWorkflow',
        non_bs_template: true,
        has_dependency: true
      },
      'ProblemSubflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'Subflow',
        non_bs_template: true,
        has_dependency: true,
        flags_required: [:er_subflows]
      },
      'ReleaseEventWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'EventWorkflow',
        non_bs_template: true,
        has_dependency: true
      },
      'ReleaseScheduleWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'ScheduleWorkflow',
        non_bs_template: true,
        has_dependency: true
      },
      'ReleaseSubflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'Subflow',
        non_bs_template: true,
        has_dependency: true,
        flags_required: [:er_subflows]
      },
      'AssetEventWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'EventWorkflow',
        has_dependency: true
      },
      'AssetScheduleWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'ScheduleWorkflow',
        has_dependency: true
      },
      'InventoryWorkflowServiceConfiguration' => {
        global: false,
        local: true,
        group: 'Workflow',
        sub_group: 'EventWorkflow',
        reorderable: true,
        has_dependency: true,
        admin_home_exclude: false,
        url: '/ws/%{workspace_id}/admin/itam_automators/%{entity_id}',
        flags_required: [:itam_powered_from_device42],
        skip_ws_migration: true
      },
      'IttaskEventWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'EventWorkflow',
        has_dependency: true
      },
      'IttaskScheduleWorkflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'ScheduleWorkflow',
        has_dependency: true
      },
      'IttaskSubflowConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        group: 'Workflow',
        sub_group: 'Subflow',
        has_dependency: true,
        flags_required: [:er_subflows]
      },
      'SupervisorRuleConfiguration' => {
        global: true,
        local: true,
        reorderable: true,
        has_dependency: true
      },
      'TicketEmailNotificationConfiguration' => {
        global: true,
        local: true,
        group: 'EmailNotifications'
      },
      'ProblemEmailNotificationConfiguration' => {
        local: true,
        group: 'EmailNotifications'
      },
      'ChangeEmailNotificationConfiguration' => {
        local: true,
        group: 'EmailNotifications'
      },
      'ReleaseEmailNotificationConfiguration' => {
        local: true,
        group: 'EmailNotifications'
      },
      'CmdbEmailNotificationConfiguration' => {
        local: true,
        group: 'EmailNotifications'
      },
      'ContractEmailNotificationConfiguration' => {
        local: true,
        group: 'EmailNotifications'
      },
      'TaskEmailNotificationConfiguration' => {
        local: true,
        group: 'EmailNotifications'
      },
      'PurchaseOrderEmailNotificationConfiguration' => {
        local: true,
        group: 'EmailNotifications'
      },
      'OncallSchedulingEmailNotificationConfiguration' => {
        local: true,
        group: 'EmailNotifications'
      },
      'StatusPageEmailNotificationConfiguration' => {
        local: true,
        group: 'EmailNotifications'
      },
      'ProjectEmailNotificationConfiguration' => {
        global: true,
        group: 'EmailNotifications'
      },
      'FrProjectEmailNotificationConfiguration' => {
        global: true,
        group: 'EmailNotifications'
      },
      'WorkspaceEmailNotificationConfiguration' => {
        global: true,
        group: 'EmailNotifications'
      },
      'ContactFieldChoiceConfiguration' => {
        parent: 'UserFieldConfiguration',
        global: true,
        visible: false
      },
      'AssetStateConfiguration' => {
        parent: 'AssetTypeFieldConfiguration',
        global: true,
        visible: false
      },
      'CatalogItemFormFieldConfiguration' => {
        parent: 'CatalogItemConfiguration',
        local: true,
        visible: false
      },
      'TicketPicklistConfiguration' => {
        parent: 'TicketFieldConfiguration',
        global: true,
        local: true,
        visible: false
      },
      'TicketSourceChoiceConfiguration' => {
        parent: 'TicketFieldConfiguration',
        global: true,
        local: true,
        visible: false
      },
      'TicketStatusChoiceConfiguration' => {
        parent: 'TicketFieldConfiguration',
        global: true,
        local: true,
        visible: false
      },
      'ChangePicklistConfiguration' => {
        parent: 'ChangeFieldConfiguration',
        global: true,
        local: true,
        visible: false
      },
      'ChangeFieldStatusConfiguration' => {
        parent: 'ChangeFieldConfiguration',
        global: true,
        local: true,
        visible: false
      },
      'ProblemPicklistConfiguration' => {
        parent: 'ProblemFieldConfiguration',
        global: true,
        local: true,
        visible: false
      },
      'ProblemFieldStatusConfiguration' => {
        parent: 'ProblemFieldConfiguration',
        global: true,
        local: true,
        visible: false
      },
      'ReleasePicklistConfiguration' => {
        parent: 'ReleaseFieldConfiguration',
        global: true,
        local: true,
        visible: false
      },
      'ReleaseFieldStatusConfiguration' => {
        parent: 'ReleaseFieldConfiguration',
        global: true,
        local: true,
        visible: false
      },
      'LegoFieldConfiguration' => {
        parent: 'BusinessObjectConfiguration',
        global: true,
        local: true,
        visible: false
      },
      'ServiceCatalogMultiLingualConfiguration' => {
        local: true,
        visible: true,
        group: 'ServiceCatalog'
      },
      'SurveyConfiguration' => {
        local: true,
        global: true,
        group: 'Surveys',
        reorderable: true,
        flags_required: [:csat_survey_serv, :itsm_csat_survey_sandbox]
      },
      'SurveyTriggerConfiguration' => {
        local: true,
        global: true,
        group: 'Surveys',
        reorderable: true,
        has_dependency: true,
        module_in_banner: true,
        flags_required: [:csat_survey_serv, :itsm_csat_survey_sandbox]
      },
      'RequestedForConditionsConfiguration' => {
        global: true,
        visible: false,
      },
      'TicketAssignmentPolicyConfiguration' => {
        url: '/ws/%{workspace_id}/a/admin/policies-rules/ticket-assignment-policy/%{entity_id}/edit',
        local: true,
        reorderable: true,
        has_dependency: true,
        features_required: [:route_iq]
      },
      'JourneyConfiguration' => {
        url: '/b/admin/journey-configs/%{entity_id}/board/activities',
        local: false,
        global: true,
        visible: true,
        reorderable: true,
        has_dependency: true,
        features_required: [:journeys]
      },
      'ProblemBusinessRuleConfiguration' => {
        url: '/ws/%{workspace_id}/admin/problem_business_rules/%{entity_id}/edit',
        global: true,
        local: true,
        reorderable: true,
        group: 'BusinessRule',
        non_bs_template: true,
        flags_required: [:itsm_problem_business_rule]
      },
      'ItilSharedPicklistConfiguration' => {
        parent: 'ProblemFieldConfiguration',
        global: true,
        local: true,
        visible: false
      },
      'Itil::ItTaskFormFieldChoiceConfiguration' => {
        parent: 'FormFields',
        global: true,
        formserv: true,
        visible: false
      },
      'TicketTaskBusinessRuleConfiguration' => {
        url: '/ws/%{workspace_id}/admin/ticket_task_business_rules/%{entity_id}/edit',
        global: true,
        reorderable: true,
        local: true,
        group: 'BusinessRule',
        flags_required: [:itsm_task_business_rule],
        has_dependency: true
      },
      'ProblemTaskBusinessRuleConfiguration' => {
        url: '/ws/%{workspace_id}/admin/problem_task_business_rules/%{entity_id}/edit',
        global: true,
        local: true,
        reorderable: true,
        group: 'BusinessRule',
        non_bs_template: true,
        flags_required: [:itsm_task_business_rule],
        has_dependency: true
      },
      'ChangeTaskBusinessRuleConfiguration' => {
        url: '/ws/%{workspace_id}/admin/change_task_business_rules/%{entity_id}/edit',
        global: true,
        local: true,
        reorderable: true,
        group: 'BusinessRule',
        flags_required: [:itsm_task_business_rule],
        non_bs_template: true,
        has_dependency: true
      }
    }

    ADMIN_HOME_ORDER = %w(
      AgentConfiguration
      RoleConfiguration
      DepartmentConfiguration
      DepartmentFieldConfiguration
      UserConfiguration
      UserFieldGroupConfiguration
      UserFieldConfiguration
      CabConfiguration
      AgentGroupConfiguration
      RequesterGroupConfiguration
      BusinessCalendarConfiguration
      WorkScheduleConfiguration
      TicketBusinessCalendarPolicyConfiguration
      ChangeBusinessCalendarPolicyConfiguration
      ProblemBusinessCalendarPolicyConfiguration
      TicketSlaPolicyConfiguration
      ChangeSlaPolicyConfiguration
      ProblemSlaPolicyConfiguration
      TicketOlaPolicyConfiguration
      ChangeOlaPolicyConfiguration
      ProblemOlaPolicyConfiguration
      ReleaseOlaPolicyConfiguration
      TicketFieldConfiguration
      TicketTaskFieldConfiguration
      ProblemFieldConfiguration
      ProblemTaskFieldConfiguration
      ChangeFieldConfiguration
      ChangeAnalysisFieldConfiguration
      ChangeTaskFieldConfiguration
      ReleaseFieldConfiguration
      ReleaseTaskFieldConfiguration
      TicketBusinessRuleConfiguration
      ChangeBusinessRuleConfiguration
      ChangeRiskProfileConfiguration
      ChangeRiskPolicyConfiguration
      ServiceRequestBusinessRuleConfiguration
      ProblemBusinessRuleConfiguration
      TicketTaskBusinessRuleConfiguration
      ProblemTaskBusinessRuleConfiguration
      ChangeTaskBusinessRuleConfiguration
      TicketClosureRulesConfiguration
      ProblemClosureRulesConfiguration
      StateFlowConfiguration
      CatalogCategoryConfiguration
      CatalogItemConfiguration
      ServiceCatalogMultiLingualConfiguration
      ServiceCatalogSharedFieldConfiguration
      DocumentTemplateConfiguration
      TicketEventWorkflowConfiguration
      TicketScheduleWorkflowConfiguration
      ChangeEventWorkflowConfiguration
      ChangeScheduleWorkflowConfiguration
      ProblemEventWorkflowConfiguration
      ProblemScheduleWorkflowConfiguration
      ReleaseEventWorkflowConfiguration
      ReleaseScheduleWorkflowConfiguration
      AssetEventWorkflowConfiguration
      AssetScheduleWorkflowConfiguration
      InventoryWorkflowServiceConfiguration
      IttaskEventWorkflowConfiguration
      IttaskScheduleWorkflowConfiguration
      SupervisorRuleConfiguration
      ItilCredentialConfiguration
      BusinessObjectConfiguration
      AssetTypeConfiguration
      AssetTypeFieldConfiguration
      ProductConfiguration
      VendorConfiguration
      VendorFieldConfiguration
      SoftwareFieldConfiguration
      PurchaseOrderFieldConfiguration
      LocationConfiguration
      AssetDepreciationConfiguration
      RelationshipTypeConfiguration
      AssetConfiguration
      AccountAdditionalConfiguration
      WorkspaceConfiguration
      WorkspacePermissionConfiguration
      SurveyConfiguration
      SurveyTriggerConfiguration
      RequestedForConditionsConfiguration
      TicketAssignmentPolicyConfiguration
      JourneyConfiguration
    )

    TICKET_EMAIL_NOTIFICATIONS = %w(TicketEmailNotificationConfiguration)
    WORKSPACE_EMAIL_NOTIFICATIONS = %w(WorkspaceEmailNotificationConfiguration)
    TASK_EMAIL_NOTIFICATIONS = %w(TaskEmailNotificationConfiguration)
    PCR_EMAIL_NOTIFICATION = %w(
      ProblemEmailNotificationConfiguration
      ChangeEmailNotificationConfiguration
      ReleaseEmailNotificationConfiguration
    )
    CONTRACT_EMAIL_NOTIFICATION = %w(ContractEmailNotificationConfiguration)
    PROJECT_EMAIL_NOTIFICATION = %w(ProjectEmailNotificationConfiguration)
    FR_PROJECT_EMAIL_NOTIFICATION = %w(FrProjectEmailNotificationConfiguration)
    ASSET_EMAIL_NOTIFICATION = %w(CmdbEmailNotificationConfiguration)
    PURCHASE_ORDER_EMAIL_NOTIFICATION = %w(PurchaseOrderEmailNotificationConfiguration)
    ON_CALL_SCHEDULING_EMAIL_NOTIFICATION = %w(OncallSchedulingEmailNotificationConfiguration)
    STATUS_PAGE_EMAIL_NOTIFICATION = %w(StatusPageEmailNotificationConfiguration)

    GLOBAL_CONFIGURATIONS = CONFIGURATIONS.select { |_module_name, options| options[:global] == true && options[:parent].blank? }
    LOCAL_CONFIGURATIONS = CONFIGURATIONS.select { |_module_name, options| options[:local] == true && options[:parent].blank? }

    FORMSERV_CONFIGURATIONS = CONFIGURATIONS.select { |_module_name, options| options[:formserv] == true }
    FORMSERV_MODELS = ['Itil::ItTaskFormFieldChoice', 'Itil::ItTaskFormField'].freeze
    FORMSERV_CHOICE_PARENT_MAP = {
      'Itil::ItTaskFormFieldChoice' => 'Itil::ItTaskFormField'
    }.freeze

    GLOBAL_MODULE_ORDER = GLOBAL_CONFIGURATIONS.keys
    LOCAL_MODULE_ORDER = LOCAL_CONFIGURATIONS.keys

    ONLY_REFERRED_CONFIGURATIONS = CONFIGURATIONS.select { |_module_name, options| options[:copy_only_referred] == true }.keys

    MAX_CLONED_ACCOUNT = 3

    REMOTE_MODULE_BATCH_SIZE = 20

    NEGATIVE_ONE = '-1'
  end
end

class Account
  module ItilAssociations
   extend ActiveSupport::Concern

  included do
    has_many :problems, class_name: 'Itil::Problem', dependent: :delete_all
    has_many :problem_fields, -> { problem_fields }, class_name: 'Itil::ProblemField', dependent: :delete_all
    # it is not present on the workspace level because global workspace and local workspace will have different associations but we have single workspace model
    has_one :global_problem_form, -> { where(module_id: FormService::Constants::FORM_MODULES[:global_problem_form]) }, class_name: 'Itil::GlobalProblemForm', inverse_of: :account
    has_one :formserv_module_configuration, -> { where(module_name: 'Itil::ProblemField') }, class_name: 'FormservModuleConfiguration', inverse_of: :account
    has_many :problem_filters, class_name: 'Itil::Filters::CustomProblemFilter'
    has_many :problem_statuses, -> { problem_statuses }, class_name: "Itil::Status"
    has_many :problem_nested_fields, -> { where(module_type: "Itil::ProblemField") }, class_name: "Itil::NestedField"

    has_many :itil_nested_fields, class_name: "Itil::NestedField"
    has_many :itil_fields, class_name: "Itil::CustomFormField"

    has_many :change_events, class_name: 'Itil::ChangeEvent'
    has_many :change_windows, class_name: 'Itil::ChangeWindow'

    has_many :itil_changes, class_name: 'Itil::Change', dependent: :delete_all
    has_many :change_fields, -> { change_fields }, class_name: 'Itil::ChangeField', dependent: :delete_all
    has_many :change_planning_fields, -> { change_planning_fields }, class_name: 'Itil::ChangeAnalysisField', dependent: :delete_all
    has_many :change_filters, class_name: 'Itil::Filters::CustomChangeFilter'
    has_many :change_statuses, -> { change_statuses }, class_name: "Itil::Status"
    has_many :change_nested_fields, -> { where(module_type: "Itil::ChangeField") }, class_name: "Itil::NestedField"
    
    has_many :releases, class_name: "Itil::Release", dependent: :delete_all
    has_many :release_fields, -> { release_fields }, class_name: "Itil::ReleaseField", dependent: :delete_all
    has_many :release_filters , class_name: 'Itil::Filters::CustomReleaseFilter'
    has_many :release_statuses, -> { release_statuses }, class_name: "Itil::Status"
    has_many :release_nested_fields, -> { where(module_type: "Itil::ReleaseField") }, class_name: "Itil::NestedField"
    
    has_many :itil_tickets, class_name: 'Itil::Ticket', dependent: :delete_all
    has_many :itil_notes, class_name: 'Itil::Note', dependent: :delete_all
    has_many :itil_tasks, class_name: "Itil::ItTask", dependent: :delete_all

    has_many :itil_statuses, :class_name => 'Itil::Status'

    has_many :relationship_types, class_name: 'Cmdb::RelationshipType', dependent: :delete_all
    has_many :ci_relationships, class_name: 'Cmdb::CiRelationship'
    has_many :departments, class_name: 'Itil::Department', dependent: :delete_all
    has_many :department_users, class_name: 'Itil::DepartmentUser', dependent: :delete_all
    has_many :cabs, class_name: 'Itil::Cab'
    has_many :approvals, class_name: 'Itil::Approval', dependent: :delete_all

    has_many :itil_products, class_name: "Itil::Product", dependent: :delete_all
    has_many :itil_product_vendors, class_name: "Itil::ProductVendor", dependent: :delete_all
    has_many :itil_vendors, class_name: "Itil::Vendor", dependent: :delete_all
    has_many :cmdb_locations, class_name: "Cmdb::Location", dependent: :delete_all
    has_many :cmdb_depreciations, class_name: "Cmdb::Finance::Depreciation", dependent: :delete_all
    has_many :ci_types, class_name: 'Cmdb::CiType', dependent: :delete_all
    has_many :ci_type_fields, class_name: 'Cmdb::CiTypeField', dependent: :delete_all
    has_many :reference_ci_type_fields, -> { where(field_type: ::Cmdb::AssetAssociationData::FIELD_TYPE_TO_REFERENCED_TABLE_MAPPING.keys) },  class_name: 'Cmdb::CiTypeField', inverse_of: :account
    has_many :nested_fields, class_name: 'Cmdb::NestedField', dependent: :delete_all
    has_many :ad_users, class_name: "Itil::AdUser", dependent: :delete_all
    has_many :domains, -> { where(domain_source: ::Itil::Domain::DOMAIN_SOURCE[:adsync]) }, class_name: "Itil::Domain"
    has_many :department_domains, -> { where(domain_source: ::Itil::Domain::DOMAIN_SOURCE[:department]) }, class_name: "Itil::Domain"
    has_many :config_items, class_name: "Cmdb::ConfigItem", dependent: :delete_all
    has_many :cmdb_config_item_sources, class_name: 'Cmdb::ConfigItemSource', dependent: :delete_all, inverse_of: :account
    has_many :cmdb_source_mappings, -> { where(item_type: ::Cmdb::SourceMapping::ITEM_TYPES[:config_item]) },  class_name: 'Cmdb::SourceMapping', dependent: :delete_all, inverse_of: :account
    has_many :asset_candidates, class_name: "Cmdb::AssetCandidate"
    has_many :cmdb_contracts, class_name: "Cmdb::Contract"
    has_many :cmdb_contract_items, class_name: "Cmdb::ContractItem"
    has_many :renewals, class_name: "Cmdb::ContractRenewal"
    has_many :cmdb_contract_types, class_name: 'Cmdb::ContractType'
    has_many :contract_type_fields, class_name: 'Cmdb::ContractTypeField'

    has_many :contract_filters , class_name: 'Cmdb::Filters::CustomContractFilter'
    has_many :asset_filters, class_name: 'Cmdb::Filters::CustomAssetFilter'
    has_many :cmdb_applications, class_name: "Cmdb::Application", dependent: :delete_all
    has_many :cmdb_application_categories, class_name: "Cmdb::ApplicationCategory", dependent: :delete_all
    has_many :cmdb_application_installations, class_name: "Cmdb::ApplicationInstallation", dependent: :delete_all
    has_many :cmdb_application_insights, class_name: 'Cmdb::ApplicationInsight', dependent: :delete_all
    has_many :cmdb_application_user_sources, class_name: 'Cmdb::ApplicationUserSource', dependent: :delete_all

    has_many :ci_level_0_fields, class_name: "Cmdb::CiLevel_0Field"
    has_many :ci_level_2_fields, class_name: "Cmdb::CiLevel_2Field"

    has_one :requester_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:contact]) }, 
      class_name: "Admin::DataImport"
    has_one :config_items_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:config_items]) }, 
      class_name: "Admin::DataImport"
    has_one :locations_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:locations]) },
      class_name: "Admin::DataImport"

    has_one :products_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:products])
      }, class_name: "Admin::DataImport"
    has_one :vendors_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:vendors]) }, class_name: "Admin::DataImport"

    has_many :ticket_time_sheets, -> {
      where(['helpdesk_tickets.deleted = ? AND helpdesk_tickets.spam = ?', false, false]) 
    }, class_name: 'Itil::TimeSheet', through: :tickets , source: :all_time_sheets

    has_one :itil_subscription, class_name: 'Itil::ItilSubscription'
    
    delegate :requester_limit, :asset_limit, :total_assets, :free_assets, 
      to: :itil_subscription, allow_nil: true
    delegate :free_plan?, :itil_free_plan?, to: :subscription, allow_nil: true

    has_many :itil_announcements, class_name: "Itil::Announcement"

    has_many :time_sheets, -> { where.not(workable_type: "Project").includes([:workable, :user]) }, class_name: 'Itil::TimeSheet'

    has_many :probes, class_name: "Itil::Probe", dependent: :delete_all
    has_many :probe_data_trends, class_name: 'Itil::ProbeDataTrend', dependent: :delete_all

    has_many :requesters, -> { where(helpdesk_agent: false, deleted: false, user_role: nil) }, 
      class_name: 'User'

    has_many :ticket_fields, -> { ticket_fields }, class_name: 'Helpdesk::TicketField'
    has_many :ticket_fields_with_sections, -> { ticket_fields_with_sections }, class_name: 'Helpdesk::TicketField'
    has_many :ticket_fields_and_picklist_values, -> { ticket_fields_and_picklist_values }, class_name: 'Helpdesk::TicketField'

    has_many :all_ticket_fields, -> { 
      where(parent_id: nil)
      .includes([:picklist_values, :flexifield_def_entry]) 
      .order(:position)
    }, class_name: 'Helpdesk::TicketField'
    has_many :ticket_fields_only, -> { where(deleted: false, parent_id: nil).order(:position) }, class_name: 'Helpdesk::TicketField'

    has_many :nested_ticket_fields, -> { nested_ticket_fields }, class_name: 'Helpdesk::NestedTicketField'
    has_many :active_nested_ticket_fields, -> { active_nested_ticket_fields }, class_name: 'Helpdesk::NestedTicketField', inverse_of: :account

    has_many :notification_settings, class_name: "Itil::NotificationSetting"

    has_many :cmdb_software, class_name: 'Cmdb::Software'
    has_many :cmdb_application_sources, class_name: 'Cmdb::ApplicationSource'
    has_many :cmdb_application_users, class_name: 'Cmdb::ApplicationUser', dependent: :delete_all
    has_one :blacklisted_software, class_name: 'Cmdb::BlacklistedSoftware'

    has_many :schedules, class_name: "Itil::Schedule"
    has_many :ci_asset_states, class_name: "Cmdb::CiTypeFieldValues", dependent: :destroy
    has_many :requested_catalog_items, class_name: "Catalog::RequestedItem"
    has_many :requester_groups, class_name: "Itil::RequesterGroup"
    has_many :requester_group_mappings, class_name: "Itil::RequesterGroupMapping"
    has_many :catalog_items, class_name: "Catalog::Item", dependent: :destroy
    has_many :global_catalog_items, -> { list_catalog_items }, class_name: "Catalog::Item", inverse_of: :account
    has_many :document_templates, class_name: 'DocumentTemplate', dependent: :destroy
    has_many :catalog_requested_documents, class_name: 'Catalog::RequestedDocument', inverse_of: :account
    has_many :signature_requests, -> { where(deleted: false) }, class_name: 'SignatureRequest', inverse_of: :account
    has_many :signature_usage, class_name: 'SignatureUsage'
    has_many :catalog_additional_item_mappings, class_name: "Catalog::AdditionalItem"
    has_many :custom_reports, class_name: "Itil::CustomReport", dependent: :destroy
    has_many :catalog_categories, -> { order(:position, :created_at) }, class_name: "Catalog::Category", dependent: :destroy, inverse_of: :account
    has_many :catalog_categories_v2, class_name: "Catalog::Category", dependent: :destroy, inverse_of: :account
    has_many :global_catalog_categories, -> { with_workspace_restriction }, class_name: "Catalog::Category", inverse_of: :account
    has_many :categories_with_zero_global_position, -> { category_count }, class_name: "Catalog::Category", inverse_of: :account
    has_many :catalog_item_fields, class_name: "Catalog::ItemField"
    has_many :catalog_nested_fields, class_name: "Catalog::NestedField"
    has_many :itil_attachments, class_name: "Itil::Attachment"

    has_many :service_requests, -> { where(ticket_type: "Service Request") },
      class_name: "Helpdesk::Ticket", dependent: :delete_all

    has_many :alerts, -> { where(ticket_type: "Alert") }, class_name: "Helpdesk::Ticket", dependent: :delete_all

    has_many :problem_observer_rules, -> { problem_observer_rules }, class_name: 'Itil::VaRule'

    has_many :all_problem_observer_rules, -> {
      where(rule_type: ::Va::Config::PROBLEM_OBSERVER_RULE)
      .order(:position)
    }, class_name: 'Itil::VaRule'

    has_many :change_observer_rules, -> { change_observer_rules }, class_name: 'Itil::VaRule'

    has_many :all_change_observer_rules, -> {
      where(rule_type: ::Va::Config::CHANGE_OBSERVER_RULE)
      .order(:position)
    }, class_name: 'Itil::VaRule'

    has_many :release_observer_rules, -> { release_observer_rules }, class_name: 'Itil::VaRule'

    has_many :all_release_observer_rules, -> {
      where(rule_type: ::Va::Config::RELEASE_OBSERVER_RULE)
      .order(:position)
    }, class_name: 'Itil::VaRule'

    has_many :change_va_rules, -> {
      where(rule_type: ::Va::Config::CHANGE_VA_RULE, active: true)
      .order(:position)
    }, class_name: 'Itil::VaRule'

    has_many :all_change_va_rules, -> {
      where(rule_type: ::Va::Config::CHANGE_VA_RULE)
      .order(:position)
    }, class_name: 'Itil::VaRule'

    has_many :scan_agents, class_name: "Itil::ScanAgent"
    has_many :scan_agent_data_trends, class_name: 'Itil::ScanAgentDataTrend', dependent: :delete_all

    has_one :freshdesk_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:freshdesk]) }, 
      class_name: 'Admin::DataImport'
    has_one :csv_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:csv]) }, 
      class_name: 'Admin::DataImport'
    has_one :freshservice_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:freshservice]) }, 
      class_name: 'Admin::DataImport'

    has_many :email_notifications, class_name: "Itil::EmailNotification"
    has_many :yammer_feeds, class_name: "Integrations::YammerFeed"

    has_many :cloud_services, class_name: "Integrations::CloudService", dependent: :delete_all
    # To-Do: Deprecated AWS types and fields are still supported in old accounts; Need to remove the below association during the removal of those types and fields
    has_many :aws_accounts, -> { where(service_type: ::Integrations::CloudService::SERVICE_TYPE[:aws]) }, class_name: 'Integrations::CloudService', inverse_of: :account

    has_many :okta_accounts, -> {
      where(service_type: ::Integrations::CloudService::SERVICE_TYPE[:okta])
    }, class_name: "Integrations::OktaAccount"

    has_many :azure_ad_accounts, -> {
      where(service_type: ::Integrations::CloudService::SERVICE_TYPE[:azure_ad])
    }, class_name: "Integrations::AzureAdAccount"

    has_many :gsuite_accounts, -> {
      where(service_type: ::Integrations::CloudService::SERVICE_TYPE[:gsuite])
    }, class_name: "Integrations::GsuiteAccount"

    has_many :service_authentications, class_name: "ServiceAuthentication", dependent: :delete_all

    has_one :priority_matrix, class_name: "PriorityMatrix"
    has_many :delegations, class_name: "Itil::Delegation"

    has_many :scheduled_tasks, class_name: 'Helpdesk::ScheduledTask'

    has_many :ad_user_field_mappings, class_name: "Cmdb::AdUserFieldMapping", dependent: :delete_all

    has_many :category_picklist_values, -> { 
      where(field_type: ::Itil::SharedPicklistValue::DEFAULT_CATEGORY).order(:position)
    }, as: :shareable, class_name: 'Itil::SharedPicklistValue'

    has_many :cmdb_requests, class_name: "Cmdb::Request", dependent: :destroy
    has_many :device42_cmdb_requests, class_name: 'Itam::Cmdb::Request', dependent: :destroy

    has_many :cmdb_impacted_service_requests, -> { impacted_service_requests }, class_name: 'Cmdb::Request', dependent: :destroy, inverse_of: :account

    has_many :application_requests, class_name: 'Cmdb::ApplicationRequest', dependent: :destroy

    %w(ticket problem change release).each do |mod|
      has_many "#{mod}_sections".to_sym, -> { where(field_type: ::Helpdesk::Section::SECTION_TYPES[mod.to_sym]) }, 
        class_name: 'Helpdesk::Section'
    end

    has_many :all_workflows, -> { where.not(status: ::Workflow::STATES[:archive]).order("position ASC") }, class_name: "Workflow::WfBase"
    # rubocop:disable all
    has_many :all_event_workflows, -> { where.not(status: ::Workflow::STATES[:archive]).where(workflow_type: [::Workflow::TYPES[:event_based], ::Workflow::TYPES[:scheduled]]).order('position ASC') }, class_name: 'Workflow::WfBase'
    has_many :all_subflows, -> { where.not(status: ::Workflow::STATES[:archive]).where(workflow_type: ::Workflow::TYPES[:subflow]).order('position ASC') }, class_name: 'Workflow::WfBase'
    has_many :all_loop_blocks, -> { where.not(status: ::Workflow::STATES[:archive]).where(workflow_type: ::Workflow::TYPES[:loop_block]).order('position ASC') }, class_name: 'Workflow::WfBase'
    # rubocop:enable all
    has_many :workflows, class_name: "Workflow::WfBase"

    has_many :stateflows, class_name: "StateMachine::StateFlow"

    has_many :department_forms

    has_one :vendor_form, class_name: "Itil::VendorForm"

    has_many :personalised_columns_views, class_name: "Wf::PersonalisedColumnsView", dependent: :delete_all

    has_many :asset_personalised_columns_views, -> { 
      where(["filter_type_id in (?)", [::Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:default_asset_filter],
        ::Cmdb::Filters::AssetPersonalisedColumnsView::FILTER_TYPE[:custom_asset_filter] ]]) 
    }, class_name: "Cmdb::Filters::AssetPersonalisedColumnsView"

    has_many :onboarding_templates, -> { where(template_type: ::EmployeeOnboardingTemplate::PARENT_TEMPLATES[:onboarding]) }, 
      class_name: "EmployeeOnboardingTemplate", dependent: :destroy

    has_many :offboarding_templates, -> { where(template_type: ::Offboarding::Template::PARENT_TEMPLATES[:offboarding]) },
             class_name: "Offboarding::Template", dependent: :destroy, inverse_of: :account

    has_many :onboarding_kits, -> { where(requestable_type: "OnboardingKit") }, class_name: "EmployeeOnboarding::Kit", dependent: :delete_all

    has_many :employee_onboardings, :class_name => 'OnboardingRequest',  dependent: :destroy

    has_many :offboarding_requests, class_name: 'Offboarding::OffboardingRequest'

    has_one :employee_onboarding_form, -> { where(module_id: ::FormService::Constants::FORM_MODULES[:employee_onboarding]) }, 
      class_name: "EmployeeOnboardingForm"

    has_one :employee_offboarding_form, -> { offboarding_form }, class_name: "Offboarding::InitiatorForm", inverse_of: :account

    has_one :offboarding_asset_form, -> { offboarding_asset_form }, class_name: "Offboarding::AssetForm", inverse_of: :account

    has_one :offboarding_software_form, -> { offboading_sw_form }, class_name: "Offboarding::SoftwareForm", inverse_of: :account

    has_one :cmdb_application_form, -> { where(module_id: ::FormService::Constants::FORM_MODULES[:cmdb_application]) }, class_name: "Cmdb::ApplicationForm"

    has_one :time_sheet_form, -> { where(module_id: ::FormService::Constants::FORM_MODULES[:time_sheet]) }, class_name: "Helpdesk::TimeSheetForm"

    has_one :workspace_form, -> { where(module_id: ::FormService::Constants::FORM_MODULES[:workspace]) }, class_name: 'WorkspaceForm', inverse_of: :account

    has_one :entity_form, -> { where(module_id: ::FormService::Constants::FORM_MODULES[:entity]) }, class_name: 'Entity::EntityForm', inverse_of: :account
    [:ticket, :problem, :change, :release].each do |mod|
      has_one "#{mod}_task_form".to_sym, -> { where(module_id: ::FormService::Constants::FORM_MODULES["#{mod}_task".to_sym]) }, class_name: 'Itil::ItTaskForm'
    end

    has_one :ticket_archival_form, class_name: 'Helpdesk::TicketArchivedForm'

    has_many :service_forms, class_name: "ServiceForm"

    has_one :employee_onboarding_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:employee_onboarding]) }, 
      class_name: "Admin::DataImport"

    has_many :purchase_orders, class_name: "Pom::PurchaseOrder", dependent: :delete_all
    has_many :purchase_order_items, class_name: "Pom::PurchaseOrderItem", dependent: :delete_all
    has_many :purchase_order_associations, class_name: "Pom::PurchaseOrderAssociation", dependent: :delete_all
    has_many :purchase_order_field_data, class_name: "Pom::PurchaseOrderFieldData", dependent: :delete_all
    has_many :purchase_order_text_field_data, class_name: "Pom::PurchaseOrderTextFieldData", dependent: :delete_all
    # TO-DO : Decouple main app ref FormService::Constants::FORM_MODULES
    has_one :purchase_order_form, -> { where(module_id: ::FormService::Constants::FORM_MODULES[:purchase_order]) }, class_name: "Pom::PurchaseOrderForm"

    has_many :itil_module_mappings, class_name: 'Itil::ModuleMapping'
    has_many :task_custom_filters, class_name: 'Task::Filters::CustomTaskFilter'
    has_many :data_migration_mappings, class_name: 'DataMigrationMapping'
    has_many :data_migrations, class_name: 'DataMigration'
    has_many :custom_onboarding_request_filters, class_name: 'Onboarding::Filters::CustomRequestFilter'
    has_many :custom_offboarding_request_filters, class_name: 'Offboarding::Filters::CustomRequestFilter'
    has_many :post_incident_report_custom_filters, class_name: 'Helpdesk::Filters::CustomPostIncidentReportFilter'
    # Journey Request filters
    # Used by BOTH old (/requests/filters) and new (/requests/v2/filters) endpoints
    # ListView framework added accessible_to_user scope to CustomJourneyRequestFilter for compatibility
    has_many :custom_journey_request_filters,
      class_name: 'Journeys::Filters::CustomJourneyRequestFilter',
      dependent: :destroy,
      inverse_of: :account

    has_many :journey_request_activities,
             class_name: 'JourneyRequestActivity',
             dependent: :destroy,
             inverse_of: :account

    # ListView Framework: Journey Request Activity filters
    has_many :custom_journey_request_activity_filters,
      -> { where(model_class_name: 'Journeys::JourneyRequestActivity') },
      class_name: 'ListView::Models::BaseFilter',
      dependent: :destroy,
      inverse_of: :account
  end

  def cmdb_requests
    if ::Account.current.itam_powered_from_device42?
      device42_cmdb_requests
    else
      super
    end
  end
  end
end

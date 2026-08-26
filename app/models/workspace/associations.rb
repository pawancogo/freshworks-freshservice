# frozen_string_literal: true
class Workspace 
  module Associations
     extend ActiveSupport::Concern
  included do
    has_many :workspace_privileges, class_name: 'WorkspacePrivilege', dependent: :destroy, inverse_of: :workspace, primary_key: :display_id
    has_many :leader_workspace_privileges, -> { where(leader: true) }, class_name: 'WorkspacePrivilege', inverse_of: :workspace, primary_key: :display_id
    has_many :leaders, -> { users }, class_name: 'User', through: :leader_workspace_privileges, source: :user
    has_many :managers, -> { users }, class_name: 'User', through: :leader_workspace_privileges, source: :user
    has_many :users, -> { users },  through: :workspace_privileges
    has_many :agents, -> { where(users: {helpdesk_agent: true, deleted: false}) }, through: :users
    has_many :all_users, -> { where(user_role: [nil, 1]) }, class_name: 'User', through: :workspace_privileges, source: :user
    has_many :all_agents, class_name: 'Agent', through: :all_users, source: :agent
    has_one :workspace_logo, -> { where(description:'workspace_logo') }, as: :attachable, class_name: 'Helpdesk::Attachment', dependent: :destroy, inverse_of: :attachable
    has_many :groups, class_name: 'Group', inverse_of: :workspace, primary_key: :display_id

    has_many :ticket_field_mappings, class_name: 'Helpdesk::TicketFieldWsMapping', primary_key: :display_id, dependent: :delete_all

    has_many :cmdb_applications, class_name: "Cmdb::Application", primary_key: :display_id, inverse_of: :workspace

    has_many :itil_field_mappings, class_name: 'Itil::CustomFormFieldWsMapping', primary_key: :display_id, dependent: :delete_all

    has_many :change_templates, -> { where(template_type: ::Itil::FormTemplate::PARENT_TEMPLATES[:change]) }, class_name: 'Itil::FormTemplate', primary_key: :display_id
    has_many :ticket_templates, -> { where(template_type: ::Itil::FormTemplate::PARENT_TEMPLATES[:ticket]) }, class_name: "Itil::FormTemplate", primary_key: :display_id

    has_many :solution_categories, class_name: 'Solution::Category', inverse_of: :workspace, foreign_key: :workspace_id, primary_key: :display_id
    has_many :solution_folders, class_name: 'Solution::Folder', inverse_of: :workspace, foreign_key: :workspace_id, primary_key: :display_id
    has_many :solution_articles, class_name: 'Solution::Article', inverse_of: :workspace, foreign_key: :workspace_id, primary_key: :display_id
    has_many :announcements, class_name: 'Itil::Announcement', dependent: :destroy, primary_key: :display_id, inverse_of: :workspace
    has_many :itil_item_access_mappings, class_name: 'Itil::ItemAccessMapping', foreign_key: :accessible_id, primary_key: :display_id, inverse_of: :visible_workspace
    has_many :purchase_orders, class_name: "Pom::PurchaseOrder", inverse_of: :workspace

    has_many :itil_changes, class_name: 'Itil::Change', primary_key: :display_id, inverse_of: :workspace
    has_many :releases, class_name: 'Itil::Release', primary_key: :display_id, inverse_of: :workspace
    has_many :problems, class_name: 'Itil::Problem', primary_key: :display_id, inverse_of: :workspace
    has_many :itil_tasks, class_name: 'Itil::ItTask', primary_key: :display_id, inverse_of: :workspace

    has_many :tickets, class_name: 'Helpdesk::Ticket', primary_key: :display_id, inverse_of: :workspace
    has_many :schema_less_tickets, class_name: 'Helpdesk::SchemaLessTicket', through: :tickets
    has_many :flexifield_def_entries, class_name: 'FlexifieldDefEntry', primary_key: :display_id, inverse_of: :workspace

    has_many :cmdb_contracts, class_name: 'Cmdb::Contract', primary_key: :display_id, inverse_of: :workspace
    has_many :communications, class_name: 'Communication::CommunicationMessage', primary_key: :display_id, inverse_of: :workspace, dependent: :destroy
    has_many :communication_channels, class_name: 'Communication::CommunicationChannel', primary_key: :display_id, inverse_of: :workspace, dependent: :destroy

    # admin module associations
    has_many :groups, -> { groups }, primary_key: :display_id, foreign_key: :workspace_id
    has_many :agent_groups, class_name: 'AgentGroup', primary_key: :display_id, inverse_of: :workspace
    has_many :requester_groups, class_name: 'Itil::RequesterGroup', primary_key: :display_id, inverse_of: :workspace
    has_many :cmdb_locations, class_name: 'Cmdb::Location', primary_key: :display_id
    has_many :departments, class_name: 'Itil::Department', primary_key: :display_id

    has_many :business_calendar, -> (current_ws) { unscope_workspace(current_ws, deleted: false)}, class_name: 'BusinessCalendar'
    has_many :ws_business_calendars, -> { where(deleted: false)}, class_name: 'BusinessCalendar', primary_key: :display_id
    has_many :all_business_calendars, -> (current_ws) { unscope_workspace(current_ws)}, class_name: 'BusinessCalendar'
    has_many :business_calendar_policies, -> (current_ws) { unscope_workspace(current_ws) }, inverse_of: :workspace
    has_many :ws_business_calendar_policies, class_name: 'BusinessCalendarPolicy', primary_key: :display_id, inverse_of: :workspace, dependent: :destroy

    has_many :sla_policies, -> (current_ws) { unscope_workspace(current_ws, deleted: false, policy_type: ::BaseLevelAgreement::POLICY_TYPE_SLA) }, class_name: 'Helpdesk::SlaPolicy', inverse_of: :workspace
    has_many :ws_sla_policies, -> { where(deleted: false, policy_type: ::BaseLevelAgreement::POLICY_TYPE_SLA) }, class_name: 'Helpdesk::SlaPolicy', primary_key: :display_id, inverse_of: :workspace
    has_one :default_sla, -> (current_ws) { unscope_workspace(current_ws, deleted: false, is_default: true, policy_type: ::BaseLevelAgreement::POLICY_TYPE_SLA) }, class_name: 'Helpdesk::SlaPolicy', primary_key: :display_id # this is used in execution, this will return the default SLA from the account.

    has_many :stateflows, class_name: "StateMachine::StateFlow", primary_key: :display_id, foreign_key: :workspace_id
    has_many :all_stateflows, -> { where.not(status: ::StateMachine::StateFlow::STATES[:archive]) }, class_name: 'StateMachine::StateFlow', primary_key: :display_id, foreign_key: :workspace_id

    has_many :all_workflows, -> (current_ws) { unscope_workspace(current_ws).where.not(status: Workflow::STATES[:archive]).order("position ASC") }, class_name: "Workflow::WfBase"
    # rubocop:disable all
    has_many :all_event_workflows, -> (current_ws) { unscope_workspace(current_ws).where.not(status: Workflow::STATES[:archive]).where(workflow_type: [::Workflow::TYPES[:event_based], ::Workflow::TYPES[:scheduled]]).order('position ASC') }, class_name: 'Workflow::WfBase'
    has_many :all_subflows, -> (current_ws) { unscope_workspace(current_ws).where.not(status: ::Workflow::STATES[:archive]).where(workflow_type: Workflow::TYPES[:subflow]).order('position ASC') }, class_name: 'Workflow::WfBase'
    # rubocop:enable all
    has_many :workflows, -> (current_ws) { unscope_workspace(current_ws)}, class_name: "Workflow::WfBase"
    has_many :ws_workflows, class_name: "Workflow::WfBase", primary_key: :display_id
    has_many :ws_all_workflows, -> { where.not(status: ::Workflow::STATES[:archive]).order("position ASC") }, class_name: "Workflow::WfBase", primary_key: :display_id

    has_many :itil_credentials, -> (current_ws) { unscope_workspace(current_ws).order("created_at asc") }, class_name: 'Itil::Credentials'
    has_many :ws_itil_credentials, -> { order("created_at asc") }, class_name: 'Itil::Credentials', primary_key: :display_id

    has_many :catalog_items, class_name: 'Catalog::Item', primary_key: :display_id, inverse_of: :workspace
    has_many :catalog_categories, -> { order(:position) }, class_name: 'Catalog::Category', primary_key: :display_id, inverse_of: :workspace
    has_many :global_catalog_categories, class_name: 'Catalog::Category', primary_key: :display_id, inverse_of: :workspace
    has_many :catalog_categories_ordered_by_name, -> { order(Arel.sql('catalog_categories.name COLLATE utf8mb4_general_ci')) }, class_name: 'Catalog::Category', primary_key: :display_id, inverse_of: :workspace
    has_many :catalog_category_hierarchies, class_name: 'Catalog::CategoryHierarchy', primary_key: :display_id, inverse_of: :workspace
    has_many :document_templates, class_name: 'DocumentTemplate', primary_key: :display_id, inverse_of: :workspace

    has_many :business_rules, -> (current_ws) { unscope_workspace(current_ws)}, class_name: 'BusinessRule'
    has_many :ws_business_rules, class_name: 'BusinessRule', primary_key: :display_id
    has_many :email_notifications, class_name: "Itil::EmailNotification", primary_key: :display_id
    has_many :sw_email_notifications, -> (current_ws) { unscope_workspace(current_ws).order("created_at asc") }, class_name: "Itil::EmailNotification"
    has_many :schedules, class_name: "Itil::Schedule", primary_key: :display_id, foreign_key: :workspace_id
    has_one :priority_matrix, class_name: "PriorityMatrix", primary_key: :display_id, foreign_key: :workspace_id
    has_many :config_items, class_name: 'Cmdb::ConfigItem', primary_key: :display_id, inverse_of: :workspace

    has_many :surveys, -> (current_ws) { unscope_workspace(current_ws)}, class_name: "Survey"
    has_many :ws_surveys, class_name: "Survey", primary_key: :display_id

    has_many :supervisor_rules,  -> (current_ws) { unscope_workspace(current_ws, rule_type: ::Va::Config::SUPERVISOR_RULE, active: true).order(:position) }, class_name: 'VaRule'
    has_many :all_supervisor_rules, -> (current_ws) { unscope_workspace(current_ws, rule_type: ::Va::Config::SUPERVISOR_RULE).order(:position) }, class_name: 'VaRule'
    has_many :ws_supervisor_rules, -> { where(rule_type: ::Va::Config::SUPERVISOR_RULE).order(:position) }, class_name: 'VaRule', primary_key: :display_id
    has_many :change_windows, class_name: 'Itil::ChangeWindow', primary_key: :display_id
    has_many :business_objects, -> (current_ws) { unscope_workspace(current_ws) }, class_name: 'Itil::BusinessObject', primary_key: :display_id, inverse_of: :workspace
    has_many :ws_business_objects, class_name: 'Itil::BusinessObject', primary_key: :display_id, inverse_of: :workspace

    has_many :all_email_configs, -> { order(:name) }, class_name: 'EmailConfig', primary_key: :display_id, foreign_key: :workspace_id
    has_many :email_configs, -> { where(active: true) }, class_name: 'EmailConfig', primary_key: :display_id, foreign_key: :workspace_id
    has_many :global_email_configs, -> { where(department_id: nil).order("primary_role desc") }, class_name: 'EmailConfig', primary_key: :display_id, foreign_key: :workspace_id
    has_one  :primary_email_config, -> { where(primary_role: true, department_id: nil) }, class_name: 'EmailConfig', primary_key: :display_id, foreign_key: :workspace_id

    has_many :ola_policies, -> (current_ws) { unscope_workspace(current_ws, deleted: false, policy_type: ::BaseLevelAgreement::POLICY_TYPE_OLA) }, class_name: 'Helpdesk::OlaPolicy', inverse_of: :workspace
    has_many :ws_ola_policies, -> { where(deleted: false, policy_type: ::BaseLevelAgreement::POLICY_TYPE_OLA) }, class_name: 'Helpdesk::OlaPolicy', primary_key: :display_id, inverse_of: :workspace
    has_many :default_olas, -> (current_ws) { unscope_workspace(current_ws, deleted: false, is_default: true, policy_type: ::BaseLevelAgreement::POLICY_TYPE_OLA) }, class_name: 'Helpdesk::OlaPolicy', primary_key: :display_id, inverse_of: :workspace

    has_many :scn_automations, -> { where(rule_type: ::Va::Config::SCENARIO_AUTOMATION) }, class_name: 'ScenarioAutomation', primary_key: :display_id, foreign_key: :workspace_id
    has_many :all_scn_automations, -> { where(rule_type: ::Va::Config::SCENARIO_AUTOMATION).order(:position) },   class_name: 'VaRule', primary_key: :display_id, foreign_key: :workspace_id
    has_many :canned_response_folders, -> { order('folder_type , name') }, class_name: 'Admin::CannedResponses::Folder', primary_key: :display_id, foreign_key: :workspace_id, inverse_of: :workspace
    has_many :canned_responses, -> { order(:title) }, class_name: 'Admin::CannedResponses::Response', primary_key: :display_id, foreign_key: :workspace_id, inverse_of: :workspace

    has_many :tag_uses, -> (current_ws) { unscope_workspace(current_ws)}, class_name: 'Helpdesk::TagUse', inverse_of: :workspace
    has_many :tags, -> { distinct }, class_name: 'Helpdesk::Tag', through: :tag_uses # need to check performance for this - Mohana
    has_many :ws_tag_uses, class_name: 'Helpdesk::TagUse', primary_key: :display_id, inverse_of: :workspace
    has_many :ws_tags, -> { distinct }, class_name: 'Helpdesk::Tag', through: :ws_tag_uses, source: :tags
    has_many :technicians, -> { where(helpdesk_agent: true, deleted: false).order('name desc') } , class_name: 'User', through: :workspace_privileges, source: :user

    has_many :quests, -> { where(active: true).order('quests.id desc') }, class_name: 'Quest', primary_key: :display_id, inverse_of: :workspace
    has_many :all_quests, -> { order('quests.id desc') }, class_name: 'Quest', primary_key: :display_id, inverse_of: :workspace

    has_many :scoreboard_ratings, class_name: 'ScoreboardRating', primary_key: :display_id, inverse_of: :workspace
    has_many :scoreboard_levels, class_name: 'ScoreboardLevel', primary_key: :display_id, inverse_of: :workspace
    has_many :support_scores, class_name: 'SupportScore', primary_key: :display_id, inverse_of: :workspace
    has_many :achieved_quests, through: :all_quests
    has_many :config_sets, class_name: 'InstanceManagement::ConfigSet', primary_key: :display_id, inverse_of: :workspace
    has_many :configurations, class_name: 'InstanceManagement::InstanceConfiguration', inverse_of: :workspace, primary_key: :api_name, foreign_key: :workspace_api_name
    has_many :all_configurations, -> (current_ws) { unscope_workspace_using_api_name(current_ws) }, class_name: 'InstanceManagement::InstanceConfiguration', inverse_of: :workspace, primary_key: :api_name, foreign_key: :workspace_api_name
    has_many :post_incident_reports, class_name: 'Helpdesk::PostIncidentReport', inverse_of: :workspace, primary_key: :display_id
    has_many :post_incident_report_templates, class_name: 'Helpdesk::PostIncidentReportTemplate', inverse_of: :workspace, primary_key: :display_id
    has_many :webhooks, class_name: 'ItilWebhook::Webhook', primary_key: :display_id, inverse_of: :workspace
    has_many :language_mappings, class_name: 'MultiLingual::LanguageMapping', primary_key: :display_id, inverse_of: :workspace
    has_many :translations, class_name: 'MultiLingual::TranslatedFieldData', primary_key: :display_id, inverse_of: :workspace
    has_many :survey_triggers, class_name: 'Csat::SurveyTrigger', primary_key: :display_id, inverse_of: :workspace
    has_one :workspace_strategy, class_name: 'WorkspaceStrategy', primary_key: :display_id, dependent: :destroy, inverse_of: :workspace
    accepts_nested_attributes_for :workspace_strategy, update_only: true
    has_many :workspace_shared_settings, class_name: 'WorkspaceSharedSetting', primary_key: :display_id, inverse_of: :workspace
    # Portal settings association - supports multiple portals (ITSM) or single portal (MSP enforced via validations)
    has_many :portal_settings, -> { where(setting_type_id: ::WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]) }, class_name: 'WorkspaceSharedSetting', primary_key: :display_id, foreign_key: :workspace_id, inverse_of: :workspace
    has_many :workspace_users, class_name: 'WorkspaceUser', dependent: :destroy, primary_key: :display_id
    has_many :assignment_policies, class_name: 'IntelligentAssignment::Policy', inverse_of: :workspace, primary_key: :display_id
    has_many :change_risk_policies, class_name: 'Policy::Change::RiskPolicy', inverse_of: :workspace, primary_key: :display_id
    has_many :ticket_xla_policies, class_name: 'Policy::Ticket::XlaPolicy', inverse_of: :workspace, primary_key: :display_id
    has_many :associated_users, through: :workspace_users, source: :user
    has_one :service_catalog_reference_form, -> { where(module_id: ::FormService::Constants::FORM_MODULES[:service_catalog_reference_form]) }, class_name: 'ServiceCatalog::ReferenceForm', primary_key: :display_id, foreign_key: :workspace_id, inverse_of: :workspace
    has_many :helpdesk_permissible_domains, primary_key: :display_id, dependent: :destroy
    accepts_nested_attributes_for :helpdesk_permissible_domains, allow_destroy: true
    belongs_to :creator, class_name: 'User', foreign_key: :created_by, inverse_of: false
    has_one :esign_settings_config, -> { where(config_type: ::Config::TYPES[:esign_settings]) }, class_name: '::Config', primary_key: :display_id, foreign_key: :workspace_id, inverse_of: :workspace
    has_many :approval_module_mappings, as: :actionable, class_name: 'ApprovalModuleMapping', dependent: :destroy
    has_many :skillsets, class_name: 'SkillCore::Skillset', inverse_of: :workspace, primary_key: :display_id
    has_many :workspace_entities, class_name: 'Entity::WorkspaceEntity', primary_key: :display_id, inverse_of: :workspace, dependent: :destroy
    accepts_nested_attributes_for :approval_module_mappings, allow_destroy: true

    has_one :workspace_problem_form,
            -> { where(module_id: ::FormService::Constants::FORM_MODULES[:local_workspace_problem_form]) },
            class_name: 'Itil::WorkspaceProblemForm',
            foreign_key: :workspace_id,
            primary_key: :display_id,
            inverse_of: :workspace,
            dependent: :destroy
    has_many :change_risk_profiles, -> { where(module_type: :change) }, class_name: '::RiskProfiles::RiskProfile', foreign_key: :workspace_id, primary_key: :display_id, inverse_of: :workspace
  end

  def ticket_sections
    ::Account.current.ticket_sections
  end

  # Overridden association getter to ensure the backward compatibility
  # ESM account will have email_notifications at workspace level
  # MSP account will have email_notifications at global level by default, it can be overridden at workspace level
  def email_notifications
    ::WorkspaceStrategies::Helpers::EmailNotification.fetch('email_notifications', self, super)
  end

    # rubocop:disable Layout/IndentationConsistency, Cop/CopDisableFinder
    # Workspace shared settings use integers for the polymorphic column setting_type. Hence rails doesn't support has_many :through association
    # Hence we are fetching portals using below method
    def portal
      workspace_shared_settings.where(setting_type_id: ::WorkspaceSharedSetting::SETTING_MODEL_MAP[::Portal]).first&.setting
    end

    # Returns all portals associated with this workspace
    def portals
      workspace_shared_settings
        .where(setting_type_id: ::WorkspaceSharedSetting::SETTING_MODEL_MAP[::Portal])
        .filter_map(&:setting)
    end

    # Returns portal IDs for this workspace, including portals mapped to all workspaces
    # This includes:
    # 1. Portals directly associated with this workspace
    # 2. Portals mapped to "all workspaces" (GLOBAL_WORKSPACE_DISPLAY_ID)
    # Results are memoized to avoid duplicate queries within the same request
    def portal_ids_with_global_mapping
      @portal_ids_with_global_mapping ||= begin
        ::WorkspaceSharedSetting
          .where(setting_type_id: ::WorkspaceSharedSetting::SETTING_MODEL_MAP[::Portal])
          .where(workspace_id: [display_id, Workspace::GLOBAL_WORKSPACE_DISPLAY_ID])
          .pluck(:setting_id)
          .uniq
      end
    end

    # Backward compatibility method for portal_setting (singular)
    # Returns the first portal setting. For MSP, this should be the only one (enforced via validations)
    def portal_setting
      portal_settings.first
    end

    # Backward compatibility method for create_portal_setting
    # Creates a new portal setting. For MSP, ensure only one exists via validations
    def create_portal_setting(attributes = {})
      portal_settings.create(attributes)
    end
    # rubocop:enable Layout/IndentationConsistency, Cop/CopDisableFinder
  end
end

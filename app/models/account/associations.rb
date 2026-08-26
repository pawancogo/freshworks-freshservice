class Account
  module Associations
     extend ActiveSupport::Concern

  include Dashboard::AccountAssociation

  included do
    has_many :tickets, class_name: 'Helpdesk::Ticket'
    has_many :ticket_bodies, class_name: 'Helpdesk::TicketBody'
    has_many :notes, class_name: 'Helpdesk::Note'
    has_many :note_bodies, class_name: 'Helpdesk::NoteBody'
    has_many :activities, class_name: 'Helpdesk::Activity'
    has_many :assignment_histories, class_name: 'Cmdb::AssetAssignmentHistory'
    has_many :flexifields
    has_many :ticket_states, class_name: 'Helpdesk::TicketState'
    has_many :schema_less_tickets, class_name: 'Helpdesk::SchemaLessTicket'
    has_many :schema_less_notes, class_name: 'Helpdesk::SchemaLessNote'
    has_many :archived_tickets, class_name: 'Helpdesk::ArchivedDB::Ticket'

    has_many :all_email_configs, -> { order(:name) }, class_name: 'EmailConfig'
    has_many :email_configs, -> { where(active: true) }
    has_many :dkim_configs, dependent: :destroy, class_name: 'Admin::DkimConfig'
    has_many :global_email_configs, -> { where(department_id: nil).order(primary_role: :desc) }, class_name: 'EmailConfig'
    has_one  :primary_email_config, -> { where(primary_role: true, department_id: nil) }, class_name: 'EmailConfig'
    has_one  :ws_email_config, -> { where(primary_role: true, department_id: nil, workspace_id: ::Workspace.current.try(:display_id)) }, class_name: 'EmailConfig', inverse_of: :account
    has_many :imap_mailboxes
    has_many :smtp_mailboxes
    has_many :roles, -> { order(default: :desc, id: :asc) }
    has_many :admin_roles, -> { where(role_type: ::Role::ROLE_TYPES[:admin]) }, class_name: 'Role', inverse_of: :account
    has_many :portals, dependent: :destroy
    has_many :portal_versions, dependent: :destroy, class_name: 'Portal::Version'
    has_one :main_portal, -> { where(main_portal: true) }, :class_name => 'Portal'
    has_one :chatbot_setting, class_name: 'ChatbotSetting', dependent: :destroy
    delegate :language, to: :main_portal_from_cache

    has_one :account_additional_settings, class_name: 'AccountAdditionalSettings'

    has_many :whitelisted_ips
    has_one :contact_password_policy, -> { where(user_type: ::PasswordPolicy::USER_TYPE[:contact]) }, 
      class_name: 'PasswordPolicy', dependent: :destroy
    has_one :agent_password_policy, -> { where(user_type: ::PasswordPolicy::USER_TYPE[:agent]) }, 
      class_name: 'PasswordPolicy', dependent: :destroy
    has_many :dynamic_notification_templates
    has_many :google_accounts, class_name: 'Integrations::GoogleAccount'

    accepts_nested_attributes_for :primary_email_config
    accepts_nested_attributes_for :main_portal
    accepts_nested_attributes_for :account_additional_settings
    accepts_nested_attributes_for :whitelisted_ips
    accepts_nested_attributes_for :contact_password_policy
    accepts_nested_attributes_for :agent_password_policy

    has_many :survey_results
    has_many :survey_remarks

    has_one  :subscription_plan, through: :subscription

    has_one :conversion_metric

    accepts_nested_attributes_for :conversion_metric

    has_many :features
    has_many :flexi_field_defs, class_name: 'FlexifieldDef'
    has_one :ticket_field_def, ->(object) {
      ticket_field_def(object)
    }, class_name: 'FlexifieldDef'

    has_one :contact_form
    has_many :contact_fields, -> { (!::Account.current.old_sandbox?) ? where(user_field_group: ::Account.current.user_field_groups_from_cache.select { |group| group.all_admins? }) : all }, class_name: 'ContactField', inverse_of: :account
    has_many :all_contact_fields, class_name: 'ContactField', inverse_of: :account
    has_many :flexifield_def_entries
    has_many :user_field_groups, -> { where(form_id: ::Account.current.contact_form.id) }, inverse_of: :account

    has_many :data_exports

    has_one :account_additional_settings

    has_one :account_configuration, autosave: true

    delegate :contact_info, :admin_first_name, :admin_last_name, :admin_email, :admin_phone,
      :notification_emails, :invoice_emails, to: "account_configuration"
    has_one :logo, -> { where(description: 'logo') }, 
      as: :attachable, class_name: 'Helpdesk::Attachment'

    has_one :fav_icon, -> { where(description: 'fav_icon') }, 
      as: :attachable, class_name: 'Helpdesk::Attachment'

    # Tell authlogic that we'll be scoping users by account
    # authenticates_many is dropped by authlogic
    def user_sessions
      @user_sessions ||= ::UserSessionProxy.new(self)
    end

    has_many :attachments, class_name: 'Helpdesk::Attachment'

    has_many :cloud_files, class_name: 'Helpdesk::CloudFile'

    has_many :users, -> { users }, class_name: 'User'

    has_many :authorizations, class_name: '::Authorization'
    has_many :all_users, -> { where(user_role: [nil, ::User::USER_TYPE_CODE[:system_user]]) }, class_name: 'User', inverse_of: :account
    has_many :all_users_including_guest, class_name: 'User', inverse_of: :account
    has_many :guest_users, -> { where(deleted: false, user_role: ::User::USER_TYPE_CODE[:guest_user]) }, class_name: 'User', inverse_of: :account
    has_many :associated_users, class_name: 'User'
    has_many :user_emails, class_name: 'UserEmail'

    has_many :technicians, -> { where(helpdesk_agent: true, deleted: false).order(name: :desc) }, 
      class_name: "User"

    has_one :subscription
    # trial subscriptions
    has_many :trial_subscriptions, class_name: 'ExplorePlan::TrialSubscription'
    has_many :subscription_trials, class_name: 'SubscriptionTrial'
    has_many :subscription_payments
    has_many :solution_categories, -> { order("solution_categories.position") },
      class_name: 'Solution::Category', inverse_of: :account
    has_many :solution_articles, class_name: 'Solution::Article'
    has_many :solution_article_templates, class_name: 'Solution::ArticleTemplate'
    has_many :solution_article_versions, class_name: 'Solution::ArticleVersion'

    has_many :installed_applications, class_name: 'Integrations::InstalledApplication'
    has_many :user_credentials, class_name: 'Integrations::UserCredential'
    has_many :contacts, -> { where(helpdesk_agent: false, deleted: false, user_role: nil) }, class_name: 'User'
    # since agents association is through users, user has specific order by,type so no need to specify the order here.
    has_many :agents, -> { where(users: {helpdesk_agent: true, deleted: false}) },
      through: :users
    has_many :full_time_agents, -> { where(occasional: false, license_type: ::Agent.license_types['it_agent'], agent_type: ::Agent.agent_types[:default], users: { helpdesk_agent: true, deleted: false }) }, through: :users, source: :agent
    has_many :full_time_fs_support_agents, -> { where(occasional: false, license_type: ::Agent.license_types['it_agent'], agent_type: ::Agent.agent_types[:fs_support], users: { helpdesk_agent: true, deleted: false }) }, through: :users, source: :agent
    has_many :occasional_agents, -> { where(occasional: true, license_type: ::Agent.license_types['it_agent'], users: { helpdesk_agent: true, deleted: false }) }, through: :users, source: :agent
    has_many :full_time_business_agents, -> { where(occasional: false, license_type: ::Agent.license_types['business_agent'], users: { helpdesk_agent: true, deleted: false }) }, through: :users, source: :agent
    # all_contacts, all_agents are used by agents/requester index action and order by, type will be based on user input
    # so we cannot force the order here.
    has_many :all_contacts, -> { where(helpdesk_agent: false, user_role: [nil, ::User::USER_TYPE_CODE[:guest_user]]) }, class_name: 'User', inverse_of: :account
    has_many :all_agents, class_name: 'Agent', through: :all_users, source: :agent
    has_many :sla_policies, class_name: 'Helpdesk::SlaPolicy', dependent: nil, inverse_of: :account
    has_many :ola_policies, class_name: 'Helpdesk::OlaPolicy', dependent: nil, inverse_of: :account
    has_many :default_slas, -> { where(is_default: true, policy_type: ::BaseLevelAgreement::POLICY_TYPE_SLA) }, class_name: 'Helpdesk::SlaPolicy', inverse_of: :account
    has_many :default_olas, -> { where(is_default: true, policy_type: ::BaseLevelAgreement::POLICY_TYPE_OLA) }, class_name: 'Helpdesk::OlaPolicy', dependent: nil, inverse_of: :account
    has_many :google_contacts, class_name: 'GoogleContact'

    #Scoping restriction for other models starts here
    has_many :account_va_rules, class_name: 'VaRule'

    has_many :va_rules, -> { where(rule_type: ::Va::Config::BUSINESS_RULE, active: true).order(:position) }, 
      class_name: 'VaRule'
    has_many :all_va_rules, -> { where(rule_type: ::Va::Config::BUSINESS_RULE).order(:position) }, 
      class_name: 'VaRule'

    has_many :supervisor_rules, -> { where(rule_type: ::Va::Config::SUPERVISOR_RULE, active: true).order(:position) }, 
      class_name: 'VaRule'
    has_many :all_supervisor_rules, -> { where(rule_type: ::Va::Config::SUPERVISOR_RULE).order(:position) }, 
      class_name: 'VaRule'

    has_many :observer_rules, -> { observer_rules }, class_name: 'VaRule'
    has_many :all_observer_rules, -> { where(rule_type: ::Va::Config::OBSERVER_RULE).order(:position) }, 
      class_name: 'VaRule'

    has_many :api_webhook_rules, -> { api_webhook_rules }, class_name: 'VaRule'

    has_many :scn_automations, -> { where(rule_type: ::Va::Config::SCENARIO_AUTOMATION) }, 
      class_name: 'ScenarioAutomation'

    has_many :all_scn_automations, -> { where(rule_type: ::Va::Config::SCENARIO_AUTOMATION).order(:position) }, 
      class_name: 'VaRule'
     
    has_many :email_notifications
    has_many :groups, -> { groups }
    has_many :agent_groups, -> { exclude_archived_ws }, inverse_of: :account
    
    has_many :business_calendar, -> { where(deleted: false) }
    has_one :default_business_calendar, -> { where(deleted: false, is_default: true) }, class_name: 'BusinessCalendar', dependent: nil, inverse_of: :account
    has_many :all_business_calendars, class_name: 'BusinessCalendar'
    has_many :business_calendar_policies, dependent: :destroy, inverse_of: :account

    has_many :posts
    has_many :monitorships
    has_many :votes

    has_many :folders, class_name: 'Solution::Folder', through: :solution_categories
    has_many :public_folders, through: :solution_categories
    has_many :published_primary_articles, -> { where([" solution_folders.visibility = ? ",
      ::Solution::Folder::VISIBILITY_KEYS_BY_TOKEN[:anyone]]) }, through: :public_folders
    
    # added below mapping for multiform phase1 only
    has_many :ticket_fields_with_nested_fields, class_name: 'Helpdesk::TicketField'

    has_many :ticket_statuses, -> { ticket_statuses }, class_name: 'Helpdesk::TicketStatus'
    has_many :ticket_sources, -> { ticket_sources }, class_name: 'Helpdesk::TicketSource'

    has_many :canned_response_folders, -> { order('folder_type , name') }, class_name: 'Admin::CannedResponses::Folder'

    has_many :canned_responses, -> do
      ws_ids = ::Account.current.workspaces_from_cache.pluck(:display_id)
      ws_ids.present? ? where(workspace_id: ws_ids).order(:title) : order(:title)
      end, class_name: 'Admin::CannedResponses::Response', inverse_of: :account

    has_many :workspace_accesses, class_name: 'WorkspaceAccesses'

    has_many :accesses, class_name: 'Helpdesk::Access'

    has_many :group_accesses, class_name: 'Helpdesk::GroupAccess'

    has_many :requester_accesses, class_name: 'Itil::RequesterAccess'

    has_many :user_accesses , class_name: 'Admin::UserAccess'

    has_many :ticket_filters , class_name: 'Helpdesk::Filters::CustomTicketFilter'

    has_many :workspace_filters , class_name: 'CustomWorkspaceFilter'

    # Add newly introduced board types in where condition.
    has_many :boards, -> { where(type: ['Board::TicketBoard']) }, class_name: 'Wf::Filter'

    has_many :ticket_boards, -> { where(type: ['Board::TicketBoard']) }, class_name: 'Wf::Filter'

    has_one :survey
    has_many :surveys, dependent: :destroy
    has_many :survey_handles, through: :survey

    has_many :scoreboard_ratings
    has_many :scoreboard_levels

    has_many :quests, -> { where(active: true).order('quests.id desc') }, class_name: 'Quest'
    has_many :all_quests, -> { order('quests.id desc') }, class_name: 'Quest'

    has_one :day_pass_config
    has_many :day_pass_usages
    has_many :day_pass_purchases, -> { order("created_at desc") }

    delegate :addons, :currency_name, :billing, to: :subscription

    has_one :zendesk_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:zendesk]) }, 
      class_name: 'Admin::DataImport'

    has_one :users_import, -> { where(["source = ? or source = ?", ::Admin::DataImport::IMPORT_TYPE[:agent], 
      ::Admin::DataImport::IMPORT_TYPE[:contact]]) }, class_name: 'Admin::DataImport'

    has_many :business_object_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:business_object]) }, class_name: 'Admin::DataImport'

    has_one :workspace_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:workspaces]) }, class_name: 'Admin::DataImport', inverse_of: :account
    has_one :location_import, -> { where(source: ::Admin::DataImport::IMPORT_TYPE[:locations]) }, class_name: 'Admin::DataImport', inverse_of: :account

    has_many :tags, class_name: 'Helpdesk::Tag'
    has_many :tag_uses, class_name: 'Helpdesk::TagUse'

    has_many :time_sheets, -> { where(['helpdesk_tickets.deleted =?', false]) }, class_name: 'Helpdesk::TimeSheet', 
      through: :tickets

    has_many :support_scores, class_name: 'SupportScore'

    has_one  :es_enabled_account, class_name: 'EsEnabledAccount', dependent: :destroy

    delegate :bcc_email, :ticket_id_delimiter, :email_cmds_delimeter, :pass_through_enabled, :api_limit, 
      :supported_languages, :flags, to: :account_additional_settings_from_cache

    has_many :subscription_events

    has_many :portal_templates, class_name: 'Portal::Template'
    has_many :portal_pages, class_name: 'Portal::Page'

    delegate :active_groups_in_account, to: :groups, allow_nil: true
    
    has_many :report_filters, class_name: 'Helpdesk::ReportFilter'

    has_many :outgoing_email_domain_categories

    has_many :outgoing_email_failures, class_name: 'OutgoingEmailFailure'

    has_one :freshworks_support, class_name: 'FreshworksSupport', dependent: :destroy

    has_many :sections, class_name: 'Helpdesk::Section', dependent: :destroy

    has_many :section_fields_with_field_values_mapping, -> {
      section_fields_with_field_values_mapping
    }, class_name: 'Helpdesk::SectionField'

    has_many :section_fields, class_name: 'Helpdesk::SectionField', dependent: :destroy

    has_many :helpdesk_permissible_domains
    accepts_nested_attributes_for :helpdesk_permissible_domains, allow_destroy: true

    has_one :collab_settings, class_name: 'Collab::Setting'  

    has_many :ticket_templates, -> { where(template_type: ::Itil::FormTemplate::PARENT_TEMPLATES[:ticket]) }, 
      class_name: "Itil::FormTemplate"

    has_many :change_templates, -> { where(template_type: ::Itil::FormTemplate::PARENT_TEMPLATES[:change]) }, 
      class_name: "Itil::FormTemplate"

    has_many :configs, dependent: :destroy
    has_many :business_rules, class_name: 'BusinessRule'

    has_many :all_deactivated_agents, -> { all_deactivated_agents },
      class_name: 'Agent', through: :all_users, source: :agent

    has_many :all_deactivated_contacts, -> { where( helpdesk_agent: false, deleted: true, string_uc04: nil).order(name: :asc, string_uc02: :asc) }, class_name: 'User'

    has_many :business_objects, class_name: 'Itil::BusinessObject'
    has_many :itil_credentials, -> { order("created_at asc") }, class_name: 'Itil::Credentials'

    has_many :workspaces, class_name: 'Workspace', dependent: :destroy
    has_many :itsm_workspaces, class_name: 'ItsmWorkspace', dependent: :destroy
    has_many :clients, class_name: 'Client', dependent: :destroy

    has_many :workspace_privileges, class_name: 'WorkspacePrivilege'
    has_many :work_schedules
    has_one :default_work_schedule, -> { where(is_default: true) }, class_name: 'WorkSchedule', dependent: nil, inverse_of: :account

    accepts_nested_attributes_for :account_configuration

    has_many :approval_module_mappings, class_name: 'ApprovalModuleMapping'
    has_many :status_page_module_mappings, class_name: 'StatusPage::ModuleMapping'

    has_one :departments_import, -> { where(["source = ?", ::Admin::DataImport::IMPORT_TYPE[:departments]]) }, class_name: 'Admin::DataImport', inverse_of: :account
    has_many :servicebot_mappings, class_name: 'ServicebotMappings', dependent: :destroy, inverse_of: :account
    has_many :servicebot_threads, class_name: 'ServicebotThread', dependent: :destroy, inverse_of: :account
    has_many :ai_agents, class_name: 'AiAgent', dependent: :destroy, inverse_of: :account
    has_many :ai_agent_channel_mappings, class_name: 'AiAgentChannelMapping', dependent: :destroy, inverse_of: :account

    has_many :collabs, class_name: 'Itil::Collab', inverse_of: :account
    has_many :webhooks, class_name: 'ItilWebhook::Webhook', inverse_of: :account
    has_many :meetings, class_name: 'Itil::CollabMeeting', inverse_of: :account
    has_many :communications, class_name: 'Communication::CommunicationMessage', inverse_of: :account
    has_many :communication_channels, class_name: 'Communication::CommunicationChannel', inverse_of: :account
    has_many :workload_data, class_name: "ResourceCalendar"

    has_many :instance_configurations, class_name: 'InstanceManagement::InstanceConfiguration'
    has_many :instance_configuration_dependencies, class_name: 'InstanceManagement::InstanceConfigurationDependency'
    has_many :config_sets, class_name: 'InstanceManagement::ConfigSet'
    has_many :config_set_items, class_name: 'InstanceManagement::ConfigSetItem'
    has_one :cloned_instance, class_name: 'InstanceManagement::ClonedInstance', foreign_key: :cloned_account_id, inverse_of: false
    has_many :cloned_instances, class_name: 'InstanceManagement::ClonedInstance', foreign_key: :parent_account_id, inverse_of: false
    has_many :post_incident_reports, class_name: 'Helpdesk::PostIncidentReport', inverse_of: :account
    has_many :post_incident_report_templates, class_name: 'Helpdesk::PostIncidentReportTemplate', inverse_of: :account
    has_many :language_mappings, class_name: 'MultiLingual::LanguageMapping', inverse_of: :account
    has_many :translations, class_name: 'MultiLingual::TranslatedFieldData', inverse_of: :account
    has_many :survey_triggers, class_name: 'Csat::SurveyTrigger', inverse_of: :account
    has_many :addon_configurations, class_name: 'AddonConfiguration', inverse_of: :account
    has_many :partner_migrations, class_name: 'PartnerMigration', inverse_of: :account
    has_many :time_off_requests, class_name: 'TimeOff::Request', inverse_of: :account
    has_many :all_agents_excluding_fw_support, -> { where.not(agent_type: ::Agent.agent_types[:fs_support]) }, class_name: 'Agent', through: :all_users, source: :agent
    has_many :agents_excluding_fw_support, -> { where(users: { helpdesk_agent: true, deleted: false }).where.not(agent_type: ::Agent.agent_types[:fs_support]) }, through: :users, source: :agent
    has_many :assignment_policies, class_name: 'IntelligentAssignment::Policy', inverse_of: :account
    has_many :skillsets, class_name: 'SkillCore::Skillset', inverse_of: :account
    has_many :feedbacks, class_name: 'UserFeedback::Feedback', inverse_of: :account
    has_many :skills, class_name: 'SkillCore::Skill', inverse_of: :account
    has_many :ticket_mappings, class_name: 'TicketMappings', inverse_of: :account
    has_many :predecessor_tickets, through: :ticket_mappings, source: :predecessor_ticket
    has_many :successor_tickets, through: :ticket_mappings, source: :successor_ticket
    has_many :catalog_requested_item_additional_value_exts, class_name: 'Catalog::RequestedItemAdditionalValueExt'
    has_many :entities, class_name: '::Entity::Entity', inverse_of: :account
    has_many :risk_profiles, class_name: '::RiskProfiles::RiskProfile'
    has_many :change_risk_policies, class_name: 'Policy::Change::RiskPolicy', inverse_of: :account
    has_many :ticket_xla_policies, class_name: 'Policy::Ticket::XlaPolicy', inverse_of: :account
    end
  end
end

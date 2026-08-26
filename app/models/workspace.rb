# frozen_string_literal: true
class Workspace < ApplicationRecord
  include Cache::Memcache::Workspace
  include Cache::Memcache::Itil::Workspace
  include RedisDisplayId::Enabler
  include Workspace::ProcessSave
  include ::UtilityConcerns::CentralService
  include SecurityNotification
  include Users::Activator
  include WorkspaceHelper
  include DataVersion::Model
  include AccountFeatures
  include ::InstanceManagementConcerns::ApiNameGenerator
  include Cache::InstanceManagement::ConfigurationCacheStore
  include Asset::Cache::CiType
  include AccountSignup::SignupHelper
  include Search::Association::Index
  include ::ModelUtilitiesConcerns::OrderByConcern
  include Search::ElasticSearchIndex

  self.table_name = 'workspaces'
  self.primary_key = :id

  attr_accessor :seed_data, :selected_request_type, :seed_template_data, :cloned_workspace, :skip_workspace_created_email, :new_helpdesk_permissible_domains, :removed_helpdesk_permissible_domains, :domain_changes_hash, :highlight_name
  validates :name, :state, :template_type, presence: true
  validates :name, uniqueness: { scope: :account_id, case_sensitive: false, message: Proc.new { CustomTranslate.by_strategy('js_translations.workspace.validation.name_taken') }, code: :duplicate_value }
  validates :display_id, uniqueness: { scope: :account_id }
  validate :valid_primary_workspace?, if: :primary?
  validate :valid_workspace_template? # IT template_type is restricted in ESM Cloud to prevent unauthorized module access.
  validate_for_account :validate_portal_presence, mode: :itsm, if: -> { Account.current.esm_multiple_portals_itsm? && !global_workspace? && !new_record? }

  belongs_to_account
  serialize :preferences, Hash

  xss_sanitize only:[:name, :description], plain_sanitizer: [:name, :description]
  enable_redis_display_id key_proc: Proc.new { "#{$redis_namespace}:#{Redis::RedisKeys.key(:workspace_display_id, Account.current.id)}" }, column: :display_id
  handle_record_not_unique({ index: 'index_workspaces_on_account_and_name', message: { name: Proc.new { CustomTranslate.by_strategy('js_translations.workspace.validation.name_taken') } } }, { index: 'index_workspaces_on_account_id_and_display_id', message: { display_id: :taken } })
  populate_api_name api_name_generator: ->(instance) {
    template_category = :it if instance.it_like_template? && !instance.global_workspace?
    instance_api_name = instance.global_workspace? ? :global : api_name_formator(instance.name)
    [template_category, instance_api_name].compact.join(API_NAME_CONCATENATOR)
  }

  default_scope { order(primary:  :desc, created_at: :asc)  }
  scope :archived, -> { where(state: ARCHIVED_STATE) }
  scope :inactive, -> { where(state: INACTIVE_STATE) }

  scope :visible, -> { where('template_type != ? and state != ?', WORKSPACE_GLOBAL_TEMPLATE, ARCHIVED_STATE) }
  scope :default_visibility, -> { where('template_type != ? and state != ?', WORKSPACE_GLOBAL_TEMPLATE, ARCHIVED_STATE) }
  scope :visible_ws_except_global_and_primary, -> { where('template_type != ? and state != ? and workspaces.primary = ?', WORKSPACE_GLOBAL_TEMPLATE, ARCHIVED_STATE, false) }
  scope :visible_include_global, -> { where('state != ?', ARCHIVED_STATE) }
  scope :active_workspaces, -> { where(state: ACTIVE_STATE) }
  scope :draft_workspaces, -> { where(state:DRAFT_STATE) }
  scope :restricted, -> { where(restricted: true) }
  scope :permissible , lambda { |user| where(agent_permission(user)) }
  scope :all_workspaces, -> { where('state != ?', ARCHIVED_STATE) }
  scope :with_notification_types, ->(types) {
    joins(
      'LEFT JOIN email_notifications ' \
        'ON email_notifications.account_id = workspaces.account_id ' \
        'AND email_notifications.workspace_id = workspaces.display_id ' \
        "AND email_notifications.notification_type IN (#{types.join(',')})"
    ).distinct
  }

  strategic_scope :from_portal_workspaces
  scope :from_portal_workspaces_itsm, -> {
    return all unless Account.current.esm_multiple_portals_itsm? && !Account.current.msp_enabled?
    return all if Portal.current_or_main.all_workspaces_mapped?
    where(display_id: Portal.current_or_main.workspace_display_ids)
  }

  concerned_with :constants, :associations, :utils, :preferences, :freshid_methods

  include ::AccountFeatures

  include ::Workspace::Constants
  include ::Workspace::Associations
  include ::Workspace::Utils
  include ::Workspace::Utils
  include ::Workspace::Preferences
  include ::Workspace::FreshidMethods

  central_publishable central_target: :workspace, blueprint: WorkspaceBlueprint
  accepts_nested_attributes_for :workspace_logo

  before_save :store_domain_changes
  before_create :set_position
  before_update :update_name_on_archive, if: -> { changes.include?('state') && changes['state'][1] == WORKSPACE_STATE[:archived] && changes['state'][0] != WORKSPACE_STATE[:archived] }
  after_create :create_or_update_workspace_at_fid, if: -> { !Account.current.aloha_signup? && sync_ws_fid? }
  after_update :create_or_update_workspace_at_fid, if: :sync_ws_fid?
  after_update :archive_ws_data, if: -> { archived? && previous_changes.include?('state') && previous_changes['state'][1] == WORKSPACE_STATE[:archived] && previous_changes['state'][0] != WORKSPACE_STATE[:archived] }
  after_commit_for_account :associate_global_ws_to_portal, mode: :itsm, on: :create, if: :global_workspace?
  after_commit :sync_associated_records_to_central, on: [:create, :update]
  after_commit :clear_workspace_cache
  after_commit :update_onboarding_progress, on: :create, unless: -> { global_workspace? || default_workspace? }
  after_commit_for_account :seed_workspace_admin_role, on: :create, mode: :itsm, unless: -> { Account.current.new_signup? }
  after_commit_for_account :workspace_created_admin_notification, on: :create, mode: :itsm, unless: -> { Account.current.new_signup? }
  after_commit :update_ocs, on: [:update], if: -> { name_previously_changed? }
  after_create :make_current
  after_create :make_user_current, if: -> { Rails.env.test? }
  after_create :populate_workspace_primary_email, :set_workspace_mode, unless: :global_workspace?
  before_create_for_account :set_default_change_risk_threshold, mode: :itsm, if: -> { !Account.current.aloha_signup? && Account.current.itsm_change_risk_mgmt? && non_global_it_like_template? }
  after_create_for_account :populate_ws_inline_seed, mode: :itsm, unless: :global_workspace?
  after_create_for_account :populate_global_ws_inline_seed, mode: :itsm, if: -> { global_workspace? && Account.current.itsm_change_risk_mgmt? }
  after_create_for_account :populate_blank_ws_seed, unless: -> { global_workspace? || seed_template_data }, mode: :itsm
  after_create_for_account :associate_default_portal, mode: :itsm, if: -> { Account.current.esm_multiple_portals_itsm? && !global_workspace? && !primary? }
  after_create_for_account :seed_fixtures, unless: -> { global_workspace? || seed_template_data }, mode: :msp # this is equivalent of populate_blank_ws_seed for MSP

  # Skipping update_workspace_settings for msp as ticket and change field behaviour is not dependent on workspace size in MSP, Default behaviour will be seeded in  MSP
  after_commit_for_account :update_workspace_settings, on: %i(create update), unless: -> { Account.current.new_signup? || account.cloned_account? || cloned_workspace? }, mode: :itsm
  after_commit_for_account :handle_workspace_deactivation, on: :update, mode: :msp
  after_commit_for_account :populate_workspace_privilege, on: %i(create), if: -> { primary? }, mode: :itsm
  after_commit_for_account :enqueue_workspace_seed, on: :create, if: -> { !global_workspace? && seed_template_data && !cloned_workspace? }, mode: :itsm # bg data seeding.
  after_commit :delete_workspace_configurations, if: -> { previous_changes.include?(:state) && archived? }
  after_commit_for_account :delete_workspace_shared_settings, if: -> { Account.current.esm_multiple_portals_itsm? && previous_changes.include?(:state) && archived? }, mode: :itsm
  after_commit :clear_itam_agent_privileges_cache_for_workspace
  after_commit :handle_copilot_license, on: [:update], if: -> { Account.current.freddy_copilot_addon? && previous_changes.include?(:state) }
  after_commit_for_account :clear_etag, mode: :msp
  after_commit_for_account :clear_cache_for_users, mode: :msp
  after_destroy :delete_workspace_at_fid, if: :sync_ws_fid?

  after_commit :handle_workspace_im_configuration, on: %i(create update), if: -> {
    return false unless Account.current.instance_management_feature_enabled? && Account.current.im_detached_clone?
    return true if transaction_include_any_action?([:create])
    previous_changes.include?(:state) && archived?
  }
  # Enable Alert Management only if the plan is Pro or Enterprise and workspace is IT and Primary.
  after_commit :create_ams_workspace, on: :create, if: -> { !im_sandbox_account? && primary? && non_global_it_like_template? && premium_v3? }
  after_commit :decrease_workspace_addition_in_process_key, on: :create
  after_create_commit :update_esign_settings, if: -> { !global_workspace? }
  # Seed service catalog reference form when workspace is unarchived
  after_commit :seed_reference_form, if: -> { unarchived? && Account.current.features_included?(:service_catalog) }
  # Seed move tcpr privileges when the workspace switches to multi workspace mode
  after_commit :seed_move_tcpr_privileges, on: [:create], if: -> { Account.current.workspaces_from_cache.length == Workspace::MULTI_WORKSPACE_LENGTH }
  after_commit :clear_user_acl_for_account, on: :create
  after_commit :clear_user_acl_for_account, on: :update, if: :workspace_state_changed?
  # need to trigger the callbacks after workspace cache clear.
  after_commit :multi_workspace_migration, on: :create, unless: -> { global_workspace? || seed_template_data }
  include ::InstanceManagement::ConfigurationConcern

  alias_method :cloned_workspace?, :cloned_workspace
  alias_attribute :title, :name

  def update_esign_settings
    data = ::Config.esign_settings_config(self) || {}
    data[:esign_app_id] = DocTemplate::Constants::NATIVE_APP_ID
    data[:workspace] = self
    ::Config.esign_settings = data
  end

  def esign_app_id
    esign_settings_config.config[:esign_app_id]
  end

  def disable_survey_toggle
    Account.current.clear_agent_survey! if Account.current.workspaces.visible.count.eql?(1)
  end

  def make_current
    Thread.current[:workspace] = self
  end

  def state_name
    WORKSPACE_STATE_BY_ID[state].to_s
  end

  def display_type
    'workspace'
  end

  def draft_or_active?
    state.in?([WORKSPACE_STATE[:draft], WORKSPACE_STATE[:active]])
  end

  def template_type_name
    TEMPLATE_TYPE_BY_ID[template_type].to_s
  end

  def push_to_central_v2?
    true
  end

  # This method is overriden from CentralService.
  # Used for sending workspace audit filters for audit logs. create and delete should appear in global workspace
  def collect_properties_v2(options = {})
    params = super(options)
    workspace_filter = (transaction_include_any_action?([:create]) || (transaction_include_any_action?([:update]) && state.eql?(WORKSPACE_STATE[:archived]))) ?
                           { workspace_filter: GLOBAL_WORKSPACE_DISPLAY_ID } : { workspace_filter: display_id }
    params[:central_properties].merge!(workspace_filter)
    params[:central_properties].merge!(starship_payload) if primary? && transaction_include_any_action?([:create])
    params[:central_properties].except!(:metadata, :custom_fields) if transaction_include_any_action?([:update]) && state.eql?(WORKSPACE_STATE[:archived])
    if Account.current.new_signup? && WorkspaceStrategies::Helpers::Workspace.fetch('add_dependecy_check_signup?')
      params[:check_publish_dependency] = true
      params[:dependency_retry_delay] = 20
    end
    params
  end

  def update_version_timestamp
    # This is temporary. We will remove this once we refactor Workspaces to service classes
    DataVersion::Account.set(account_id: account_id, entity: 'Workspace')
  end

  # The below payload is consumed by freshsuccess team during signup.
  # Need below information to be present during primary workspace creation.
  def starship_payload
    admin_email = account.admin_email
    admin_user = account.technicians.find_by(email: account.admin_email)
    return { meta: { }} unless admin_user
    SidekiqWorker.enqueue_at(5.minutes.from_now, Interstellar::CustomEventsWorker, { department: template_type_name }) if Rails.env.production?
    { meta: {
      first_name: admin_user.first_name,
      last_name: admin_user.last_name,
      email: admin_email,
      company_name: account.name,
      account_url: account.full_domain,
      department: template_type_name
      }
    }
  end
  def self.exclude_archived_workspace_query(workspace_ids = nil)
    if workspace_ids.blank?
      accessible_ids = fetch_accessible_workspace_ids(true)
      return 'workspace_id:-1' if accessible_ids.blank?
      non_archived_ids = where(display_id: accessible_ids).where.not(state: WORKSPACE_STATE[:archived]).reorder(nil).order(:display_id).pluck(:display_id)
    else
      non_archived_ids = where(display_id: workspace_ids).where.not(state: WORKSPACE_STATE[:archived]).reorder(nil).order(:display_id).pluck(:display_id)
    end
    non_archived_ids.blank? ? 'workspace_id:-1' : "workspace_id:#{non_archived_ids.join(',')}"
  end

  def collect_model_changes_v2
    super()
    @central_changes = @central_changes.slice!(:account_id, :created_at, :updated_at, :id)
    @central_changes[:workspace_logo] = true if changes.delete(:workspace_logo).present?
    @central_changes[:email_domains] = domain_changes_hash if domain_changes_hash.present?
    @central_changes.deep_symbolize_keys!
    @central_changes
  end

  def add_agent(user_ids, workspace_admin = false, tmpl_type = template_type, skip_user_workspace_addition_email = false, params = {})
    user_ids = Agent.exclude_ba_agents(user_ids) if it_like_template?
    account.users.where('id in (?)', user_ids).includes(:workspace_privileges, :agent, user_roles: :role).find_each do |user|
      workspace_priv = user.workspace_privileges.find { |wp| wp.workspace_id == display_id } || user.workspace_privileges.build(workspace_id: display_id)
      if workspace_admin
        workspace_priv.assign_workspace_manager_roles(display_id, user, tmpl_type)
      else
        workspace_priv.system_assignment = true
        workspace_priv.apply_global_roles_in_workspace(display_id, user, tmpl_type, params)
      end
      workspace_priv.user_id = user.id
      workspace_priv.skip_user_workspace_addition_email = skip_user_workspace_addition_email
      workspace_priv.save
    end
  end

  def remove_agent(user_ids)
    # TODO Check if the user is gatekeeper.
    workspace_privileges.where('user_id in (?)', user_ids).find_each { |wksp_prv| wksp_prv.destroy }
  end

  def ws_option_data_attrs
    {
      'data-logo-url' => logo_url,
      'data-logo-present' => workspace_logo.present?,
      'data-logo-id' => logo_id,
      'data-logo-icon' => logo_icon
    }
  end

  def logo_id
    preferences.dig(:logo_id) || DEFAULT_LOGO_ID
  end

  def logo_icon
    preferences.dig(:logo_icon)
  end

  def agent_ids
    agents_from_cache.map(&:user_id)
  end

  def deletable_workspace?
    deletable_ws_ids = Account.current.deletable_workspaces
    deletable_ws_ids.nil? || (deletable_ws_ids.is_a?(Array) && deletable_ws_ids.include?(display_id))
  end

  def publishable_workspace?
    publishable_ws_ids = Account.current.publishable_workspaces
    publishable_ws_ids.present? && publishable_ws_ids.include?(display_id)
  end

  def auto_ticket_impact_switch_enabled?
    @auto_ticket_impact_switch_enabled ||= priority_matrix.impact_switch
  end

  def portal_email_settings
    WorkspaceBlueprint.render_as_hash(self, view: :email_settings)
  end

  def email_access_modified
    email_notifications.find { |notification| notification.notification_type == EmailNotification::PORTAL_ACCESS_MODIFIED }
  end

  def email_access_removed
    email_notifications.find { |notification| notification.notification_type == EmailNotification::PORTAL_ACCESS_REMOVED }
  end

  def agent_access_changed?
    email_access_modified&.agent_notification?
  end

  def contact_access_changed?
    email_access_modified&.requester_notification?
  end

  def agent_access_removed?
    email_access_removed&.agent_notification?
  end

  def contact_access_removed?
    email_access_removed&.requester_notification?
  end

  def agent_exists?(user_id)
    WorkspaceStrategies::Scoper::Base.new(mod: :agents_from_cache, workspace: self).call.any? { |agent| agent.user_id == user_id }
  end

  def agent_group_exists?(user_id, group_id)
    WorkspaceStrategies::Scoper::Base.new(mod: :agent_groups, workspace: self).call.where(user_id: user_id, group_id: group_id, observer: false).exists?
  end

  def enqueue_delete_job
    args = get_args('delete_workspace')
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    admin_users = users_to_notify(:workspace_deleted, self)
    WorkspaceStrategies::Helpers::Workspace.fetch(:send_ws_notification, admin_users, self)
    archive_ocs_workspace
    archive_ams_workspace if ::Config.alert_management(self)
    SidekiqWorker.enqueue(WorkspaceArchivalWorker, { workspace_display_id: display_id })
  end

  def remove_delete_job
    args = get_args('delete_workspace', 'deque_job')
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
    unarchive_ams_workspace if ::Config.alert_management(self)
    unarchive_ocs_workspace
  end

  def get_args(job_name, required_action = 'enque_job')
    args = { method: required_action.freeze , id: id, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: account.id , to_invoke: job_name } }
    args[:scheduled_time] = retention_period.from_now.iso8601 if required_action.eql?('enque_job')
    args
  end

  def clear_workspace_cache
    clear_set_conditions_cache if previous_changes.dig(:state)&.include?(WORKSPACE_STATE[:archived])
    SidekiqWorker.enqueue(WorkspaceDeletion, { current_account_id: account.id, workspace_id: id, clear_cache: true }) if previous_changes.dig(:state)&.include?(WORKSPACE_STATE[:archived])
    account.clear_account_additional_settings_from_cache
    account.clear_workspaces_from_cache
    account.clear_ws_logo_from_cache
    account.clear_archived_ws_ids_from_cache
    account.clear_inactive_ws_ids_from_cache
    clear_logo_url_cache
    clear_unaccessible_group_ids_cache
  end

  def clear_cache_for_users
    return if transaction_include_any_action?([:update]) && !state_previously_changed?

    SidekiqWorker.enqueue(Workspaces::UserCacheClearWorker, {})
  end

  # This method will be invoked only during primary workspace creation
  def create_ams_workspace
    SidekiqWorker.enqueue_at(1.minute.from_now, Ams::WorkspaceWorker, { action: 'sync', account_id: account.id, workspace_id: display_id })
  end

  def archive_ams_workspace
    Ams::WorkspaceWorker.enqueue({ action: 'update', account_id: account.id, workspace_id: display_id, state: WORKSPACE_STATE[:archived] })
  end

  def unarchive_ams_workspace
    Ams::WorkspaceWorker.enqueue({ action: 'update', account_id: account.id, workspace_id: display_id, state: WORKSPACE_STATE[:active] })
  end

  def archive_ocs_workspace
    Ocs::Worker::UpdateWorkspace.enqueue(workspace_id: display_id, status: 'INACTIVE')
  end

  def unarchive_ocs_workspace
    Ocs::Worker::UpdateWorkspace.enqueue(workspace_id: display_id, status: 'ACTIVE')
  end

  WORKSPACE_STATE.each do |key, value|
    define_method("#{key}?") { state.eql?(value) }
  end

  alias_method :deleted?, :archived?
  alias_method :deleted, :archived?

  def unarchived?
    previous_changes.include?('state') && previous_changes['state'][1] != WORKSPACE_STATE[:archived] && previous_changes['state'][0] == WORKSPACE_STATE[:archived]
  end

  def to_liquid
    { 'name' => name, 'id' => display_id }
  end

  def ticket_fields_scoper
    active_ticket_fields
  end

  def ticket_fields_only_scoper
    active_ticket_fields_only
  end

  def populate_ws_inline_seed
    Current.workspace_creation_seeding = construct_inline_seed_params
    SeedFu::PopulateSeed.populate(Workspace::MAIN_FIXTURES_PATH)
  end

  def populate_global_ws_inline_seed
    return if preferences&.key?(:change_risk_mapping)

    update_column(:preferences, (preferences || {}).merge(
      change_risk_mapping: ::Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING
    ))
  end

  def human_display_id
    "WS-#{display_id}"
  end

  def populate_blank_ws_seed
    Current.workspace_creation_seeding = construct_inline_seed_params
    SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_PATHS, Workspace::BLANK_WORKSPACE_FIXTURES)
  end

  def enqueue_workspace_seed
    ws_type = Workspace::TEMPLATE_TYPE_BY_ID[template_type] || :it
    if should_seed_inline?
      make_current
      switch_to_multi_workspace
      SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_PATHS)
    else
      GlobalSidekiqWorker.enqueue_at(2.seconds.from_now, PopulateSeedData, { current_account_id: account.id, fixture_path: Workspace::WORKSPACE_PATHS, workspace_id: display_id, template_type: ws_type, current_user_id: User.current.id, selected_request_type: selected_request_type, filter: ws_bg_fixtures_filter })
    end
  end

  def seed_fixtures
    if should_seed_inline?
      Seeds::FixtureHandler.seed_all(:workspace)
    else
      seed_params = { entity: :workspace, current_account_id: account.id, current_workspace_id:  display_id }
      GlobalSidekiqWorker.enqueue_at(2.seconds.from_now, SeedFixtureWorker, seed_params)
    end
  end

  def should_seed_inline?
    Rails.env.development? || Rails.env.test?
  end

  def populate_workspace_primary_email
    return if default_workspace? || Account.current.msp? # MSP : No need to provide a default mailbox when creating a client.
    template_name = Workspace::TEMPLATE_TYPE_BY_ID[template_type]
    email_name = ((template_name == :all_purpose || template_name == :blank_template) ? MailboxConstants::ESM_DEFAULT_MAILBOX_NAME : template_name )
    email_name = "#{email_name}_#{display_id}" if display_id > Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
    email_config = build_primary_email_config(
      to_email: "#{email_name}@#{account.full_domain}",
      reply_email: "#{email_name}@#{account.full_domain}",
      name: account.name,
      active: true,
      workspace_id: display_id
    )
    email_config.primary_role = true
    email_config.save
  end

  def associate_to_primary_entity
    primary_entity = Entity::Entity.primary_entity
    return unless primary_entity

    ::ServiceObjects::Entity::WorkspaceEntities::Link.call(
      entity: primary_entity,
      workspace_id: display_id
    )
  end

  def active_ticket_fields
    ticket_fields.active_fields
  end

  def active_ticket_fields_only
    ticket_fields_only.active_fields
  end

  def from_emails
    email_configs.collect { |ec| [ec.id, fetch_friendly_email(ec)] }.sort
  end

  def restricted_workspace_admins
    admin_task_agents = account.admin_task_agents.map(&:email)
    gatekeepers = workspace_privileges.includes(:user).where(leader: true).map(&:user).map(&:email)
    admin_task_agents |= gatekeepers
    admin_task_agents
  end

  def restricted_workspace_admin_notification
    agent_emails = users_to_notify(:workspace_restricted_changed, self).map(&:email);
    notification_type = restricted? ? 'restricted' : 'unrestricted'
    changed_attributes, subject = notification_attr(notification_type)
    notify_admins(self, subject, 'workspace_restricted_changed', changed_attributes, {to_emails: agent_emails})
  end

  def workspace_created_admin_notification
    return if default_workspace? || template_type == WORKSPACE_GLOBAL_TEMPLATE || skip_workspace_created_email
    agent_emails = users_to_notify(:workspace_created, self).map(&:email);
    changed_attributes, subject = notification_attr('created')
    notify_admins(self, subject, 'workspace_created', changed_attributes, {to_emails: agent_emails})
  end

  def nullify_leader
    return if restricted?
    workspace_privileges.where(leader: true).map { |workspace_privilege| workspace_privilege.update({leader: false}) }
  end

  def clear_unaccessible_group_ids_cache
    return unless previous_changes.key?(:restricted) || (restricted && transaction_include_any_action?([:destroy]))
    account = Account.current
    account.agents.includes(:user).find_each(batch_size: 100) do |agent|
      MemcacheKeys.delete_from_cache(MemcacheKeys.multi_key(:unaccessible_workspace_ids, account.id, agent.user.id))
    end
  end

  def request_ticket_type
    ticket_types_from_cache.detect { |tt| TicketConstants.request_ticket_type?(tt.value) }
  end

  def incident_enabled?(ticket_types = nil)
    (ticket_types || ticket_types_from_cache).detect { |tt| tt.value.eql?(TicketConstants::INCIDENT) }.present?
  end

  # MI:ESM
  def major_incident_enabled?(ticket_types = nil)
    account.features_included?(:major_incident) && (ticket_types || ticket_types_from_cache).detect { |tt| tt.value.eql?(TicketConstants::MAJOR_INCIDENT) }.present?
  end

  def ams_enabled?
    ::Config.alert_management(self)
  end

  def visible?
    template_type != WORKSPACE_GLOBAL_TEMPLATE && state != ARCHIVED_STATE
  end

  def im_post_import(args)
    return unless args[:seed_fixtures]
    @cloned_workspace = true
    make_current
    Current.workspace_creation_seeding = construct_inline_seed_params
    return populate_blank_ws_seed if template_type == WORKSPACE_BLANK_TEMPLATE
    SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_PATHS)
  end

  def email_domain
    helpdesk_permissible_domains_from_cache
  end

  def email_domains
    helpdesk_permissible_domains_from_cache
  end

  def email_domains=(list)
    t_helpdesk_permissible_domains_attributes = CustomNestedAttributes.new(list, self).helpdesk_permissible_domains_attributes if list.present? || email_domains.present?
    return if t_helpdesk_permissible_domains_attributes.nil?

    self.new_helpdesk_permissible_domains = t_helpdesk_permissible_domains_attributes.filter  { |item| !item[:_destroy] }.pluck(:domain)
    self.removed_helpdesk_permissible_domains = t_helpdesk_permissible_domains_attributes.filter  { |item| item[:_destroy] == true }.pluck(:domain)
    self.helpdesk_permissible_domains_attributes = t_helpdesk_permissible_domains_attributes
    clear_helpdesk_permissible_domains_from_cache
  end

  class << self
    def reset_current
      Thread.current[:workspace] = nil
    end

    def single_workspace_mode
      Account.current.account_additional_settings_from_cache.additional_settings[:single_workspace_mode]
    end

    def multi_workspace_mode?
      !single_workspace_mode
    end

    def current
      Thread.current[:workspace]
    end

    def primary_workspace
      Account.current&.workspaces&.find_by(primary: true)
    end

    def global_workspace
      Account.current&.global_workspace_from_cache
    end

    def allowed_states
      [::Workspace::Constants::WORKSPACE_STATE[:draft], ::Workspace::Constants::WORKSPACE_STATE[:active], ::Workspace::Constants::WORKSPACE_STATE[:archived]].freeze
    end

    def fetch_description(department)
      return I18n.t("js_translations.workspace.templates.#{department.to_s}.description") if [::Workspace::Constants::TEMPLATE_TYPE[:all_purpose], ::Workspace::Constants::TEMPLATE_TYPE[:blank_template]].include?(::Workspace::Constants::TEMPLATE_TYPE[department])
      account_plan_id = Account.current.subscription_from_cache.subscription_plan_id
      return I18n.t("js_translations.workspace.templates.#{department.to_s}.growth.description") if ::Workspace::Constants::TEMPLATE_TYPE[department].eql?(::Workspace::Constants::TEMPLATE_TYPE[:it]) && SubscriptionPlan::ACCOUNT_PLANS_WITH_IDS[:growth].include?(account_plan_id)
      return I18n.t("js_translations.workspace.templates.#{department.to_s}.starter.description") if ::SubscriptionPlan::ACCOUNT_PLANS_WITH_IDS[:starter].include?(account_plan_id)
      I18n.t("js_translations.workspace.templates.#{department.to_s}.other.description")
    end

    def dropdown_choices_by_privilege(privilege = [], include_default_option = false, include_global = false, include_draft = true, restrict_to_portal: false)
      workspaces = get_workspaces(privilege, include_global, !include_draft).order_by('position')
      workspaces = workspaces.from_portal_workspaces if restrict_to_portal
      ws_choices = collect_workspace_choices(workspaces, include_default_option)
      ws_choices
    end

    def fetch_accessible_workspace_ids(include_global = false)
      cached_workspace_ids = []
      cached_workspace_ids = User.current.accessible_workspace_ids if User.current.present? && User.current.agent?
      all_workspaces = Account.current.workspaces_from_cache
      combined_workspaces = all_workspaces.select do |workspace|
        (cached_workspace_ids.include?(workspace.display_id) && (workspace.active? || workspace.draft? || workspace.inactive?)) || workspace.active?
      end
      workspace_ids = combined_workspaces.map(&:display_id)
      workspace_ids -= [::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID.to_i] unless include_global
      workspace_ids
    end

    def fetch_accessible_workspaces(include_global = false, options = {})
      workspace_ids = fetch_accessible_workspace_ids(include_global)
      Account.current.workspaces.all_workspaces.
        where(display_id: workspace_ids).order_by(options[:order_by])
    end

    def multiple_accessible_workspaces?
      fetch_accessible_workspace_ids.length > 1
    end

    def dropdown_choices_for_portal(item = nil, restrict_to_portal: false)
      workspaces = get_workspaces([], false, true).order_by('position')
      workspaces = workspaces.from_portal_workspaces if restrict_to_portal
      workspaces = fetch_non_business_workspaces(workspaces) if item&.is_a?(Itil::Change)
      ws_choices = collect_workspace_choices(workspaces, true)
      ws_choices
    end

    def get_workspaces(privilege, include_global, only_active_workspaces = false)
      if privilege.blank?
        workspaces = visible_workspaces(include_global)
        workspaces = workspaces.active_workspaces if only_active_workspaces
      else
        workspaces = include_global ? User.current.user_workspaces(privilege, { only_active_workspaces: only_active_workspaces }) : User.current.user_workspaces_exclude_global(privilege, { only_active_workspaces: only_active_workspaces } )
      end
      workspaces
    end

    def visible_workspaces(include_global)
      if User.current.present?
        Workspace.fetch_accessible_workspaces(include_global)
      elsif User.current.present?
        with_draft_permission(include_global)
      else
        Account.current.workspaces.visible.includes(:workspace_logo)
      end
    end

    def assignment_policy_enabled_workspaces
      visible.order('display_id').select { |ws| ws.assignment_policies.active.exists? }
    end

    def incident_enabled_workspaces(ws_ticket_types = {})
      visible.order('display_id').select { |ws| ws.incident_enabled?(ws_ticket_types[ws.display_id]) }
    end

    def incident_disabled_workspaces
      visible.order('display_id').select { |ws| !ws.incident_enabled? }
    end

    # MI:ESM
    def major_incident_enabled_workspaces(ws_ticket_types = {})
      visible.order('display_id').select { |ws| ws.major_incident_enabled?(ws_ticket_types[ws.display_id]) }
    end

    # MI:ESM
    def major_incident_disabled_workspaces
      visible.order('display_id').select { |ws| !ws.major_incident_enabled? }
    end

    def ams_enabled_workspaces
      visible.order('display_id').select { |ws| ws.ams_enabled? }
    end

    def ticket_types(workspace = nil)
      (workspace || Account.current).ticket_types_from_cache
    end

    def non_business_ws_ids
      Account.current.workspaces_from_cache.collect { |ws| ws.display_id if ws.it_like_template? }&.compact
    end
    def business_ws_ids
      Account.current.workspaces_from_cache.collect { |ws| ws.display_id if ws.business_workspace? }&.compact
    end
  end

  def global_workspace?
    template_type == WORKSPACE_GLOBAL_TEMPLATE
  end

  def default_workspace?
    display_id == PRIMARY_WORKSPACE_DISPLAY_ID
  end
  alias_method :default_client?, :default_workspace?

  def it_like_template?
    ([Workspace::TEMPLATE_TYPE[:it], Workspace::TEMPLATE_TYPE[:global]].include?(template_type)) ||
    (Workspace::TEMPLATE_TYPE[:blank_template] == template_type &&
      preferences[:business_function] == Group::BUSINESS_FUNCTION_SIGNUP_MAPPING[:it])
  end

  def non_global_it_like_template?
    it_like_template? && !global_workspace?
  end

  def premium_v3?
    account.subscription_from_cache.premium_v3?
  end

  def im_sandbox_account?
    account.current_instance&.cloned?
  end

  ## Business/non-business workspace methods ##

  def business_workspace?
    !it_like_template?
  end

  def ws_mapped_features
    business_workspace? ? BUSINESS_WORKSPACE_FEATURES : ALL_ACCOUNT_FEATURES
  end

  def features_included?(feature_name)
    account_feature = Account.current.features_included?(feature_name)
    account_feature && ws_mapped_features.include?(feature_name)
  end

  def itil_enabled?
    @ws_itil_enabled ||= begin
      features_included?(:itil_modules)
    end
  end

  ## Business/non-business workspace methods ##

  def update_ws_dashboards
    SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, { workspace_id: display_id, module_type: Dashboard::Constants::MODULE_NAME_VS_TYPE[:other]})
  end

  def delete_workspace_configurations
    SidekiqWorker.enqueue(InstanceManagement::DeleteWorkspaceConfigurations,
      {ws_api_name: api_name, ws_display_id: display_id, account_id: Account.current.id})
  end

  def clear_itam_agent_privileges_cache_for_workspace
    workspace_privileges.find_each do |workspace_privilege|
      ::ItamAgentPrivilege.clear_itam_agent_privileges_cache(workspace_privilege)
    end
  end

  def change_risk_threshold
    preferences[:change_risk_mapping] || ::Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING
  end

  def workspace_basic_info
    [{
       id: display_id,
       name: name,
       state: Workspace::WORKSPACE_STATE.invert[state],
       workspace_logo: logo_url_low_res,
       logo_id: logo_id,
       logo_icon: logo_icon
     }]
  end
  def workspace_portal_basic_info
    return workspace_basic_info.first unless portal
    workspace_basic_info.first.merge({ portal: PortalBlueprint.render_as_hash(portal, view: :workspace_search)})
  end

  def resolution_note_mandated?
    business_rules.where(state: BusinessRules::Constants::STATE[:active]).any? do |rule|
      rule.action_data['action'].any? do |action|
        action['name'].include?('resolution_notes_data') && action['property'].eql?('mandate')
      end
    end
  end

  def favourite_workspace?
    User.current.starred_workspaces.include?(display_id)
  end

  def approval_pending?
    approval_module_mappings.requested.present?
  end

  # In instance Management all queries and configurations are referred to as Workspace
  # With splitting Workspace model , we should ensure its saved as Workspace in both cases
  def get_configuration_entity_type
    'Workspace'
  end

  def config_module_type
    'WorkspaceConfiguration'
  end

  def department_ids
    departments.map(&:id)
  end

  def portal_id
    workspace_shared_settings.find_by(setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal])&.setting_id
  end

  # wait for 2 seconds for account to be sycned to central during signup,
  # This is wait condition till the signup process is done
  def publish_dependency_resolved?(_check)
    return true if display_id > 3 # This method wont be called for cases other than signup- but added a safety check just in case

    return false if BaseRedis.get_key( Itil::RedisKeys::SIGNUP_IN_PROGRESS % { account_id: Account.current.id }) == 'true'
    last_sync = BaseRedis.get_key( Itil::RedisKeys::SIGNUP_COMPLETED_AT % { account_id: Account.current.id })
    elapsed = Time.now.utc.to_i - last_sync.to_i
    elapsed >= 2
  end

  def self.non_global_ws_exists?
    where('template_type != ?', ::Workspace::Constants::WORKSPACE_GLOBAL_TEMPLATE).exists?
  end

  private

  def set_default_change_risk_threshold
    self.preferences = (preferences || {}).merge(change_risk_mapping: ::Workspace::Constants::DEFAULT_CHANGE_RISK_MAPPING)
  end

  def update_name_on_archive
    self.name = "#{name}_#{display_id}"
  end

  # After the retention period (2 months), the workspace will be permanently deleted
  def retention_period
    WORKSPACE_RETENTION_PERIOD
  end

  def archive_ws_data
    clear_workspace_cache
    enqueue_delete_job
    archive_ws_sandbox(self, {state: ARCHIVED_STATE}) if Account.current.has_sandbox?
    enable_single_workspace_mode
    DataVersion::Account.set(account_id: Account.current.id, entity: Group.name)
  end

  def clear_etag
    clear_agent_groups_from_cache
  end

  def clear_agent_groups_from_cache
    DataVersion::Account.set(account_id: Account.current.id, entity: AgentGroup.name)
  end

  def clear_user_acl_for_account
    ::Cache::Memcache::UserAclProperties.clear_all_for_account(account)
  end

  def sync_ws_fid?
    WorkspaceStrategies::Helpers::Workspace.fetch('sync_ws_fid?')
  end

  def valid_primary_workspace?
    errors.add(:base, I18n.t('validation.more_than_one_primary_ws')) if transaction_include_any_action?([:create]) && Workspace.primary_workspace.present?
    errors.add(:base, I18n.t('validation.primary_restricted')) if restricted
  end

  def valid_workspace_template?
    Rails.logger.info("valid_workspace_template?: #{account.esm_cloud_type?}")
    Rails.logger.info("valid_workspace_template?: #{non_global_it_like_template?}")
    Rails.logger.info("valid_workspace_template?: #{it_like_template?}")
    Rails.logger.info("valid_workspace_template?: #{!global_workspace?}")
    errors.add(:base, ::I18n.t('validation.invalid_workspace')) if account.esm_cloud_type? && non_global_it_like_template?
  end

  def validate_portal_presence
    return if portal_ids_with_global_mapping.any?
    errors.add(:base, 'ITSM workspace must have at least one portal')
  end

  def seed_workspace_admin_role
    # only when the account moves from single to multiple workspace
    # we seed the role workspace admin. We do not remove it in case the
    # the account switched back to single workspace mode
    return unless Account.current.workspaces_from_cache.length == Workspace::MULTI_WORKSPACE_LENGTH
    Role.seed_workspace_admin_role if Role.workspace_admin.blank?
    playgod_admin_ids = Account.current.global_admins_excl_primary_ws_admins.ids
    Workspace.primary_workspace.add_agent(playgod_admin_ids, false, fetch_template_type(Workspace.primary_workspace), false) if playgod_admin_ids.any?
  end

  def self.agent_permission(user)
    workspace_ids = user.privileged_workspace_from_cache[:manage_workspace]
    workspace_ids.present? ? { id: workspace_ids } : []
  end

  def self.with_draft_permission(include_global = true)
    user_privileged_workspaces = get_workspaces(:manage_tickets, include_global, false)
    workspaces = include_global ? active_workspaces : active_workspaces.visible
    workspaces.or(user_privileged_workspaces)
  end

  def add_publish_columns
    begin
      @model_changes = changes
      workspace_state_changes = [Workspace::WORKSPACE_STATE[:draft], Workspace::WORKSPACE_STATE[:active]]
      state_change = @model_changes[:state] == workspace_state_changes
      return unless state_change
      self.published_by = User.current.id
      self.published_at = Time.now.utc
      Rails.logger.info "Updated publish columns values successfully"
    rescue => e
      Rails.logger.error "Error while updating publish columns #{e.message} : #{e.backtrace}"
      raise e
    end
  end

  def store_domain_changes
    return if new_helpdesk_permissible_domains.blank? && removed_helpdesk_permissible_domains.blank?
    self.domain_changes_hash = {
      add: new_helpdesk_permissible_domains,
      remove: removed_helpdesk_permissible_domains
    }
  end

  def make_user_current
    account.technicians.first&.make_current
  end

  def fetch_friendly_email(email_config)
    @personalized_email_replies_enabled ||= personalized_email_replies_enabled?
    @personalized_email_replies_enabled ? email_config.friendly_email_personalize(User.current.name) : email_config.friendly_email
  end

  def move_assets_to_unmanaged
    SidekiqWorker.enqueue(Asset::AssetBulkUpdateWorker, { condition: managed_assets_condition, attributes: { disabled: true, from_workspace_archival: true, had_managed_source: true }, joins: managed_assets_joins })
  end

  def move_assets_to_managed
    SidekiqWorker.enqueue(Asset::AssetBulkUpdateWorker, { condition: managed_assets_condition, attributes: { disabled: false, had_managed_source: true }, joins: managed_assets_joins })
  end

  def seed_reference_form
    SidekiqWorker.enqueue(ServiceCatalogReferenceFormSeed, {})
  end

  def managed_assets_condition
    if Account.current.itam_asset_pricing_v2?
      ActiveRecord::Base.send(:sanitize_sql_array, new_pricing_condition)
    else
      condition_sql = ['cmdb_config_items.workspace_id = ? && cmdb_config_items.roots_ref_id = ? && sources.value IN (?) && cmdb_config_items.ci_type_id NOT IN (?)', display_id, ::Cmdb::CmdbConstants::CI_TYPES[:hardware], ::Cmdb::CmdbHelper::MANAGED_ASSET_AUTHORS_LABEL, excluded_ci_type_cache(account_id)]
      ActiveRecord::Base.send(:sanitize_sql_array, condition_sql)
    end
  end

  def new_pricing_condition
    ['cmdb_config_items.workspace_id = ?', display_id]
  end

  def managed_assets_joins
    if Account.current.itam_asset_pricing_v2?
      ''
    else
      join_sql = ["INNER JOIN cmdb_source_mappings ON cmdb_source_mappings.item_id = cmdb_config_items.id AND cmdb_source_mappings.item_type = ? AND cmdb_source_mappings.account_id = cmdb_config_items.account_id INNER JOIN
        itil_field_choices sources ON sources.choice_id = cmdb_source_mappings.source_id AND sources.field_type = ? AND sources.account_id = cmdb_source_mappings.account_id ", Cmdb::SourceMapping::ITEM_TYPES[:config_item], Itil::FieldChoice::FIELD_TYPE[:cmdb_config_item_source]]
      ActiveRecord::Base.send(:sanitize_sql_array, join_sql)
    end
  end

  def move_software_to_primary_workspace
    join_assoc = :licenses
    condition_sql = ['cmdb_applications.workspace_id = ? AND cmdb_contracts.workspace_id IN (?)', display_id, Account.current.workspaces_from_cache_by_display_ids.keys]
    software_condition = ActiveRecord::Base.send(:sanitize_sql_array, condition_sql)
    update = { workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID }
    SidekiqWorker.enqueue(Asset::BulkUpdateApplication,  { join_assoc: join_assoc, condition: software_condition, attributes: update })
  end

  def update_ocs
    Ocs::Worker::UpdateWorkspace.enqueue(workspace_id: display_id, name: name)
  end

  def self.collect_workspace_choices(workspaces, include_default_option)
    ws = workspaces.collect { |ws| [ CGI.unescapeHTML(ws.name), ws.display_id, ws.ws_option_data_attrs ] }
    ws.unshift(['...', '']) if include_default_option
    ws
  end

  def self.fetch_non_business_workspaces(workspaces)
    workspaces.select { |ws| ws.it_like_template? }
  end

  def self.fetch_business_workspaces(workspaces)
    workspaces.select { |ws| ws.business_workspace? }
  end

  def handle_copilot_license
    account.recalculate_used_co_pilot_count
  end

  def clear_set_conditions_cache
    supported_modules = DataMigrationConstants::SUPPORTED_MODULES
    supported_modules.each do |module_name|
      save_set_key = Itil::RedisKeys::SAVE_CONDITION_REDIS_KEY % { account_id: Account.current.id, module: module_name }
      response = BaseRedis.get_key(save_set_key)
      next unless response
      BaseRedis.remove_key(save_set_key) if JSON.parse(response)['target_workspace_id'].to_i == display_id
    end
  end

  def update_association_es
    # This is temporary. We will remove this once we refactor Workspaces to service classes
    association_module = Search::Association::Constants::MODULE_MAPPINGS['Workspace']
    # return update_by_query(association_module, query_attributes) if update_by_query?(force_query)
    update_by_write(association_module)
  end

  def update_association_es?
    Search::Association::Workspace.update_association?(self)
  end

  def custom_write_params
    @custom_write_params ||= Search::Association::Workspace.fetch_custom_write_params(self)
  end

  def decrease_workspace_addition_in_process_key
    EntityCreationRaceConditionHandler.decrease_addition_in_process_key(:workspace_addition_in_process_count)
  end

  def skip_im_dependency
    true
  end

  def seed_move_tcpr_privileges
    SidekiqWorker.enqueue(WorkspaceCreationWorker, {})
  end

  def multi_workspace_migration
    switch_to_multi_workspace
  end

  def associate_global_ws_to_portal
    create_portal_setting(
      setting_id: Account.current.main_portal_from_cache.id,
      created_by: User.current.id
    )
  end

  # Deactivation is added in this model since this functionality can be extended to workspaces in ITSM
  def handle_workspace_deactivation
    return unless previous_changes.include?(:state) && inactive?

    SidekiqWorker.enqueue(Workspaces::DeactivationWorker, { workspace_id: display_id })
  end

  def sync_associated_records_to_central
    return unless previous_changes.include?(:state) || previous_changes.include?(:name)
    SidekiqWorker.enqueue(Workspaces::SyncAssociationsWorker, { workspace_id: display_id })
  end

  # True when workspace archived/unarchived. Used by clear_user_acl_for_account callback.
  def workspace_state_changed?
    previous_changes.include?(:state)
  end

  def set_position
    max_position = account.workspaces.maximum(:position)
    self.position = (max_position || 0) + 1
  end

  def associate_default_portal
    return if portal.present? # Skip if portal is already associated

    default_portal = Account.current.main_portal_from_cache
    return unless default_portal

    # Skip if default portal already has "all workspaces" mapping
    return if default_portal.workspaces.exists?(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)

    create_portal_setting(
      setting_id: default_portal.id,
      created_by: User.current&.id
    )
  end

  def delete_workspace_shared_settings
    # Direct query deletes the records and doesn't execute any callbacks
    ::WorkspaceSharedSetting.where(workspace_id: display_id, setting_type_id: WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal]).delete_all
  end
end

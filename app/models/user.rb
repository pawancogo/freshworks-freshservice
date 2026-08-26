# encoding: utf-8
class User < ApplicationRecord
  self.primary_key = :id

  def self.columns
    super.reject { |c| c.name == 'last_seen_at' }
  end

  belongs_to_account
  has_many :asset_assignment_histories, class_name: 'Cmdb::AssetAssignmentHistory', inverse_of: :user, dependent: :destroy
  has_many :asset_assignments_made, -> { where(assigned_by_source_id: Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID) }, class_name: 'Cmdb::AssetAssignmentHistory', foreign_key: :assigned_by, inverse_of: :assigned_by_user
  has_many :asset_unassignments_made, -> { where(unassigned_by_source_id: Cmdb::CmdbHelper::USER_AUTHOR_SOURCE_ID) }, class_name: 'Cmdb::AssetAssignmentHistory', foreign_key: :unassigned_by, inverse_of: :unassigned_by_user
  has_many :catalog_requested_documents, class_name: 'Catalog::RequestedDocument', inverse_of: :user
  has_many :attachments, class_name: 'Helpdesk::Attachment', foreign_key: 'uploaded_by', inverse_of: :user

  include ::Ticket::TicketField::TicketStatus
  include Mobile::Actions::User
  include Users::Activator
  include Users::Preferences
  # include Authority::FreshdeskRails::ModelHelpers
  include Users::Acl::ModelHelper
  include Search::ElasticSearchIndex
  include Cache::Memcache::User
  include Cache::Memcache::UserAclProperties
  include Redis::RedisKeys
  include Redis::OthersRedis
  include ApiWebhooks::Methods
  include AccountConstants
  include PasswordPolicies::UserHelpers
  include FsRabbitMq::Publisher
  include ::UtilityConcerns::CentralService
  include Cache::Memcache::Quest
  include Redis::FreshidPasswordRedis
  include ::InfraConcerns::BigBrother
  include SecurityNotification
  include LookupFields::ActsAs::Datasource
  include ::SearchConcerns::EsIndex
  include Sidekiq::MessageSending
  include ::SearchConcerns::Esv2CentralSync
  include UseIndex
  include ::ContactFieldsFilterConcern
  include ::UserContactFieldsConcern
  include InterstellarIntentConcern
  include ::DewHelper
  include ::UserPortalAccessConcern

  self.table_name = :users

  TOKEN_EXPIRY_TIME = 7200 # (in sec) = 2 HRS

  concerned_with :constants, :associations, :callbacks, :user_email_callbacks, :itil_associations, :itil_user, :esv2_methods, :rabbitmq, :freshid_methods

  include ::User::Constants
  include ::User::Associations

  include Workload::ClearAgentsCacheHelper
  include ::Cmdb::AssociatedAssetIndicesUpdater
  include Itil::BusinessObject::DateTimeHelper
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::UserCentralConcern
  include ::FreshidConcerns::Syncable
  include Itil::Public::Concerns::AssociationUpdater
  include FreshserviceSdk::WorkspaceStrategies::ModuleConfig


  include ::DataVersion::Model
  include ::Enrichment::Constant
  include ::Search::Association::Index
  include ::InstanceManagementConcerns::SandboxConcern

  include ::User::Callbacks
  include ::User::UserEmailCallbacks
  include ::User::ItilAssociations
  include ::User::ItilUser
  include ::User::Esv2Methods
  include ::User::Rabbitmq
  include ::User::FreshidMethods

  validates_uniqueness_of :external_id, scope: :account_id, allow_nil: true, allow_blank: true

  xss_sanitize only: [:name, :email, :language, :job_title, :external_id], plain_sanitizer: [:email, :language, :external_id], html_amp_sanitize: [:name, :job_title]

  validates :first_name, :last_name, :job_title, length: { maximum: FRESHID_V2_FIELD_MAX_LENGTH  }, if: :freshid_org_v2_enabled_account?
  validates :phone, :mobile, length: { maximum: FRESHID_V2_PHONE_MAX_LENGTH  }, if: :freshid_org_v2_enabled_account?
  validates :password, confirmation: true
  validates :password, length: { minimum: 1 }, if: Proc.new { has_no_credentials? && !zendesk_import? }, on: :update
  validates :email, format: { with: EMAIL_VALIDATOR }, length: { maximum: 100 }, if: :chk_email_validation?
  validate :validate_contact_emails_domain, if: -> { customer? && (user_emails.present? || email.present?) && tagged_workspace_id.present? && !forgot? }

  scope :contacts, -> { where(helpdesk_agent: false) }
  scope :technicians, -> { where(helpdesk_agent: true) }
  scope :visible, -> { where(deleted: false) }
  scope :unblocked, -> { where(blocked: false) }
  scope :active_and_deactivated, -> { where(delta: true) }
  scope :non_system_users, -> { where(("user_role is null or user_role NOT IN (?)"), [User::USER_TYPE_CODE[:system_user], User::USER_TYPE_CODE[:guest_user]]) }
  scope :pm_requesters, -> { where(helpdesk_agent: false, id: Account.current.memoised_pm_requesters_ids) }

  scope :ai_agents, -> { where(user_role: USER_TYPE_CODE[:system_user]).includes(:agent).joins(:agent).where(agents: { agent_type: Agent.agent_types['ai_agent'] }) }

  scope :active, lambda { |condition|
    where(active: condition)
  }
  scope :with_conditions, lambda { |conditions|
    where(conditions)
  }
  scope :with_contact_number, lambda { |number|
    where(["mobile=? or phone=?", number, number])
  }
  scope :users, -> {
    where(["deleted = false and blocked = false and (user_role is null or user_role NOT IN (?))", [User::USER_TYPE_CODE[:system_user], User::USER_TYPE_CODE[:guest_user]]]).order_by_name
  }

  scope :my_agent_groups_members, -> {
    joins(:agent_groups).where(agent_groups: { group_id: Account.current.groups.my_agent_groups.pluck(:group_id), observer: false }, deleted: false).select(:id, :name, :email, User.freshid_user_id, :string_uc02, :time_zone).distinct
  }

  scope :userid_groupid_map, -> {
    where(helpdesk_agent: true)
    .select("users.id as user_id,agent_groups.group_id")
    .joins("LEFT JOIN agent_groups on users.id = agent_groups.user_id and users.account_id = agent_groups.account_id and agent_groups.observer = 0")
  }

  scope :agents_by_group_id, -> (group_id) {
    technicians.joins(:agent_groups).where(agent_groups: {group_id: group_id, observer: false})
  }

  scope :order_by_name, -> { order(name: :asc, User.last_name => :asc) }

  scope :only_essential_info, -> { select(:id, :email, :delta, :deleted, :mobile, :phone, :job_title, :freshid_user_id, :location_id, :vip_user, :helpdesk_agent, "coalesce(concat(name,' ',#{User.last_name}), name) as name").includes(:avatar, :location) }
  scope :non_system_and_guest_users, -> { where(("user_role NOT IN (?)"), [User::USER_TYPE_CODE[:system_user], User::USER_TYPE_CODE[:guest_user]]) }
  scope :active_non_system_and_guest_users, -> { where(helpdesk_agent: true, deleted: false, blocked: false).where("user_role IS NULL OR user_role NOT IN (?)",
    [User::USER_TYPE_CODE[:system_user], User::USER_TYPE_CODE[:guest_user]])}

  # Using text_uc01 column as the preferences hash for storing user based settings
  serialize :text_uc01, Hash
  alias_attribute :preferences, :text_uc01
  alias_method :preferences_without_defaults, :preferences
  alias_method :preferences, :preferences_with_defaults
  serialize :privileges_adv, Hash

  # Attributes used in Freshservice
  # alias_attribute :last_name, :string_uc02 # string_uc02 is used in Freshservice to store last name
  alias_attribute :user_type, :user_role # Used for "System User"
  alias_attribute :extn, :string_uc03 # Active Directory User - Phone Extension
  alias_attribute :configuration_label, :name
  # To avoid additional queries, storing the FreshID v2 user id in User table
  alias_attribute :freshid_user_id, :string_uc05
  delegate :history_column=, :history_column, :to => :flexifield
  delegate :all_module_permission, to: :agent
  delegate :freshid_v2_silent_migration_in_progress?, to: :class

  acts_as_authentic do |c|
    # Skip this check for asset precompile since it tries connecting to DB
    c.raise_on_model_setup_error = true unless ENV.fetch('RAILS_ASSET_BUILD', false)
    c.login_field(:email)
    # Authlogic validations are moved to AR validations in Rails 6
    c.crypto_provider = Authlogic::CryptoProviders::Sha512
    c.password_history_field(:history_column)
    c.password_format_options([{ if: :password_alphanumeric_enabled?, regex: FDPasswordPolicy::Regex.alphanumeric, error: 'password_policy.alphanumeric' },
      { if: :password_special_character_enabled?, regex: FDPasswordPolicy::Regex.special_characters, error: 'password_policy.special_characters' },
      { if: :password_mixed_case_enabled?, regex: FDPasswordPolicy::Regex.mixed_case, error: 'password_policy.mixed_case' }])
    c.password_expiry_field(:text_uc01)
    c.password_expiry_timeout = { if: :password_expiry_enabled?,
                                  duration: :password_expiry_duration }
    # Custom validations
    # These are added to authlogic in config/helpdesk/initializers/fd_password_policy.rb
    c.validate_password_length = { if: :password_length_enabled?, min_length: :minimum_password_length }
    c.password_history_field(:history_column)
    c.validate_password_history = { if: :password_history_enabled?, depth: :password_history_depth }
    c.password_format_options([{ if: :password_alphanumeric_enabled?, regex: FDPasswordPolicy::Regex.alphanumeric, error: 'password_policy.alphanumeric' },
                              { if: :password_special_character_enabled?, regex: FDPasswordPolicy::Regex.special_characters, error: 'password_policy.special_characters' },
                              { if: :password_mixed_case_enabled?, regex: FDPasswordPolicy::Regex.mixed_case, error: 'password_policy.mixed_case' }])
    c.validate_password_contains_login(if: :password_contains_login_enabled?)
    c.password_expiry_field(:text_uc01)
    c.password_expiry_timeout = { if: :password_expiry_enabled?, duration: :password_expiry_duration }
    # enable for Phase 2
    # c.periodic_logged_in_timeout = { :if => :periodic_login_enabled?,
    #                                  :duration => :periodic_login_duration}
  end

  validate :has_role?, :check_for_agent_role_validity, unless: :customer?
  validate :validate_work_schedule, if: -> { work_schedule_id_changed? && agent_or_pm_requester? }
  validate :email_validity, :if => :chk_email_validation?
  validate :user_email_presence, :if => :email_required?
  validate :only_primary_email, on: :update, :if => :agent?
  validate :max_user_emails
  # In Freshid V2, there are users without first_name, last_name support tciket id #8239273
  validate :check_for_empty_freshid_fields, on: [:create, :update], if: -> { freshid_org_v2_enabled_account? && !Account.current.aloha_signup? }
  validate :check_for_freshid_fields, on: :update, if: :freshid_v1_agent_or_freshid_v2_enabled?
  acts_as_datasource select_only: ['users.id, users.name, users.email, users.string_uc02, users.phone, users.mobile, users.deleted, users.delta'], finder: ['users.name', 'users.email', 'users.string_uc02'],
                      persona: [:all_users, :agents, :requesters], es_template: :user_lookup_search, es_template_msp: :full_text_search,
                      finder_msp: ['users.name', 'users.email', 'users.string_uc02', 'workspaces.name'], joins: :workspace_users

  nilify_blanks only: [:string_uc02, :job_title, :phone, :mobile, :description, :address]

  def send_activation_email(portal = nil)
    return if deleted? || system_user?
    return send_activation_email_with_portal(portal) if account.multiple_portals_itsm_enabled?

    unless agent?
      portal = get_portal
      portal.make_current if portal
    end
    deliver_activation_instructions!(account.main_portal_from_cache, false, account.primary_email_config) if email.present? && !primary_email.verified?
  end

  def send_activation_email_with_portal(activation_portal)
    return if email.blank? || primary_email.verified? || activation_portal.blank?

    activation_portal.make_current
    deliver_activation_instructions!(activation_portal, false, activation_portal.primary_email_config)
  end

  def check_session_activity_and_send_intent
    return unless intent_assignment_required? && high_intent_session_activity?
    send_high_intent_activity_data
  end

  def high_intent_session_activity?
    current_time = Time.current
    is_day_two_login = (current_time.utc.to_date - account.created_at.utc.to_date == 1)
    is_second_session = (current_time - account.created_at) > 60.minutes
    is_day_two_login || is_second_session
  end

  def name_or_email_changed
    model_changes = []
    @model_changes.keys.each { |key| model_changes << key.to_sym }
    attributes  = [ :email_changed, :name, :string_uc02]
    ( attributes & model_changes).any?
  end

  def update_application_user
    SidekiqWorker.enqueue(AssociatedEntitiesCentralPush, { klass_name: 'Cmdb::ApplicationUser', exec_method_name: :push_to_central_v2, options: {conditions: {user_id: id}} })
  end

  def cleanup_workspace_privileges
    # For non ITSM systems, users might be created in different workspaces and when such users are convered to agents, the respective privileges
    # needs to be cleaned up except the global workspace privilege.
    workspace_privileges.where.not(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).find_each do |workspace_privilege|
      workspace_privileges.destroy(workspace_privilege)
    end
  end

  # Paperclip Gem started post_processing after the content is assigned.But attachable_type only assigned after the content is assigned.
  # But attachable_type is needed for post_processing.So changed the assignment order using the below hack.
  # attachable_type and content are attributes of avatar
  def avatar_attributes=(avatar_attr)
    super({attachable_type: self.class.name}.merge!(avatar_attr)) unless Account.current.freshid_org_v2_enabled?
  end

  def email_validity
    user_emails_arr = user_emails.reject { |ue| ue.marked_for_destruction? }.map(&:email)
    if user_emails_arr.count(email) > 1
      error_key = 'activerecord.errors.messages.emails_exist_for_samerequester_as_primary' + (account.msp_enabled? ? '_msp' : '')
      errors.add(:base, I18n.t(error_key, email_id: email))
    end
    # difference of user_emails_arr is took because, when user tries to update new emails with already existing duplicate emails it shouldn't throw error.
    new_email_records = (user_emails_arr - user_emails.select { |email| !email.new_record? }.map(&:email)).uniq
    # Since we take all new_email_records, swapping of primary and secondary will fail, because the swapped primary email will be considered as existing email.
    # The below code is checked to avoid this scenario.
    new_email_records = new_email_records - [changes.dig(:email, 0)] if new_email_records.include?(changes.dig(:email, 0))
    already_exist_emails = account.user_emails.where(email: new_email_records).map(&:email) if new_email_records.present?
    errors.add(:base, I18n.t("activerecord.errors.messages.email_invalid")) unless account_id.blank? or email =~ EMAIL_VALIDATOR
    errors.add(:base, I18n.t("activerecord.errors.messages.email_not_unique", emails: (already_exist_emails.blank? ? email : already_exist_emails.join(', ')))) if already_exist_emails.present? || (email and account_id.present? and User.where(email: email).where([(id ? "id != %s" % [id] : "")]).exists?)
  end

  def department_ids
    department_users.pluck(:department_id)
  end
  alias_method :dept_ids, :department_ids

  def portals
    portal_ids = Array(user_portal_mapping&.portal_ids)
    # also skip unpublished/draft portals
    portal_ids = portal_ids.compact.uniq
    all_login_type = Portal::LoginConfig::LOGIN_TYPES[:all]
    scope = Portal.joins(:login_config)

    return scope.where(portal_login_configs: { login_type: all_login_type }) if portal_ids.empty?

    # change condition if portal won't have login_configs entry
    scope.where('portals.id IN (?) OR portal_login_configs.login_type = ?', portal_ids, all_login_type)
  end

  # while converting a workspace to restricted we assign few agents as admin to it.
  # This method will check those admins.
  def workspace_admin?(workspace = Workspace.current)
    (privilege?(:manage_workspace) &&
      workspace_privileges.find_by(workspace_id: workspace.display_id)&.leader) || false
  end

  def get_department_names
    names = []
    departments.each do |dept|
      names << CGI.unescapeHTML(dept.name) if dept.name.present?
    end
    names.presence
  end

  def get_location_name
    return CGI.unescapeHTML(location.name) if location.present?
  end

  def get_workload_limit(module_name)
    load_config = workload_configs.find_by(module_name: module_name)
    load_config&.load_limit || ::UserLoadConfig::DEFAULT_LOAD_LIMIT
  end

  def only_primary_email
    self.errors.add(:base, I18n.t('activerecord.errors.messages.agent_email')) unless (self.user_emails.length == 1)
  end

  def user_email_presence
    self.errors.add(:base, I18n.t("activerecord.errors.messages.user_emails")) if has_no_emails_with_ui_feature?
  end

  def max_user_emails
    uniq_emails = user_emails.reject(&:marked_for_destruction?).map(&:email).uniq
    errors.add(:base, I18n.t('activerecord.errors.messages.max_user_emails')) if  uniq_emails.length > MAX_USER_EMAILS
  end

  def has_no_emails_with_ui_feature?
    primary_email.blank? and self.user_emails.reject(&:marked_for_destruction?).empty?
  end

  def custom_field
    result = super()
    result.each do |field_name, field_value|
      result[field_name] = field_value.utc if result[field_name].is_a?(Time)
    end
  end

  def viewable_custom_field_with_values
    if !Account.current.old_sandbox?
      custom_fields_with_values = custom_field
      viewable_custom_contact_field_names = User.current.viewable_custom_contact_fields.pluck(:name)
      custom_fields_with_values.select! { |field_name| viewable_custom_contact_field_names.include?(field_name) }
      custom_fields_with_values
    else
      custom_field
    end
  end

  def validate_requester_pm_license_availability
    return unless !helpdesk_agent_changed? && using_requester_pm_license?
    redis_key = Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: Account.current.id }
    total_licenses = Account.current.subscription.requester_pm_total_licenses.to_i
    license_left = total_licenses - BaseRedis.smembers(redis_key).length - ( BaseRedis.sismember?(redis_key, id) ? 0 : 1)
    is_validation_error = license_left < 0 && total_licenses > 0
    errors.add(:base, I18n.t('activerecord.errors.messages.requester_license_not_available')) if is_validation_error
    !is_validation_error # if no validation error, it is safe (return true) to save
  end

  attr_accessor :import, :freshid, :highlight_name, :highlight_job_title, :created_from_email, :primary_email_attributes, :uid, :account_admin, :update_from_freshid, :skip_freshid, :deleted_emails, :via_forgot, :avatar_data, :memoised_agent_group_ids,
                :is_verified, :remove_pm_license_from_cache, :support_sign_up, :secondary_emails_added, :secondary_emails_removed,
                :skip_user_activation_email, :populate_config, :through_im_sandbox, :api_token, :reverse_sync_for_im, :skip_reverse_sync,
                :allow_save, :jit_user

  def allow_password_update?
    !deleted? and !spam? and !blocked? and !email.blank? and !agent?
  end

  def valid_user?
    !deleted? && !spam? && !blocked?
  end

  def temporary_blocked?
    blocked? && blocked_at == ContactConstants::TEMPORARY_BLOCKED_AT
  end

  def active_user?
    active? && valid_user?
  end

  def get_user_type
    if system_user?
      :system
    elsif agent?
      :agent
    else
      :requester
    end
  end

  def valid_for_admin_config_updates?
    # Currently spam users are creating accounts with junk emails and updating portal/email notifications to send spam contents
    # To avoid this adding this restrictions to check primary email verification to update email notication / portal.
    # This can be used in some other modules in future where we feel the email verification would be better to avoid spam
    # Check is enabled by default for all new accounts and old account, we can disable to all old accounts by enabling the redis flag used in the check.
    user_emails.primary.first.verified || (!NewFeature.greater_than?(:restrict_update_for_verified, Account.current.id) && BaseRedis::SpamWatcher.key_exists?(Redis::RedisKeys::DISABLE_UPDATE_RESTRICT_VERIFIED_OLD_ACCOUNT))
  end

  def allow_to_login?(current_portal)
    WorkspaceStrategies::Helpers::Portal.fetch('allow_to_login', current_portal, self)
  end

  def forgot?
    !self.delta
  end
  alias_method :forgotten?, :forgot?

  def forgotten=(val)
    self.delta = !val
  end

  def forget(opt = nil)
    # user email will be nullified during forget, so copying it since we need it for sandbox
    user_email = email
    capture_audit_changes_for_privacy({forget: true})
    if ServiceObjects::User::Forget.new(self, opt).forget
      Users::ControllerMethods.remove_in_sandbox(account.sandbox_account_id, user_email) if account.has_sandbox?
      ServiceBot::Helpers::UserHelper.clear_from_channel(user_email)
      Account.current.recalculate_used_co_pilot_count
      true
    else
      false
    end
  end

  # This method id needed for Im sandbox as need to copy same single access token in both production and sandbox account
  # this cant be done in signup! as single_access_token is strong param and also in schema.rb index for single access token is in
  # reverse order which mean we are first checking single_access_token and then account id which is restulting in validation error.
  def update_api_token
    return if through_im_sandbox.blank? || api_token.blank? || single_access_token == api_token
    update_columns(single_access_token: api_token)
  end

  def toggle_opt_out_of_analytics
    key = analytics_disabled? ? :opt_in_for_analytics : :opt_out_of_analytics
    saved = send(key)
    handle_audit_changes_for_privacy(key) if saved
    saved
  end

  def get_tag_names
    tags.map(&:name)
  end

  def handle_audit_changes_for_privacy(key)
    generate_activities_for_privacy(key, self.agent?)
    capture_audit_changes_for_privacy({key => true})
    publish_audit_for_privacy(agent?)
  end

  # def forgotten_at
  #   Time.zone.at(preferences[:privacy][:forgotten_at])
  # end

  def analytics_disabled?
    preferences[:privacy] && preferences[:privacy][:analytics_disabled]
  end

  def visited_journey_banner?
		preferences[:journey] && preferences.dig(:journey, :isAdminBannerVisited)
	end

  def publish_audit_for_privacy(agent, action = false)
    action = action ? :delete : :update

    # hack setting @_trigger_update_callback = true
    # this is to make transaction_include_any_action?([:update]) return true in user/callbacks#push_to_central_v2
    # try to move this to normal save to avoid future issues
    prev = @_trigger_update_callback
    @_trigger_update_callback = true

    @central_changes ||= {}
    @central_changes.merge!(@changes_for_central[:changes])
    push_to_central_v2(collect_properties_v2, {action: ((action == :delete) ? :destroy : :update)})
  ensure
    @_trigger_update_callback = prev
  end

  def generate_activities_for_privacy(key, agent)
    model_changes = detect_name_changes
    user_name = model_changes ? model_changes[:first_name].first : name
    self.activities.create(
      description: "user.privacy.activities.#{key}.long",
      short_descr: "user.privacy.activities.#{key}.long",
      account: self.account,
      user: User.current,
      activity_data: {
        "user_name" => user_name
      }
    )
  end

  def clear_password_field
    self.password_salt = self.crypted_password = nil
    save
  end

  # can be called to regenerate user token based on expiry time
  def user_token
    user_hash = {
                  account_id: account.id,
                  user_id: id,
                  original_user_id: Thread.current[:original_user_rec].try(:id),
                  expiry: (Time.now.utc + TOKEN_EXPIRY_TIME).to_fs(:db)
                }
    JWT.encode(user_hash, ConvUiConfig['fs_api_secret_key'])
  end

  def roles_scope(workspace_id = nil)
    roles = workspace_id.nil? ? user_roles : user_roles.where(workspace_id: workspace_id)
    return {} if roles.blank?
    roles_scope = {}
    SCOPE_MAPPING_KEY_BY_TOKEN.each do |token, _key|
       roles_scope[token] = []
    end
    roles.each do |user_role|
      roles_scope[user_role.scope] << user_role.role if roles_scope[user_role.scope].compact.map(&:id).exclude?(user_role.role_id)
    end
    roles_scope
  end

  def user_roles_with_scope(workspace_id = nil, return_workspace_ids = false)
    roles_scope = []
    roles = workspace_id.nil? ? user_roles.exclude_archived_ws : user_roles.where(workspace_id: workspace_id)
    group_by_keys = ->(usr_role) { return_workspace_ids ? [usr_role.role_id, usr_role.scope] : [usr_role.role_id, usr_role.scope, usr_role.workspace_id] }
    roles.includes(:role).group_by(&group_by_keys).each do |_role_id, user_roles|
      scope = user_roles.first.scope
      group_ids = (account.advanced_access_control_enabled? && scope == User::SCOPE_MAPPING_BY_TOKEN['specified_groups']) ? user_roles.map(&:group_id).uniq : []

      role_hash = {
        role_id: user_roles.first.role_id,
        role_name: user_roles.first.role.name,
        scope: scope,
        group_id: group_ids
      }

      role_hash.merge!(role_workspace_ids(user_roles, return_workspace_ids)) if account.more_than_one_workspace?
      roles_scope << role_hash
    end

    roles_scope || []
  end

  def role_workspace_ids(user_roles, return_workspace_ids)
    (Account.current.msp_client_acl? && return_workspace_ids) ? { workspace_ids: user_roles.map(&:workspace_id).uniq } : { workspace_id: user_roles.first.workspace_id }
  end

  def reporting_manager_hash
    reporting_manager&.slice(:id, :first_name, :last_name, :email).to_h
  end

  def location_hash
    location&.slice(:id, :name).to_h
  end

  def agent_access_hash
    return {} unless agent? && !agent.nil?
    groups = []
    roles = []
    workspaces.where(state: [Workspace::WORKSPACE_STATE[:active], Workspace::WORKSPACE_STATE[:draft]]).find_each do |workspace|
      groups.concat(agent.groups_hash(workspace.display_id, workspace.name))
      roles.concat(agent.roles_hash(workspace.display_id, workspace.name))
    end
    { groups: groups, roles: roles }
  end

  def journey_request_hash
    return {} unless user_role.eql?(User::USER_TYPE_CODE[:guest_user])
    journey_request_id = preferences.dig(:user_preferences, :jrny_guest_user_info, :journey_request_id)
    response = ::Journeys::ApiHelper.fetch_journey_requests(journey_request_id, true)&.first
    journey_request_hash = response.present? ? {id: response['id'], title: response['title'], display_id: response['display_id']} : {}
    journey_request_hash
  end

  def workspace_data(workspace_id = nil)
    return { workspace_id: nil, workspace_name: nil } if workspace_id.nil?
    workspace = account.workspaces.select(:name).find_by(display_id: workspace_id)
    { workspace_id: workspace_id, workspace_name: workspace&.name }
  end

  def requester_access
    return nil if agent?
    requester_groups_hash = requester_group_mappings.includes(:requester_group).map { |requester_group_mapping| { id: requester_group_mapping.group_id, name: requester_group_mapping.requester_group.name } }
    {
      account_wide_access: {
          requester_groups: requester_groups_hash,
          project_management_access: show_pm_access? ? project_management_access_hash : {}
      }
    }
  end

  # Checks if the current user (or model) is associated with the given workspace.
  # Returns true if an association exists via workspace_users, otherwise false.
  #
  # @param workspace [Workspace] the workspace to check association with
  # @return [Boolean] whether the association exists
  def belongs_to_workspace?(workspace)
    return false unless workspace
    workspace_users.where(workspace_id: workspace.display_id).exists?
  end

  class << self # Class Methods
    # Search display
    def search_display(user)
      "#{user.excerpts.name} - #{user.excerpts.email}"
    end
    # Search display ends here

    def filter_records(letter, page, state = "verified", per_page = 50, order_by = 'name', options = {})
      preload_items = [:flexifield, :avatar]
      preload_items |= [:departments, :location] if options[:pagy_api].present?
      return filter_condition(state, letter).order(order_by).preload(preload_items) if options[:pagy].present?
      filter_condition(state, letter).order(order_by).preload(preload_items).paginate(per_page: per_page, page: page)
    end

    def filter_condition(state, letter)
      chainable_result = case state
        when "verified", "unverified"
          where(deleted: false, active: state.eql?("verified"), deleted_at: nil, blocked: false)
        when "deleted", "all"
          # delta: true - do not load forgotten users anywhere
          where(deleted: state.eql?("deleted"), deleted_at: nil, blocked: false, delta: true)
        when "blocked"
          where([ '((blocked = ? and blocked_at <= ?) or (deleted = ? and  deleted_at <= ?)) and delta = true and whitelisted = false ',
            true, (Time.now + 5.days).to_fs(:db), true, (Time.now + 5.days).to_fs(:db) ])
        when "vip_user"
          where(deleted: false, vip_user: true, deleted_at: nil, blocked: false)
        else
          raise BadRequestException.new(fallback_location: Rails.application.routes.url_helpers.itil_requesters_path)
      end
      letter.present? ? chainable_result.where(["name like ?", "#{letter}%"]) : chainable_result
    end

    def find_by_email_or_name(value)
      if value =~ /(\b[-a-zA-Z0-9.'’_%+]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,4}\b)/
        find_by(email: value)
      else
        find_by_name(value)
      end
    end

    def find_by_an_unique_id(options = {})
      options.delete_if { |key, value| value.blank? }

      # return self.find(options[:id]) if options.key?(:id)
      return UserEmail.user_for_email(options[:email]) if options.key?(:email)
      return find_by(external_id: options[:external_id]) if options.key?(:external_id)
      return find_by(phone: options[:phone]) if options.key?(:phone)
    end

    def update_posts_count
      self.class.update_posts_count id
    end

    def update_posts_count(id)
      User.where(id: id).update(posts_count: Post.where(user_id: id, published: true).count(:id))
    end

    def current
      Thread.current[:user]
    end

    def current=(obj)
      raise(ArgumentError, "Expected '#{self}', got #{obj.class.name}") unless (obj.is_a?(self) || obj.nil?)
      Thread.current[:user] = obj
    end

    def reset_current
      Thread.current[:user] = nil
    end
    alias_method :reset_current_user, :reset_current

    # Used by API V2
    def contact_filter(contact_filter)
      contact_tab_filters.merge({
        blocked: {
          conditions: [ '((blocked = true and blocked_at < ?) or (deleted = true and deleted_at < ?)) and whitelisted = false', (Time.now.utc + 5.days).to_fs(:db), (Time.now.utc + 5.days).to_fs(:db) ]
        },
        email: {
          joins: :user_emails,
          # It is guranteed that all contacts in FD have atleast one entry in user_emails table.
          conditions: { user_emails: { email: contact_filter.email }}
        },
        phone: {
          conditions: { phone: contact_filter.phone }
        },
        mobile: {
          conditions: { mobile: contact_filter.mobile }
        },
        external_id: {
          conditions: { external_id: contact_filter.external_id }
        },
        has_logged_in: {
          conditions: { active: true }
        },
        has_not_logged_in: {
          conditions: { active: false }
        }
      })
    end

    def contact_tab_filters
      if Current.private_api?
        # During forget contact, deleted is marked true, so, to exclude forgotten contacts, delta check is needed for deleted condition
        {
          all: { conditions: { deleted: false, blocked: false, deleted_at: nil } },
          deleted: { conditions: { deleted: true, blocked: false, delta: true, string_uc04: nil, deleted_at: nil } },
          vip_user: { conditions: { deleted: false, vip_user: true, blocked: false, deleted_at: nil } },
          verified: { conditions: { deleted: false, active: true, blocked: false, deleted_at: nil } },
          unverified: { conditions: { deleted: false, active: false, blocked: false, deleted_at: nil } }
        }
      else
        {
          all: { conditions: { deleted: false, blocked: false } },
          deleted: { conditions: { deleted: true } },
          vip_user: { conditions: { deleted: false, vip_user: true } },
          verified: { conditions: { deleted: false, active: true } },
          unverified: { conditions: { deleted: false, active: false } }
        }
      end
    end

    ## Lookup Handling starts

    def lookup_choices_for(search_string, conditions, persona, include_workspace = false)
      lookup_search(search_string, conditions, persona)&.map do |user|
        result = { id: user.id, value: CGI.unescapeHTML(user.name_details), email: user.email, name: CGI.unescapeHTML(user.name)}
        result[:belongs_to_workspaces] = build_workspace_object(user.workspace_users.pluck(:workspace_id)) if include_workspace
        result
      end
    end

    def format_lookup_display(object, options = {})
      return object.try(:name_details, options) if options[:lookup_usr_resp_with_email]
      object.try(:deactivated_name)
    end

    # key shouldn't be ending with '_id'
    def translated_key(key)
      case key.to_sym
      when :requesters
        Account.current.msp_enabled? ? I18n.t("#{I18N_PREFIX_DS}#{key}_msp") : CustomTranslate.by_strategy("#{I18N_PREFIX_DS}#{key}")
      when :agents, :all_users
        I18n.t("#{I18N_PREFIX_DS}#{key}")
      when :department
        Account.current.msp_enabled? ? I18n.t("#{I18N_PREFIX_COND}#{key}_msp") : I18n.t("#{I18N_PREFIX_COND}#{key}")
      when :requester_group
        Account.current.msp_enabled? ? I18n.t("#{I18N_PREFIX_COND}#{key}_msp") : CustomTranslate.by_strategy("#{I18N_PREFIX_COND}#{key}")
      else
        I18n.t("#{I18N_PREFIX_COND}#{key}")
      end
    end

    def join_for
      {
        department_id: :department_users,
        agent_group_id: :agent_groups,
        requester_group_id: :requester_group_mappings
      }
    end

    def condition_name_mappings(query_type = nil)
      query_type.eql?(:freshquery) ? {'department_id' => 'department_ids', 'requester_group_id' => 'requester_group_ids', 'agent_group_id' => 'agent_group_ids'}
      : {'department_id' => 'itil_department_users.department_id', 'requester_group_id' => 'group_id', 'agent_group_id' => 'group_id'}
    end

    def lookup_clause(conditions, persona, options = {})
      if !persona.eql?(:agents) && Account.current.msp_enabled? && !User.current.agent?
        where_clause = fetch_where_clause(conditions, persona)
        case persona
        when :requesters
          where_clause << sanitize(['helpdesk_agent=0 AND itil_department_users.department_id IN (?)', User.current.department_ids])
          join_clause = (fetch_join_clause(conditions, persona) + [:department_users]).uniq
        when :all_users
          where_clause << sanitize(['((helpdesk_agent=0 AND itil_department_users.department_id IN (?)) or helpdesk_agent=1)', User.current.department_ids])
          join_clause = "LEFT JOIN itil_department_users ON users.id = itil_department_users.user_id"
        end
        scoper = options.try(:[], :only_active) ? lookup_scoper.visible : lookup_scoper
        scoper.where(account_id: Account.current.id).joins(join_clause).where(where_clause.join(' and ')).distinct.select(select_only)
      else
        options.try(:[], :only_active) ? super.visible : super # in lookup search/new value assignment we're allowing only active users but to show existing field value we're allowing all users
      end
    end

    def lookup_scoper(persona = nil)
      scoper =  case persona
                when :requesters
                  contacts
                when :agents
                  technicians
                else
                  all
                end
      scoper.where('user_role IS NULL').or(User.non_system_and_guest_users)
    end

    def lookup_search_scoper(persona = nil)
      return if persona == nil
      agent_conditions = [' helpdesk_agent: true ']
      return agent_conditions if persona == :agents
      requester_conditions = [" helpdesk_agent: false and (user_role: NULL or user_role: #{User::USER_TYPE_CODE[:system_user]}) "]
      query = msp_scope || []
      requester_conditions = requester_conditions.push(" (#{query.join('or')}) ") if query.present?
      return requester_conditions if persona == :requesters
      return unless persona == :all_users
      if query.present?
        all_users_scope = agent_conditions.push(" (#{requester_conditions.join('and')}) ")
        return [" (#{all_users_scope.join('or')}) "]
      end
      [" (user_role: NULL or user_role: #{User::USER_TYPE_CODE[:system_user]}) "]
    end

    def msp_scope
      return unless Account.current.msp_enabled? && !User.current.agent?
      msp_query = User.current.department_ids.each_with_object([]) do |dept_id, query|
        query.push(" department_ids: #{dept_id} ")
      end
      # Shouldn't load any requesters in choices for requesters without any department assigned in a MSP account.
      msp_query.empty? ? [' department_ids: -1 '] : msp_query
    end

    ## Lookup Handling ends

    # protected :find_by_email_or_name, :find_by_an_unique_id
  end

  def make_current
    Thread.current[:user] = self
  end

  def current?
    !Thread.current[:user].nil? && self.id == Thread.current[:user].id
  end

  # [COMPANY_CHECK] - do we need these? company will fail
  def client_manager=(checked)
    if customer?
      self.privileges = (checked == "true" && company ) ? Role.privileges_mask([:client_manager]) : "0"
    end
  end

  def client_manager
    # avoid setting privileges to 0
  end

  def chk_email_validation?
    (is_not_deleted? and email.present? and (external_id.blank? || email.present?) and (phone.blank? || email.present?) and (mobile.blank? || email.present?)) and (login_name.nil? || email.present?)
  end

  def is_real_customer?
    customer? and !system_user?
  end

  def email_required?
    is_not_deleted? and external_id.blank? and phone.blank? and mobile.blank?
  end

  def add_tag(tag)
    # Tag the users if he is not already tagged
    self.tags.push tag unless tag.blank? or self.tagged?(tag.id)
  end

  def parent_id
    string_uc04.to_i
  end

  def parent_id?
    !parent_id.zero?
  end

  def parent_id=(p_id)
    self.string_uc04 = p_id.to_s
  end

  def tag_names= updated_tag_names
    unless updated_tag_names.nil? # Check only nil so that empty string will remove all the tags.
      new_tags = []
      matched_tags = []
      updated_tag_names.split(",").each do |updated_tag_name|
        updated_tag_name.strip!
        next if new_tags.any? { |new_tag| new_tag.name.casecmp(updated_tag_name) == 0 }
        if account.tags_from_cache.detect { |current_tag| current_tag.casecmp(updated_tag_name) == 0 }
          matched_tags.push(updated_tag_name)
        else
          new_tags.push(Helpdesk::Tag.new(name: updated_tag_name, account_id: self.account.id))
        end
      end
      matched_tags = self.account.tags.where(name: matched_tags)
      self.tags = new_tags.concat(matched_tags)
    end
  end

  def tag_names
    tags.collect { |tag| tag.name }.join(', ')
  end

  def ws_global_access?(privilege)
    user_workspaces(privilege).collect(&:display_id).include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
  end

  # The objective of this method is to return the list of workspace model objects the user has access to for the list of privileges - [:create_changes, :manage_change_templates].
  def user_workspaces_for_privileges(privileges, include_global_workspace = false, options = {})
    privileges.each_with_object([]) do |privilege, workspaces|
      workspaces.push(*(include_global_workspace ? user_workspaces(privilege.to_sym, options) : user_workspaces_exclude_global(privilege.to_sym, options)))
    end.uniq
  end

  def user_workspace_display_ids_for_privileges(privileges, include_global_workspace = false, options = {})
    user_workspaces_for_privileges(privileges, include_global_workspace, options).map(&:display_id)
  end

  def user_accessible_workspace_for_privileges(workspace_id, privileges, include_global_workspace = false)
    user_workspaces_for_privileges(privileges, include_global_workspace).detect { |workspace| workspace.display_id == workspace_id }
  end

  def user_workspace_ids(privilege)
    user_workspaces(privilege).map(&:display_id)
  end

  # method to get workspaces user has access to.
  # never change the return statement; has impacts @ Workspace.get_workspaces
  # handles the new privileges that are part of the privilege splitup also.
  def user_workspaces(privilege, options = {})
    privilege_to_use = resolve_splitted_privilege(privilege)
    return @user_workspaces[privilege_to_use] if @user_workspaces&.key?(privilege_to_use)

    @user_workspaces ||= {}
    @user_workspaces[privilege_to_use] = user_ws(privilege_to_use, true, options)
    @user_workspaces[privilege_to_use]
  end

  # never change the return statement; has impacts @ Workspace.get_workspaces
  def user_workspaces_exclude_global(privilege, options = {})
    return @user_workspaces_exclude_global[privilege] if @user_workspaces_exclude_global&.key?(privilege)
    @user_workspaces_exclude_global ||= {}
    @user_workspaces_exclude_global[privilege] = user_ws(privilege, false, options)
    @user_workspaces_exclude_global[privilege]
  end

  def user_ws(privilege, include_global, options = {}) # Todo: Need to revisit this method - only display_ids is expected
    workspace_ids = privileged_workspaces_cache(privilege) || []
    workspace_ids = workspace_ids.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_i) ? (include_global ? Account.current.workspaces_from_cache.map(&:display_id) : Account.current.workspaces_from_cache.select { |ws| ws.visible? }.map(&:display_id)) : workspace_ids
    workspace_ids = workspace_ids - unaccessible_workspace_ids_to_user
    workspace_ids = (workspace_ids & Account.current.workspaces.active_workspaces.map(&:display_id) ) if options[:only_active_workspaces]
    return Account.current.workspaces.all_workspaces.where(display_id: workspace_ids).order_by(options[:order_by], options[:order_direction] || "asc")
  end

  def tagged?(tag_id)
    unless tag_id.blank?
      # To avoid DB query.
      tags.each do |tag|
        return true if tag.id == tag_id
      end
      # Check the tag_uses that are not yet committed in the DB, if any
      tag_uses.each do |tag_use|
        return true if tag_use.tag_id == tag_id
      end
    end
    return false
  end

	def available_number
		phone.blank? ? mobile : phone
	end

  def update(params) # Overriding to normalize params at one place
    normalize_tags(params)
    super(params)
  end

  def update!(params)
    normalize_tags(params)
    super(params)
  end

  def signup!(params, portal = nil)
    UserCreateService.new({user_params: params[:user], portal: portal}).call
  end

# rubocop:enable Metrics/CyclomaticComplexity, Metrics/PerceivedComplexity

def enqueue_activation_email(email_config = nil, portal = nil, options = {})
    return if deleted || system_user?
    begin
      portal.make_current if portal
      if self.language.nil?
        email_type = active_freshid_user? ? :deliver_user_invitation! : :deliver_activation_instructions!
        args = active_freshid_user? ? [portal] : [ portal, false, email_config]
        send_later_with_sidekiq(email_type, 5.minutes.from_now, *args)
      else
        active_freshid_user? ? deliver_user_invitation! : deliver_activation_instructions!(portal, false, email_config, options)
      end
    rescue => e
      Rails.logger.error("Activation Email Enque :: #{e.message}")
      return nil
    end
  end

# Used by API V2
def create_contact!(params, agent_or_not = false)
    self.avatar = self.avatar
    self.active = params["active"] if params["active"]
    self.helpdesk_agent = agent_or_not
    generate_customer_privileges(params)
    return false unless save_without_session_maintenance
    if (!self.deleted and !self.email.blank?)
      portal = nil
      force_notification = false
      args = active_freshid_user? ? [] : [ portal, force_notification ]
      if Thread.current["notifications_#{account_id}"].nil?
        email_type = active_freshid_user? ? :deliver_user_invitation! : :deliver_activation_instructions!
        send_later_with_sidekiq(email_type, 2.minutes.from_now, *args)
      else
        active_freshid_user? ? deliver_user_invitation! : deliver_activation_instructions!(*args)
      end
    end
    true
  end

  # This scope is currently used only for failure searches through ES for contact_merge search

  scope :matching_users_from, lambda { |search|
    sanitized_search = "%#{sanitize_sql_like(search)}%"
    select("users.id, users.name, users.account_id, #{User.parent_id}, #{User.freshid_user_id}, users.email, GROUP_CONCAT(user_emails.email) as `additional_email`,
      phone, mobile, job_title, customer_id, users.deleted, users.helpdesk_agent, delta")
    .joins("left join user_emails on user_emails.user_id=users.id and user_emails.account_id = users.account_id")
    .where("(coalesce(concat(users.name,' ',#{User.last_name}), users.name) like ? or user_emails.email like ?) and deleted = 0", sanitized_search, sanitized_search)
    .group("users.id")
  }

  scope :matching_users_across_all_workspaces, lambda { |search|
    matching_users_from(search).select("workspaces.display_id, workspaces.name as workspace_name")
    .joins("inner join workspace_users on workspace_users.user_id = users.id and workspace_users.account_id = users.account_id")
    .joins("left join workspaces on workspaces.id = workspace_users.workspace_id and workspaces.account_id = users.account_id")
    .includes(:member_workspaces)
    .group("workspaces.display_id, workspaces.name")
  }

  scope :not_in, lambda { |source|
    where("users.id <> #{source.id}")
  }
  def can_edit_agent?(agent)
    !(agent.user.deleted? || (agent.user.privilege?(:manage_account) && !self.privilege?(:manage_account)))
  end

  # to reactivate agent with manage_account, the current_user must also have manage_account
  def can_edit_deleted_agent?(agent_obj)
    !(agent_obj.user.privilege?(:manage_account) && !self.privilege?(:manage_account))
  end

  def signup(portal = nil)
    return false unless save_without_session_maintenance
    if !deleted and email.present?
      if account.multiple_portals_itsm_enabled?
        activation_portal = ::PortalSelector.resolve_current(self, portal).portal
        deliver_activation_instructions!(activation_portal, false) if activation_portal
      else
        deliver_activation_instructions!(portal, false)
      end
    end
    true
  end

  def active?
    active
  end

  def has_email?
    !self.email.blank?
  end

  def activate!(params)
    self.active = true
    self.is_verified = true
    self.password = params[:user][:password]
    self.password_confirmation = params[:user][:password_confirmation]
    self.assign_attributes(params[:user].slice(*Agent::AGENT_FRESHID_FIELDS))
    assign_attributes(params[:user].slice(*Agent::AGENT_FRESHID_ADDITION_V2_FIELDS)) if Account.current.freshid_org_v2_enabled?
    self.active_will_change! # Setting this to ensure that active_changed? cases will be passed in case of freshid
    # self.user_emails.first.update({:verified => true}) unless self.user_emails.blank?
    # self.openid_identifier = params[:user][:openid_identifier]
    save
  end

  def exist_in_db?
    !(id.blank?)
  end

  def has_no_credentials?
    password_policy_not_present? if self.crypted_password_changed?
    # self.crypted_password.blank? && active? && !multiple_portal_check && !deleted && self.authorizations.empty? && self.external_id.blank?

  end

  def first_name(strip: false)
    strip ? read_attribute(:name).strip : read_attribute(:name)
  end

  def last_name
    read_attribute(User.last_name)
  end

  def name=(val)
    if !(val.blank?)
      self.first_name, self.last_name = split_name(val) # sanitization happens in respective methods
    end
  end

  def split_name(val)
    name_component = Namae::Name.parse(val)
    first_name, last_name = val, nil
    if name_component[:given].present?
      f_name, m_name, l_name = name_component[:given], name_component[:nick] || name_component[:particle], name_component[:family]
      suffix = name_component[:suffix]

      first_name = "#{f_name} #{m_name}".strip
      last_name = "#{l_name} #{suffix}".strip

      first_name = first_name || name_component[:appellation] || name_component[:title] || "" # To handle names like "Mrs Gaffney"
    end
    return first_name, last_name
  end

  # Savage_beast changes start here
  def agent?
    helpdesk_agent
  end
  alias :is_agent :agent?

  def business_agent?
    agent? && agent&.business_agent?
  end

  def business_team_addon_agent?
    # @here itsm referes the coud type
    business_agent? && !account.esm_cloud_type?
  end

  def it_agent?
    agent? && agent.it_agent?
  end

  def customer?
    !agent?
  end
  alias :is_customer :customer?

  def requester_with_pm_access?
    customer? && pm_access? && Account.current.fr_pm_enabled?
  end

  def occassional_agent_without_daypass?
    occasional_agent? && !day_pass_granted_on
  end

  def member_workspace_ids
    member_workspaces.pluck(:workspace_id).presence || [Workspace::PRIMARY_WORKSPACE_DISPLAY_ID]
  end

  def check_pass_granted_or_available
    day_pass_granted_on ? true : Account.current.day_pass_config.are_passes_available?
  end

  def requester_with_workload_access?
    Account.current.workload_management_enabled? && manage_own_workload? && customer?
  end

  def pm_access?
    privilege?(:view_projects, nil, options: {check_for_any_workspace: true}) || privilege?(:manage_all_projects, nil, options: {check_for_any_workspace: true}) || privilege?(:work_on_projects, nil, options: {check_for_any_workspace: true}) || privilege?(:manage_own_projects, nil, options: {check_for_any_workspace: true})
  end

  def manage_own_workload?
    privilege?(:manage_tickets, nil, options: {check_for_any_workspace: true}) || privilege?(:view_problems, nil, options: {check_for_any_workspace: true}) || privilege?(:view_changes, nil, options: {check_for_any_workspace: true}) || privilege?(:view_releases, nil, options: {check_for_any_workspace: true}) || privilege?(:view_projects, nil, options: {check_for_any_workspace: true})
  end

  def manage_members_workload?
    manage_project_members_workload? || manage_group_members_workload?
  end

  def manage_group_members_workload?
    privilege?(:manage_group_members_workload, nil, options: {check_for_any_workspace: true})
  end

  def manage_project_members_workload?
    privilege?(:manage_project_members_workload, nil, options: {check_for_any_workspace: true})
  end

  def manage_work_schedule_privilege?
    Account.current.itsm_agent_availability? ? privilege?(:manage_agent_workschedule, nil,  options: { workspace_id: Workspace.current&.display_id }) : true
  end

  def manage_workload_configs_privilege?
    Account.current.route_iq_enabled? ? privilege?(:manage_agent_load, nil,  options: { workspace_id: Workspace.current&.display_id }) : true
  end

  def access_new_gen_pm?
    Account.current.fr_pm_enabled? && pm_access?
  end

  def deactivated_agent?
    agent? && deleted?
  end

  def deactivated_requester?
    customer? && deactivated_user?
  end

  def deactivated_user?
    !forgotten? && deleted?
  end

  def deactivated_name
    deactivated_user? ? "#{name} (#{I18n.t("js_translations.deactivation.deactivated")})" : name_with_suffix
  end

  def deactivated_name_without_suffix_name
    deactivated_user? ? "#{name} (#{I18n.t("js_translations.deactivation.deactivated")})" : name
  end

  def deactivated_name_with_crown
    vip_user  ? "#{deactivated_name}<i class='ficon-crown vip-crown tooltip' title= '#{I18n.t('itil.requesters.vip_user')}'></i>" : deactivated_name
  end

  def deactivated_name_with_crown_without_suffix
    vip_user  ? "#{deactivated_name_without_suffix_name}<i class='ficon-crown vip-crown tooltip' title= '#{I18n.t('itil.requesters.vip_user')}'></i>" : deactivated_name_without_suffix_name
  end

  def display_name_with_crown
    vip_user  ? "#{display_name}<i class='ficon-crown vip-crown tooltip' title= '#{I18n.t('itil.requesters.vip_user')}'></i>" : display_name
  end

  def guest_user_name
    guest_user? ? "#{name} (#{I18n.t("itil.requesters.guest_user")})" : name
  end

  # Used in mobile
  def is_client_manager?
    self.privilege?(:client_manager)
  end
  alias_method :is_client_manager, :is_client_manager?

  def can_assume?(user)
    # if assumed_user has account level roles, then the current user needs to have assume_agent_identity, at account level
    # if assumed_user belongs to any workspaces, current user must have assume_agent_identity permission in all the workspaces that the user is part of
    # => Not himself
    # => User is not deleted
    # => And the user does not have any admin privileges (He is an agent)
    # => And user who has view_admin (for view_contacts) but not any other privilege under admin
    # => removing manage_canned_response to allow current user to assume identity of a user having manage_canned_response privilege
    if user.customer?
      return true if !((user == self) or user.deleted?)
      return false
    end
    return false if business_agent? && user.it_agent?
    is_current_user_account_level = privilege?(:assume_agent_identity, nil, options: {account_level_access: true })
    assumed_users_workspace_ids = user.workspace_privileges_from_cache.keys
    if user.account_level_roles?
      return false unless is_current_user_account_level
    else
      assumed_users_workspace_ids -= [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
    end
    current_user_permissible_workspaces = user_workspaces(:assume_agent_identity)&.map(&:display_id)
    return false if (assumed_users_workspace_ids - current_user_permissible_workspaces).present?
    !((user == self) or user.deleted? or admin_priv?(user) or (user.agent? && user.groups.where(restricted: true).exists?))
  end

  def account_level_roles?
    user_roles.where(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID).exists?
  end

  def api_assumable?
    !deleted? && privilege?(:helpdesk_actions)
  end

  def first_login?
    login_count <= 2
  end

  # Savage_beast changes end here
  # #Authorization copy starts here
  def name_details(options = {}) # changed name_email to name_details
    # options[:non_transformed] can be passed to return "First Name Last Name <Email>" without any deactivated or ME or VIP icon
    final_name_details = options[:non_transformed] ? name : deactivated_name
    return "#{final_name_details} <#{email}>" if email.present?
    return "#{final_name_details} (#{phone})" if phone.present?
    return "#{final_name_details} (#{mobile})" if mobile.present?
    final_name_details
  end

  def search_data(show_avatar = false, include_options = {})
    if user_emails.present?
      user_emails.map do |x|
        build_user_search_details(show_avatar, include_options).merge(
          { details: "#{name} <#{x.email}>", value: deactivated_name, email: x.email })
      end
    else
      [ build_user_search_details(show_avatar, include_options).merge({ details: name_details, value: name, email: email }) ]
    end
  end

  # Builds the user details hash for the search results.
  # @return [Hash] A hash containing user details.
  def build_user_search_details(show_avatar, include_options)
    user_data = {
      id: id,
      phone: phone,
      mobile: mobile,
      deleted: deactivated_user?,
      helpdesk_agent: agent?,
      forgotten: forgotten?
    }
    user_data[:avatar_url] = avatar_url if show_avatar
    user_data[:workspaces] = user_search_workspace_details if include_options[:workspaces]
    user_data[:license_type] = agent.license_type if include_options[:license_type] && agent?
    user_data
  end

  # @return [Array<Hash>] An array of hashes containing workspace details for the user.
  def user_search_workspace_details
    @cached_user_search_ws_details ||= member_workspaces.map do
      |workspace| { id: workspace.display_id, name: workspace.name }
    end
  end

  # #Authorization copy ends here

  def url_protocol
    return account.ssl_enabled? ? 'https' : 'http' if account.main_portal_from_cache.portal_url.blank?
    account.main_portal_from_cache.ssl_enabled? ? 'https' : 'http'
  end

  def to_s
    name.blank? ? email : name
  end
  alias_method :display_name, :to_s

  def to_liquid
    @user_drop ||= UserDrop.new self
  end

  def emails
    user_emails.present? ? user_emails.map(&:email) : user_emails.reload.map(&:email) # while creating the user it will not load association so reload forces a fresh query to the database to retrieve the associated UserEmail records.
  end

  def secondary_emails
    secondary_user_emails.map(&:email).join(', ')
  end

  def is_not_deleted?
    !self.deleted
  end

  def occasional_agent?
    agent && agent.occasional
  end

  def day_pass_granted_on(start_time = DayPassUsage.start_time) # Revisit..
    day_pass_usages.on_the_day(start_time).first
  end

  def spam?
    deleted && !deleted_at.nil?
  end

  def get_info
    (email) || (external_id) || (name)
  end

  def email_domain(email_address = email)
    email_address.split('@').last.downcase
  end

  def can_view_all_tickets?
    return false if (account.workspaces_from_cache.select { |ws| ws.visible? }.map(&:display_id) - user_workspaces(:manage_tickets).map(&:display_id)).present?
    return false if workspace_privileges.exclude_archived_ws.non_global.any? { |workspace_privilege| !workspace_privilege.all_tickets_permission }
    true
  end

  def accessible_groups(privilege)
    # Return all group ids - For which the user has the privilege
    group_ids = []
    workspace_privileges.exclude_archived_ws.non_global.each do |workspace_privilege|
      user_priv = workspace_privilege.privileges_adv
      # If user has access across all groups, returns all groups in the workspace else returns the groups mentioned in role assignment of the user.
      if has_access?(user_priv[:gl], privilege)
        group_ids << workspace_privilege.workspace.groups_from_cache&.map(&:id)
      else
        group_ids << workspace_agent_group_mapping[workspace_privilege.workspace_id]&.map(&:group_id) if has_access?(user_priv[:all_g], privilege)
        group_ids << privilege_groups_from_cache_esm.dig(privilege, workspace_privilege.workspace_id) if has_access?(user_priv[:spec_g], privilege)
      end
    end
    group_ids.flatten.uniq - unaccessible_group_ids_to_user
  end

  def privileged_groups(privilege, user_priv = nil, workspace_id = nil)
    # Hack till privileged_groups method calling is changed across all places, then feature check alone can be added
    user_priv.present? ? privileged_groups_esm(privilege, user_priv, workspace_id) : privileged_groups_esm_for_workspace(privilege, workspace_id)
  end

  def privileged_groups_esm_for_workspace(privilege, workspace_id)
    groups = []
    workspace_id = privileged_workspace_from_cache[privilege] if workspace_id.nil?
    workspace_privileges.where(workspace_id: workspace_id).find_each do |wp|
      groups += privileged_groups_esm(privilege, wp.privileges_adv, wp.workspace_id)
    end
    groups
  end

  def privileged_groups_esm(privilege, user_priv = nil, workspace_id = nil)
    if !has_access?(user_priv[:all_g], privilege) && account.advanced_access_control_enabled? && !user_priv[:spec_g].eql?('0')
      privilege_groups_from_cache_esm.dig(privilege, workspace_id) || []
    else
      workspace_agent_group_mapping[workspace_id]&.map(&:group_id) || []
    end
  end

  def workspace_agent_group_mapping
    @workspace_agent_group_mapping ||= agent_groups.each_with_object({}) do |agent_group, mapping|
      WorkspaceStrategies::Helpers::UserRole.fetch('allowed_workspaces', workspace_id: agent_group.workspace_id).each do |workspace_id|
        mapping[workspace_id] ||= []
        mapping[workspace_id] << agent_group
      end
    end
  end

  def agent_groups_of_workspace(workspace_id)
    workspace_agent_group_mapping[workspace_id] || []
  end

  # User#privileged_workspaces_groups_by_scope return format
  # {
  #   all: {ws: [1,2]},
  #   group: {ws: [3,4], gp:[1,2]},
  #   assigned: {ws: [5,6]}
  # }
  def privileged_workspaces_groups_by_scope(module_name, privilege)
    ws_ids = privileged_workspace_from_cache[privilege] || []
    workspace_privileges.where(workspace_id: ws_ids).each_with_object({}) do |ws_priv, scope_ws_ids|
      scope =
        if block_given?
          yield(ws_priv, module_name, privilege)
        else
          ws_priv.find_scope(module_name, true, privilege)
        end
      next if WorkspaceStrategies::Helpers::User.fetch('skip_nil_scope?', scope)
      scope_ws_ids[scope] ||= {}
      scope_ws_ids[scope][:ws] ||= []
      scope_ws_ids[scope][:ws].concat(WorkspaceStrategies::Helpers::UserRole.fetch('allowed_workspaces', workspace_id: ws_priv.workspace_id))

      if scope =~ /group/
        grps = privileged_groups(privilege, ws_priv.privileges_adv, ws_priv.workspace_id)
        scope_ws_ids[scope][:gp] ||= [0]
        scope_ws_ids[scope][:gp].concat(grps)
      end
    end
  end

  def can_manage_solutions?
    agent? && privilege?(:manage_solutions, nil, options: { account_level_access: true })
  end

  def can_view_all_solutions?
    privilege?(:view_solutions) && agent.all_solutions_permission
  end

  def can_fulfill_service_request?
    self.agent? && self.privilege?(:manage_tickets) && self.privilege?(:manage_ci)
  end

  # rubocop:disable Naming/PredicateName
  def has_ticket_permission?(ticket)
    privilege?(:manage_tickets, ticket, options: { workspace_id: ticket.workspace_id }) or ticket.oncall_responder?(User.current)
  end
  # rubocop:enable Naming/PredicateName

  def can_edit_ticket?(ticket)
    ticket.requester_id == id || (agent? && has_ticket_permission?(ticket) && privilege?(:edit_ticket_properties))
  end

  def permissible_asset?(asset, privilege = :view_ci)
    privilege?(privilege, asset)
  end

  def update_ci_type?
    privilege?(:manage_configuration_settings, nil, options: { account_level_access: true })
  end

  def can_view_all_assets?
    agent&.all_assets_permission
  end

  def asset_scope_defined?
    (agent&.group_assets_permission || agent&.all_assets_permission)
  end

  def has_asset_permission? asset
    privilege?(:view_ci, asset, options: { workspace_id: asset&.workspace_id })
  end

  def can_work_or_manage_projects?
    privilege?(:work_on_projects) || privilege?(:manage_own_projects) || privilege?(:manage_all_projects)
  end

  # Contracts ACL - start
  def can_view_all_contracts?
    self.privilege?(:view_contracts) && (self.agent? && agent.all_contracts_permission)
  end

  def group_contract_permission
    self.privilege?(:view_contracts) && agent.group_contracts_permission
  end

  def contract_scope_defined?
    (agent.group_contracts_permission || agent.all_contracts_permission)
  end

  def has_contract_permission? contract
    privilege?(:view_contracts, contract, options: { workspace_id: contract&.workspace&.display_id })
  end
  # Contracts ACL - end

  # For a customer we need to check if he is the requester of the ticket
  # Or if he is allowed to view tickets from his company
  def has_customer_ticket_permission?(ticket)
    has_permission = ticket && (ticket.requester_id == id || ticket_department_access?(ticket) || shared_ticket?(ticket) || ticket_workspace_access?(ticket))
    secret_group_or_has_group_access(ticket, has_permission)
  end

  def support_ticket_accessible_without_share?(ticket)
    has_permission = ticket && (ticket.requester_id == id || ticket_department_access?(ticket) || ticket_workspace_access?(ticket))
    secret_group_or_has_group_access(ticket, has_permission)
  end

  def customer_ticket_reply_permission?(ticket:)
    has_customer_ticket_permission?(ticket) || privilege?(:manage_tickets)
  end

  def ticket_department_access?(ticket)
    return false unless privilege?(:department_head)
    return false unless departments.include?(ticket.department)
    return true if ticket.group_id == nil || !Account.current.secret_groups_enabled?
    unaccessible_group_ids_for_user_or_agent.exclude?(ticket.group_id)
  end

  def ticket_workspace_access?(ticket)
    return false unless privilege?(:ticket_workspace_head)
    workspace_ids.include?(ticket.workspace_id)
  end

  def shared_ticket?(ticket)
    ticket.sharer_subscriptions.where(user_id: id).exists?
  end

  def restricted?
    !can_view_all_tickets?
  end

    # begin methods modified directly here to support ITIL MSP

    def to_xml(options = USER_API_OPTIONS)
      options[:msp_enabled] = Account.current.try(:features_included?, :msp_plugin) unless options.has_key?(:msp_enabled)
      api_options = options[:msp_enabled] ? USER_API_OPTIONS_LEGACY_MSP : USER_API_OPTIONS
      api_options[:methods].push(:workspaces)
      options.delete(:msp_enabled)
      process_api_options api_options, options
      super options do |builder|
        builder.custom_field do
          custom_field.each do |name, value|
            builder.tag!(name, value) unless value.nil?
          end
        end
      end
    end

    def as_json(options = {}, do_not_process_options = false)
      options[:msp_enabled] = Account.current.try(:features_included?, :msp_plugin) unless options.has_key?(:msp_enabled)
      default_options = WorkspaceStrategies::Helpers::User.fetch('api_options', options[:msp_enabled], helpdesk_agent?)
      options.delete(:msp_enabled)
      options = default_options if options.blank?
      process_api_options default_options, options unless do_not_process_options
      super(options)
    end

  # end

  def portal_recent_tickets(limit = 5)
    recent_tickets(limit).from_portal_workspaces
  end

  def recent_tickets(limit = 5)
    recent_tickets = tickets.visible.newest(limit)
    original_user = Thread.current[:original_user_rec]
    return recent_tickets unless account.secret_groups_enabled? && original_user.present?
    unaccessible_group_ids = original_user.unaccessible_group_ids_to_user
    unaccessible_group_ids.insert(0, 0) if unaccessible_group_ids.blank?
    unaccessible_user_or_agent_group_ids = User.current.unaccessible_group_ids_for_user_or_agent
    unaccessible_user_or_agent_group_ids.insert(0, 0) if unaccessible_user_or_agent_group_ids.blank?
    recent_tickets = recent_tickets.where(['(group_id NOT IN (?) OR group_id is NULL) AND (group_id is NULL OR requester_id = ? OR group_id NOT IN (?))', unaccessible_group_ids, User.current.id, unaccessible_user_or_agent_group_ids])
    recent_tickets
  end

  def available_quests
    account.quests.available(self)
  end

  def achieved_quest(quest)
    achieved_quests.find_by(quest_id: quest.id)
  end

  def build_roles_mapping
    roles = []
    msp_client_acl_and_roles_ws_id_deprecation = Account.current.msp_client_acl? && Account.current.msp_roles_ws_id_deprecation?
    group_params = msp_client_acl_and_roles_ws_id_deprecation ? %i[role_id scope] : %i[role_id scope workspace_id]
    workspace_id_select = msp_client_acl_and_roles_ws_id_deprecation ? "GROUP_CONCAT(DISTINCT user_roles.workspace_id SEPARATOR ',') as workspace_ids" : 'user_roles.workspace_id'
    base_scope = user_roles.where.not(workspace_id: [nil, *Account.current.archived_ws_ids_from_cache].uniq)
    grouped_roles = base_scope
                      .group(group_params)
                      .select("user_roles.role_id, user_roles.scope, #{workspace_id_select}, GROUP_CONCAT(DISTINCT user_roles.group_id SEPARATOR ',') as group_ids ")

    grouped_roles.each do |grouped_role|
      role_hash = { role_id: grouped_role.role_id,
                    assignment_scope: User::TOKEN_MAPPING_BY_SCOPE[grouped_role.scope],
                    groups: grouped_role.group_ids&.split(',')&.map(&:to_i) || []
      }
      if account.more_than_one_workspace?
        if msp_client_acl_and_roles_ws_id_deprecation
          role_hash[:workspace_ids] = grouped_role.workspace_ids.split(',').map(&:to_i) || []
        else
          role_hash[:workspace_id] = grouped_role.workspace_id
        end
      end
      roles.push(role_hash)
    end
    roles
  end

  def workspace_mappings
    WorkspaceStrategies::Helpers::User.fetch('workspace_mappings', workspace_privileges: workspace_privileges)
  end

  def allowed_workspaces
    WorkspaceStrategies::Helpers::MarketplaceApps.fetch('allowed_workspaces', self)
  end

  def allowed_workspace_ids
    allowed_workspaces.map(&:display_id)
  end

  def badge_awarded_at(quest)
    achieved_quest(quest).updated_at
  end

  def reset_primary_email primary
    new_primary = self.user_emails.find(primary.to_i)
    if new_primary
      self.user_emails.update_all(:primary_role => false)
      new_primary.update(primary_role: true)
    end
    return true
  end

  def make_customer(opts = {})
    return true if customer?
    was_helpdesk_agent = helpdesk_agent
    user_params = {
      helpdesk_agent: false,
      deleted: false,
      via_forgot: opts.fetch(:via_forgot, false),
    }
    user_params[:user_role] = nil unless system_user?
    user_params[:api_key_enabled] = false if was_helpdesk_agent && api_key_enabled?
    option_params = { report_transfer_params: opts.fetch(:report_transfer_params, nil) }
    self.set_password_expiry({password_expiry_date: (Time.now.utc + FDPasswordPolicy::Constants::GRACE_PERIOD).to_s}, false)
    return unless UserUpdateService.new({ user_params: user_params, user_id: id, options: option_params }).call
    reload_user
    if Account.current&.login_with_alias?
      sync_secondary_emails_from_freshid(email, false)
      save
    end
    deliver_password_reset_instructions!(nil) if freshid_enabled_account?
    if was_helpdesk_agent
      agent.destroy
      email_notification_agents.destroy_all
    end
    subscriptions.destroy_all
    monitorships.destroy_all
    watchers.destroy_all
  end

  def make_agent(args = {})
    ActiveRecord::Base.transaction do
      user_params = {
        deleted_emails: user_emails.to_ary - [primary_email],
        user_emails: [primary_email],
        deleted: false,
        helpdesk_agent: true,
        change_department_head: true,
        remove_pm_license_from_cache: remove_pm_license_from_cache,
        ticket_workspace_head: args[:ticket_workspace_head] || false
      }
      agent_params = {
        occasional: !!args[:occasional],
        license_type:  args[:license_type] || :it_agent
      }
      agent_params[:agent_type] = (args[:agent_type] || Agent.agent_types[:default]) if Account.current.er_fw_support_mode?
      set_password_expiry({ password_expiry_date:
          (Time.now.utc + FDPasswordPolicy::Constants::GRACE_PERIOD).to_s }, false) unless account.freshid_enabled?
      if UserUpdateService.new({ user_params: user_params, agent_params: agent_params, user_id: id }).call
        reload_user
        SidekiqWorker.enqueue(Itil::DeleteAliasesFid, { user_email: email }) if Account.current&.login_with_alias?
        true
      else
        (raise ActiveRecord::Rollback)
      end
    end
  end

  # When user is deleted then user callback will take care of :
  # destroy_user_cabs (as well as agent group), destroy_user_departments, cancel_approvals, remove_reporting_manager
  # When agent groups get destroyed then agent_group_observer will take care of removing agent from round robin list.
  def deactivate_agent!(opts = {})
    return false if customer?
    return true if deactivated_agent?
    Rails.logger.info "Sole group leader agent can't be deactivate: #{id}" and return true if agent.only_leader_groups.present?
    update_params = set_password_nil
    update_params[:api_key_enabled] = false if api_key_enabled?
    return false unless UserUpdateService.new({ user_params: update_params, user_id: id }).call
    post_deactivate_agent_activities(opts)
    return true
  end

  def post_deactivate_agent_activities(opts)
    reload_user
    SidekiqWorker.enqueue(UserDeactivation::AgentDeactivation, { user_id: id, client_ip: Thread.current[:client_ip] })
    set_report_transfer_options(opts[:report_transfer_params]) if opts[:report_transfer_params]
    handle_analytics_callbacks
    Account.current.decr_co_pilot_usage if copilot_abilities_role?
  end

  def copilot_abilities_role?
    account.freddy_copilot_addon? && roles_with_copilot_abilities.present?
  end

  def reload_user
    reload
  end

  def roles_with_copilot_abilities
    user_roles.includes(:role).where('role_id in (?) and workspace_id in (?)', account.copilot_enabled_roles, account.workspaces.visible.map(&:display_id)).group('role_id').map(&:role)
  end

  def make_role_change_flag_true
    @role_change_flag = true
  end

  def can_make_role_change_flag_true?
    reactivating_agent?
  end

  def reactivate_agent!(portal = nil)
    return false if customer?
    return true unless deactivated_agent?
    if Account.current.available_co_pilot_count == 0 && custom_role_copilot_user?
      errors.add(:copilot_limit_breached, I18n.t('agent_import.errors.roles.copilot_limit_breached'))
      return false
    end
    if  business_agent? && ApiUserHelper.business_agent_limit_reached? # TODO: Move to model level validation once code is refractored
      errors.add(:agent_limit, :max_business_agent_reached, max_count: Account.current.subscribed_business_agent_licenses)
      return false
    end
    return false unless UserUpdateService.new({ user_params: { deleted: false }, user_id: id }).call
    reload_user
    agent.update(occasional: true) unless business_team_addon_agent?
    capture_audit_changes_for_privacy({reactivated: true})
    publish_audit_for_privacy(agent)
    send_activation_mail(portal)
    update_copilot_license if copilot_abilities_role?
    resync_user_roles_to_freshid if Account.current.er_rbac_platform_integration?
    resync_user_workspaces_to_freshid if Account.current.er_rbac_platform_integration?
    return true
  end

  # on agent reactivation when there is no copilot license left
  # if agent has only default role we can remove and reactivate, if agent has custom role we need to throw error
  def custom_role_copilot_user?
    copilot_abilities_role? && roles_with_copilot_abilities.reject { |role| role.default }.present?
  end

  def update_copilot_license
    if Account.current.available_co_pilot_count == 0
      default_copilot_role = account.roles.find_by(default: true, name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME)
      user_roles.where(role_id: default_copilot_role.id).destroy_all
      workspace_privileges.each { |wp| wp.save! }
    end
    Account.current.incr_co_pilot_usage
  end

  def deactivate_contact!
    return false if agent?
    return true if deactivated_requester?
    update_params = set_password_nil
    return false unless UserUpdateService.new({ user_params: update_params, user_id: id, options: { generate_customer_privileges: true } }).call
    reload_user
    SidekiqWorker.enqueue(UserDeactivation::RequesterDeactivation, { user_id: id, client_ip: Thread.current[:client_ip]})
    return true
  end

  def reactivate_contact!(portal = nil)
    return false if agent?
    return true unless deactivated_requester?
    return false unless UserUpdateService.new({ user_params: { deleted: false, department_head: false, change_department_head: false }, user_id: id, options: { generate_customer_privileges: true }}).call
    reload_user
    send_activation_mail(portal)
    # capture_audit_changes_for_privacy({reactivated: true})
    # publish_audit_for_privacy(self.agent?)
    return true
  end

  def update_column_with_audit_logs(params_hash)
    # update columns as we can get one or multiple columns in hash
    return unless params_hash.key?(:blocked)
    new_value = params_hash[:blocked]
    return if blocked.eql?(new_value)
    update_columns(params_hash)
    capture_audit_changes_for_privacy({blocked: [!new_value, new_value]})
    publish_audit_for_privacy(self.agent?)
  end

  def set_password_nil
    {
      deleted: true,
      password_salt: nil,
      crypted_password: nil,
      active: false,
      department_head: false,
      change_department_head: false
    }
  end

  def send_activation_mail(portal)
    if has_email? && !active? && !blocked? && !Account.current.is_sandbox?
      if Account.current.multiple_portals_itsm_enabled?
        activation_portal = ::PortalSelector.resolve_current(self, portal).portal
        deliver_activation_instructions!(activation_portal, false, activation_portal&.primary_email_config || Account.current.primary_email_config) if activation_portal
      else
        deliver_activation_instructions!(portal, false, Account.current.primary_email_config)
      end
    end
    sandbox_users_activation_mail if Account.current.has_sandbox?
  end

  def sandbox_users_activation_mail
    Users::ControllerMethods.reactivate_user_in_sandbox(Account.current.sandbox_account_id, email)
  end

  def update_search_index
    # Resque.enqueue(Search::IndexUpdate::UserTickets, { :current_account_id => account_id, :user_id => id })
  end

  def user_time_zone
    self.time_zone
  end

  # IANA timezone string, e.g. time_zone "Chennai" → iana_time_zone "Asia/Kolkata".
  def iana_time_zone
    time_zone = self[:time_zone]
    return nil if time_zone.blank?

    ActiveSupport::TimeZone[time_zone]&.tzinfo&.name || time_zone
  end

  def user_tag
    self.tags
  end

  def custom_form
    (Account.current || account).contact_form # memcache this
  end

  def permissible_field_groups
    field_grp_privileges = [PRIVILEGES[:edit_field_groups].to_s] | [PRIVILEGES[:view_field_groups].to_s]
    Account.current.user_field_groups_from_cache.select { |group| permissible_group_ids(field_grp_privileges).include?(group.id) || group.all_admins? }
  end

  def fetch_viewable_fields
    field_grp_privileges = [PRIVILEGES[:edit_field_groups].to_s] | [PRIVILEGES[:view_field_groups].to_s]
    permissible_fields(field_grp_privileges)
  end

  def fetch_editable_fields
    field_grp_privileges = [PRIVILEGES[:edit_field_groups].to_s]
    permissible_fields(field_grp_privileges)
  end

  def viewable_contact_fields
    fields = fetch_viewable_fields.select { |field| !field.deleted? }
    filter_fields fields, contact_field_conditions
  end

  def viewable_contact_fields_for_own_profile
    fields = custom_form.all_contact_fields.select { |field| field.custom_field? && field.visible_in_agent_portal }
    filter_fields fields, contact_field_conditions
  end

  def editable_contact_fields
    fields = fetch_editable_fields.select { |field| !field.deleted? }
    filter_fields fields, contact_field_conditions
  end

  def editable_contact_fields_for_own_profile
    fields = custom_form.all_contact_fields.select(&:editable_in_agent_portal)
    filter_fields fields, contact_field_conditions
  end

  # Returns fields from field groups for which the user does not have edit access
  # The difference in fields between all contact fields and editable contact fields of the user will give the non-editable contact fields
  def non_editable_contact_field_names
    Account.current.contact_form.all_contact_fields.pluck(:name) - editable_contact_fields.pluck(:name)
  end

  def non_editable_contact_field_names_for_own_profile
    Account.current.contact_form.all_contact_fields.pluck(:name) - editable_contact_fields_for_own_profile.pluck(:name)
  end

  def custom_field_aliases
    if !Account.current.old_sandbox? && custom_form.present?
      fields = custom_form.all_custom_contact_fields
    elsif custom_form.present?
      fields = custom_form.custom_contact_fields
    end
    @custom_field_aliases ||= (custom_form.blank? || account.blank?) ? [] : fields.map(&:name) # custom_form.blank? is for account creation authlogic error
  end

  # Hack to sanitize phone, mobile from api when passed as integer
  def phone=(value)
    value = value.nil? ? value : value.to_s
    write_attribute(:phone, RailsFullSanitizer.sanitize(value.dup))
  end

  def mobile=(value)
    value = value.nil? ? value : value.to_s
    write_attribute(:mobile, RailsFullSanitizer.sanitize(value.dup))
  end
  # Hack ends here

  # failed_login_count increases for each consecutive failed login.
  # See Authlogic::Session::BruteForceProtection and the consecutive_failed_logins_limit config option for more details.
  def update_failed_login_count(valid_pwd, user_name = nil, ip = nil)
    if ActiveRecord::Base.on_replica?
      Sharding.run_on_primary do
        update_count(valid_pwd, user_name, ip)
      end
    else
      update_count(valid_pwd, user_name, ip)
    end
  end

  def iris_jwt_token
    JWT.encode iris_jwt_payload, IrisNotificationsConfig["shared_secret"], IRIS_JWT_ALGO
  end

  def non_viewable_contact_fields
    Account.current.contact_form.all_contact_fields - User.current.viewable_contact_fields
  end

  def set_external_id
    self.external_id = HashUtil.digest_sha512("#{name}::#{Time.now.to_f}")
  end

  def visible_articles
    account.solution_articles.visible_to(self)
  end

  def reset_tokens!
    if freshid_org_v2_enabled_account?
      set_random_password
    else
      reset_persistence_token!
      remove_password_flag(email, account_id)
    end
    reset_perishable_token!
  end

  def last_active
    last_request_at || current_login_at
  end

  def self.get_requesters_count_by_tab(scoper)
    scoper.select("count(if(deleted = false and blocked = false and delta = true and deleted_at is null, 1, null)) as all_count,
      count(if(deleted = false and active = true and deleted_at is null and blocked = false, 1, null)) as verified_count,
      count(if(deleted = false and active = false and deleted_at is null and blocked = false, 1, null)) as unverified_count,
      count(if(deleted = true and blocked = false and delta = true and deleted_at is null and string_uc04 is null, 1, null)) as deleted_count,
      count(if(deleted = false and blocked = false and delta = true and deleted_at is null and vip_user = true, 1, null)) as vip_user_count,
      count(if(((blocked = true and blocked_at <= '%s') or (deleted = true and deleted_at <= '%s')) and delta = true
      and whitelisted = false, 1, null)) as blocked_count"%[(Time.now+5.days).to_fs(:db),(Time.now+5.days).to_fs(:db)])
      .where(account_id: Account.current.id, helpdesk_agent: false, user_role: [nil, User::USER_TYPE_CODE[:guest_user]])
      .first
  end

  def avatar_url_with_expiry(style = "original", default_value = nil, expiry = 300)
    if freshid_org_v2_enabled_account?
      img_size = FRESHID_PROFILE_IMAGE_SIZE_MAP[style.to_sym] || 'LARGE'
      avatar_url = "https://#{account.organisation_domain}/api/v2/users/#{freshid_uuid}/image?variant=#{img_size}"
      if Account.current.emb_modern_ui_switcher? && !classic_ui_enabled?
        theme = (User.current.theme_preference == 'system') ? 'LIGHT' : User.current.theme_preference.upcase
        avatar_url = "https://#{account.organisation_domain}/api/v2/users/#{freshid_uuid}/image?variant=#{img_size}&avatar_theme=#{theme}"
      end
      avatar_url
    else
      # return default_value if avatar not available
      avatar.nil? ? default_value : avatar.expiring_url(style, expiry)
    end
  end

  def admin_task_privilege_in_org_accounts?
    user_email = email
    is_play_god = true
    account = Account.current
    return false if Account.current.organisation.nil?
    msp_org_accounts = Account.current.organisation.org_accounts
    msp_org_accounts.each do |msp_org_account|
      Sharding.select_shard_of(msp_org_account.account_id) do
        Sharding.run_on_replica do
          msp_account = Account.fetch_by_id(msp_org_account.account_id).make_current
          next unless msp_account.multi_account_msp_enabled?
          is_play_god = false unless msp_account.users.find_by(email: user_email)&.privilege?(:admin_tasks)
        end
      end
    end
    account.make_current
    is_play_god
  end

  def fetch_groups_folders
    @agent_grp_ids ||= Account.current.accesses.joins("INNER JOIN group_accesses ON helpdesk_accesses.id = group_accesses.access_id and
                                    helpdesk_accesses.account_id = group_accesses.account_id")
                            .where("accessible_type = ? and group_id in (?)", 'Solution::Folder', agent_groups.map(&:group_id))
                            .pluck(:accessible_id)
  end

  def fetch_requester_groups_folders
    @req_grp_ids ||= Account.current.accesses.joins("INNER JOIN requester_accesses ON helpdesk_accesses.id = requester_accesses.access_id and
                                      helpdesk_accesses.account_id = requester_accesses.account_id")
                            .where("accessible_type = ? and permissible_id in (?) and permissible_type = ?", 'Solution::Folder',
                                   requester_group_mappings.pluck(:group_id), Itil::RequesterAccess::PERMISSIBLE_KEYS_BY_TOKEN[:requester_group])
                            .pluck(:accessible_id)
  end

  def fetch_user_department_folders
    @acc_ids ||= Itil::RequesterAccess.where(permissible_id: department_users.pluck(:department_id), permissible_type: Itil::RequesterAccess::PERMISSIBLE_KEYS_BY_TOKEN[:department]).pluck(:access_id)
    @user_folder_ids ||= Helpdesk::Access.where(id: @acc_ids, accessible_type: 'Solution::Folder').pluck(:accessible_id)
  end

  def workspace_visible_folders
    access_ids = Itil::RequesterAccess.where(
      account_id: account_id,
      permissible_id: workspaces&.map(&:display_id),
      permissible_type: Itil::RequesterAccess::PERMISSIBLE_KEYS_BY_TOKEN[:workspace]
    ).pluck(:access_id)
    Helpdesk::Access.where(id: access_ids,
      accessible_type: 'Solution::Folder'
    ).pluck(:accessible_id)
  end

  def client_accessible_folder_ids
    workspace_ids = agent? ? permissible_workspace_ids : (member_workspace_ids << Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    access_ids = account.workspace_accesses.where(workspace_id: workspace_ids).pluck(:access_id)
    account.accesses.where(id: access_ids, accessible_type: 'Solution::FolderApplicability').pluck(:accessible_id)
  end

  def permissible_workspace_ids
    if Account.current.msp_client_acl?
      workspace_privileges_from_cache.keys
    else
      accessible_workspace_ids
    end
  end

  def accessible_workspace_ids
    workspace_privileges_from_cache.keys.flat_map { |ws_id| WorkspaceStrategies::Helpers::UserRole.fetch(:allowed_workspaces, workspace_id: ws_id) }
  end

  # Used in User blueprint to render custom fields of a user
  def custom_field_hash_v2
    fields = account.contact_form&.all_custom_contact_fields || []
    fields.each_with_object([]) do |cf, arr|
      field_hash = { name: cf.name, column: cf.column_name, label: cf.label, value: custom_field["#{cf.name}"], type: cf.field_type.to_s.sub('custom_', ''), field_visibility: cf.user_field_group.try(:visibility) }
      arr.push(field_hash)
    end
  end

  # To avoid hyperlink injection in name we have replaced dots with spaces in email template FS-24793
  def get_name_for_email
    name.gsub('.', ' ')
  end

  def as_blueprint(view: :support_profile, **options)
    UserBlueprint.render_as_json(self, view: view, **options)
  end

  # overridden magic_columns.rb gem methods to prevent current_login_at and last_login_at getting updated in case of multiple consecutive logins
  def current_login_at=(time)
    # updates current_login at only for first consecutive web login request
    return super unless account.nullify_current_login?
    self[:current_login_at] = time if RequestStore[:web_request] && (current_login_at.nil? || time.nil?) # first simultaneous login || logout
  end

  def last_login_at=(time)
    # Restricting the udpate only during logout now. :login_cout ll be present in changes on every login request
    return super unless account.nullify_current_login?
    self[:last_login_at] = time if RequestStore[:web_request] && !changes.include?(:login_count)
  end
  # magic_column override ends

  # overriding behavior since user_roles can have same role_id in multiple groups in advanaced access control accounts
  # hence duplication the role_ids
  def role_ids
    user_roles.select(:role_id).distinct.pluck(:role_id)
  end

  def active_role_ids
    user_roles.where(account_id: Account.current.id, user_id: User.current.id)
              .where.not(workspace_id: Account.current.archived_ws_ids_from_cache)
              .distinct
              .pluck(:role_id)
  end

  def email_domains
    emails.map { |email| email.split('@').last }
  end

  def using_requester_pm_license?
    customer? ? !(abilities & [:view_projects, :view_manage_project_task_reports]).empty? : false
  end

  def privileges_destroy( callbacks = false, agent_id = nil )
    priv_value = dept_specific_privilege_value
    new_privileges_adv = {}
    workspace_level_priv = {gl: '0', all_g: '0', spec_g: '0', res: '0'}
    SCOPE_MAPPING_KEY_BY_TOKEN.each { |_token, key| new_privileges_adv[key] = ((key == :gl) ? priv_value : '0') }
    update_ws_privileges(callbacks, new_privileges_adv, workspace_level_priv, agent_id)
  end

  # Clears/Updates workspace privileges upon user deletion
  # @param callbacks [Boolean] whether to run callbacks or not.
  # @param new_privileges_adv [Hash] new scoped privileges for global workspace.
  # @param workspace_level_priv [Hash] new scoped privileges for non-global workspaces.
  # @param agent_id [Integer, nil] agent id of destroyed user.
  # If `callbacks` is true, it runs validations and callbacks; otherwise, it updates columns directly.
  # @return [void]
  def update_ws_privileges(callbacks, new_privileges_adv, workspace_level_priv, agent_id = nil)
    workspace_privileges.each do |priv|
      priv.agent_id = agent_id if agent_id
      is_global_ws = priv.workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      priv_attrs_to_update = {
        privileges_adv: is_global_ws ? new_privileges_adv : workspace_level_priv,
        leader: is_global_ws ? priv.leader : false,
        account_id: Account.current.id
      }
      callbacks ? priv.update(priv_attrs_to_update) : priv.update_columns(priv_attrs_to_update)
    end
  end

  def dept_specific_privilege_value
    priv_value_list = []
    priv_value_list << :department_head if department_head?
    priv_value_list << :change_department_head if view_department_changes_in_portal?
    priv_value_list.present? ? Role.privileges_mask(priv_value_list) : '0'
  end

  # this method is to determine the type of access user has to freshrelease
  # possible values are 'none', 'view', 'work' and 'manage'
  def fr_pm_access
    account = Account.current

    freshrelease_present = account.fr_app.present? && (account.features_included?(:freshrelease) || account.features_included?(:fr_project))
    return 'none' if !freshrelease_present

    # if the account has freshrelease v2
    return 'manage' if account.freshid_bundle_id.nil?

    # if the account has new gen pm but no project privileges present
    return 'none' if (abilities & [:manage_all_projects, :manage_own_projects, :work_on_projects, :view_projects]).empty?

    case
    when !(abilities & [:manage_all_projects, :manage_own_projects]).empty?
      # when the user has manage_all_projects or manage_own_projects abilities, user can do all project actions in associations
      'manage'
    when !(abilities & [:work_on_projects]).empty?
      # when user has only work on projects ability, user can create new task and assign it to others. new project creation is NOT ALLOWED for this user.
      'work'
    else
      # when user has only view projects ability, user can create new task but CANNOT assign it to others. new project creation is NOT ALLOWED for this user.
      'view'
    end
  end

  def unaccessible_group_ids_for_user_or_agent
    if customer?
      account.groups_from_cache.select { |group| group.restricted? && group.agent_group? }.map(&:id)
    else
      unaccessible_group_ids_to_user
    end
  end

  def custom_date_iso_fields
    date_fields = {}
    custom_field_values = custom_field
    Account.current.contact_form.all_custom_date_contact_fields.each do |custom_field|
      field_name = custom_field.name
      date_fields["#{field_name}_iso"] = custom_field_values[field_name]
    end
    return date_fields
  end

  def memoised_agent_group_ids
    @memoised_agent_group_ids ||= agent_group_ids
  end

  def get_user_roles
    return ["Account Admin"] if is_account_admin?
    return ["Play God"] if privilege?(:admin_tasks)
    return ["Agent"]
  end

  def can_view_workloads?
    return false if nil? || business_agent?
    Account.current.workload_management? && manage_own_workload?
  end

  def workload_privileges
    return CommonConstants::WORKLOAD_MANAGEMENT_USER_ROLE[1] if can_view_workloads? && ( privilege?(:manage_project_members_workload) || privilege?(:manage_group_members_workload) )
    return CommonConstants::WORKLOAD_MANAGEMENT_USER_ROLE[0] if can_view_workloads?
    return "None"
  end

  def set_report_transfer_options(opts = {})
    @report_count_failed = opts[:report_count_failed].to_s.to_bool
    @reports_transfer_user_id = opts[:to_user_id]
  end

  def assume_identity_audit(assumed_type)
    agent.assume_identity_audit(assumed_type) && return if agent?
    @user_assumed = assumed_type
    original_id = Current.original_user
    original_name = Account.current.technicians.select(:name, :string_uc02).find_by(id: original_id)&.name
    @actor = Enrichment::Actor.new({id: original_id, name: original_name, original_user_id: original_id, original_user_name: original_name})
    collect_model_changes_v2
    push_to_central_v2
  end

  def user_workspaces_for_report_privileges
    # check whether user having any report privileges or not, it will report workspace id's
    privileges = RESTRICTED_REPORT_PRIVILEGES_FOR_IT_WORKSPACE
    report_privileges_hash = report_privilege_mapping
    privileges.each_with_object([]) do |privilege, workspaces|
      workspaces.push(*(report_privileges_hash[privilege.to_sym]))
    end.uniq
  end

  def im_visibility
    helpdesk_agent? ? false : true
  end

  def im_parent
    helpdesk_agent? ? agent : nil
  end

  def im_dependency_root
    helpdesk_agent? ? agent : self
  end

  def remove_configuration?
    return super if helpdesk_agent?
    deleted? or forgotten?
  end

  def remove_configuration
    agent.present? && agent.remove_configuration
    super
  end

  def mark_user_as_verified_enabled?
    agent? ? Account.current.mark_agent_as_verified? : Account.current.mark_requester_as_verified?
  end

  def not_activated?
    has_email? && !active? && !deleted? && !spam? && !blocked? && !forgotten?
  end

  def populate_configuration?
    helpdesk_agent? ? true : ( populate_config || configuration.present? )
  end

  def agent_or_pm_requester?
    agent? || requester_with_pm_access?
  end

  def department_query
    department_queries = []
    departments.ids.each_slice(SearchService::Constants::FQL_MAX_LIMIT) do |department_ids|
      department_queries << Search::Fql.new("department_id", department_ids).to_s
    end
    department_queries.map { |department_query| "(#{department_query})" }.join(" OR ")
  end

  #########################################################
  # Used in Time Machine side explicitly
  #########################################################
  def push_to_freshid
    return if email.blank?

    freshid_user = find_or_create_freshid_user
    raise StandardError.new("Error in creating user id: #{id} email : #{email} in freshid") if freshid_user.blank?

    freshid_uid = freshid_user.id
    handle_freshid_authorization(freshid_uid)
    update_freshid_user_id_if_needed(freshid_uid)
    update_freshid_user_attributes
  end

  def find_or_create_freshid_user
    org_domain = account.organisation_domain
    user_already_mapped = send(:user_already_mapped_in_org?)

    if user_already_mapped
      Freshid::V2::Models::User.find_by_email(email)
    else
      Freshid::V2::Models::User.create(freshid_attributes, org_domain)
    end
  end

  def handle_freshid_authorization(freshid_uid)
    auth_entry = freshid_authorization

    if auth_entry.blank?
      create_freshid_authorization(uid: freshid_uid)
    elsif auth_entry.uid != freshid_uid
      auth_entry.update_columns(uid: freshid_uid)
    end
  end

  def update_freshid_user_id_if_needed(freshid_uid)
    return if freshid_user_id == freshid_uid

    update_column(:string_uc05, freshid_uid) # freshid_user_id is an alias for string_uc05
  end

  def update_freshid_user_attributes
    freshid_uuid = freshid_user_id || freshid_authorization&.uid
    return if freshid_uuid.blank?

    Freshid::V2::Models::User.new({ id: freshid_uuid }).update(build_freshid_params)
  end

  def build_freshid_params
    {
      timezone: time_zone,
      locale: determine_freshid_locale
    }
  end

  def determine_freshid_locale
    mapped_language = User::FRESHID_LANGUAGE_MAPPING_INVERT[language].to_s
    mapped_language.presence || User::FRESHID_LANGUAGE_MAPPING_INVERT['en'].to_s
  end
  #########################################################
  # End of Time Machine
  #########################################################

  # rubocop:disable Cop/CopDisableFinder
  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  def generate_customer_privileges(params)
    [:department_head, :change_department_head].each do |key|
      safe_send("#{key}=", params[key]) if params.key?(key)
      safe_send(key) || safe_send("#{key}=", params[:user][key]) if params[:user] && params[:user].key?(key)
    end
    privilege_list = set_project_privileges(params)
    privilege_list = [] unless privilege_list
    %w(department_head change_department_head).each do |key|
      privilege_list << key if dept_specific_customer_privilege?(key.to_sym)
    end
    privs = privilege_list&.is_a?(Array) ? Role.privileges_mask(privilege_list.map(&:to_sym)) : '0'
    User::SCOPE_MAPPING_KEY_BY_TOKEN.each { |_token, key| privileges_adv[key] = key.eql?(:gl) ? privs : '0' }
  end
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity
  # rubocop:enable Cop/CopDisableFinder

  def update_dependency_im_configuration
    return unless configuration
    compute_dependencies(configuration)
    return unless agent? && agent&.configuration
    agent.compute_dependencies(agent.configuration)
  end

  def init_im_reverse_sync(operation)
    return unless Account.current.active_sandbox_instances_present? && !Account.current.cloned_account?
    entity_api_name = api_name || (previous_changes[:api_name] && previous_changes[:api_name][0])
    SidekiqWorker.enqueue(InstanceManagement::ReverseSyncWorker, {
      account_id: Account.current.id,
      operation: operation,
      model_name: self.class.name,
      entity_api_name: entity_api_name,
      current_user_email: User.current&.email
    })
  end

  def deactivating_user_transcation?
    previous_changes[:deleted].is_a?(Array) && previous_changes[:deleted].size > 1 && previous_changes[:deleted][0].eql?(false) && previous_changes[:deleted][1].eql?(true)
  end

  def reactivating_user_transcation?
    previous_changes[:deleted].is_a?(Array) && previous_changes[:deleted].size > 1 && previous_changes[:deleted][0].eql?(true) && previous_changes[:deleted][1].eql?(false)
  end

  def compute_dependency?
    should_populate_dependencies? && (previous_changes.include?(:id) || @model_changes&.include?(:location_id) || @model_changes&.include?(:work_schedule_id) || location_id_previously_changed?)
  end

  def should_populate_dependencies?
    return false if Account.current.cloned_account? && !Account.current.cloned_instance.completed?
    can_populate_configuration? && configuration
  end

  def update_work_schedule_im_dependencies
    update_dependency_im_configuration if should_populate_dependencies?
  end

  # True when agent/requester role changed. Used by clear_user_acl_properties_cache callback.
  def helpdesk_agent_updated?
    @all_changes.key?(:helpdesk_agent)
  end

  def converted_to_agent_or_email_updated?
    converted_to_agent? || email_updated?
  end

  def backup_user_changes
    mod_changes = changes.symbolize_keys
    @all_changes ||= {}
    @all_changes.merge!(flexifield.changes.symbolize_keys)
    @all_changes.merge!(mod_changes)
  end

  def normalize_tags(params)
    return unless [:tag_names, :tags].any? { |attr| params.include?(attr) } && params[:tags].is_a?(String)
    tags = params.delete(:tags)
    params[:tag_names] ||= tags
  end

  def update_fr_pm_license_user_list
    return if saved_change_to_helpdesk_agent?
    redis_key = Itil::RedisKeys::REQUESTER_FR_PM_LICENSE_USERS % { account_id: account.id }
    workspace_privileges&.reload
    BaseRedis.remove_key(redis_key) and return unless account.features_included?(:fr_project) && account.subscription_from_cache.requester_pm_total_licenses.to_i > 0
    if deleted? || deactivated_user? || !using_requester_pm_license?
      BaseRedis.srem(redis_key, id)
    else
      BaseRedis.sadd(redis_key, id)
    end
  end

  def eligible_for_nudge?
    Account.current.eligible_for_nudge? && (copilot_abilities_role? || User.current.privilege?(:manage_dispatch_rules))
  end

  def can_remove_fr_license?
    remove_pm_license_from_cache && converted_to_agent?
  end

  def converted_to_requester?
    helpdesk_agent_changed? && !agent?
  end

  def email_updated?
    @all_changes.key?(:email)
  end

  def all_changes
    @all_changes
  end

  def save(...)
    log_save_action(:save)
    return super(...) if allow_save

    perform_custom_save(...)
  end

  def save!(...)
    log_save_action(:save!)
    return super(...) if allow_save

    perform_custom_save!(...)
  end

  def job_title=(value)
    write_attribute(:job_title, value.try(:strip))
  end

  def workspace_users_attributes=(ws_users_attributes)
    return if ws_users_attributes.blank?
    new_workspace_ids = ws_users_attributes[:workspace_id].split(',').map(&:to_i)
    existing_workspace_ids = workspace_users.pluck(:workspace_id)
    to_add = new_workspace_ids - existing_workspace_ids
    to_remove = existing_workspace_ids - new_workspace_ids
    # build new workspace associations. handling it on user save
    to_add.each { |ws_id| workspace_users.build(workspace_id: ws_id) }
    # mark old associations for destruction. handling it on user save
    workspace_users.each { |wu| wu.mark_for_destruction if to_remove.include?(wu.workspace_id) }
  end

  def sandbox_create_filter_columns
    return @sandbox_create_filter_columns if defined?(@sandbox_create_filter_columns)
    @sandbox_create_filter_columns = Account.current.features_included?(:work_schedule) ? Sandbox::Constants::FILTER_COLUMNS : (%w(work_schedule_id) + Sandbox::Constants::FILTER_COLUMNS)
  end

  def client
    member_workspaces.first
  end

  def belongs_to_workspace_ids
    member_workspaces.map(&:display_id)
  end

  # In MSP, user belongs to a single client
  # When we open up multiple client association we need to handle this in other places
  # This method returns the workspace name of the user
  def workspace_name
    first_workspace_user = workspace_users.first
    return nil unless first_workspace_user
    workspace = Account.current.workspaces_from_cache.find_by(display_id: first_workspace_user.workspace_id)
    workspace&.name
  end

  # In MSP, user belongs to a single client
  # When we open up multiple client association we need to handle this in other places
  # This method returns the workspace id of the user
  def tagged_workspace_id
    first_workspace_user = workspace_users.first
    return nil unless first_workspace_user
    first_workspace_user.workspace_id
  end

  # Validate the email domain for primary and secondary emails of an customer
  def validate_contact_emails_domain
    # Validate primary email only if primary email is present and user_emails is blank
    validate_email_domain_for(email, :email) if email.present? && user_emails.blank?
    # Validate user_emails association
    user_emails.each do |user_email|
      next if user_email.email.blank? || user_email.marked_for_destruction?
      field = user_email.primary_role? ? :email : :secondary_emails
      validate_email_domain_for(user_email.email, field)
    end
  end

  def validate_email_domain_for(email, field_name)
    # return if account mode is not msp. handling in helper than callback registry
    # because, during new account signup current account will not set, callback registry not have safe handling but helper base.rb has.
    return unless WorkspaceStrategies::Helpers::Contact.fetch('validate_email_domain')
    domain_mapping = Account.current.helpdesk_permissible_domains.find_by(domain: email_domain(email))
    # Allow if domain is not mapped to any workspace
    return if domain_mapping.blank?
    # Allow if domain belongs to the same workspace as the contact
    return if domain_mapping.workspace_id == (workspace_changed? ? workspace_users.last.workspace_id : tagged_workspace_id)
    # If the domain belongs to another client – throw validation error
    errors.add(field_name, email_domain_error_msg(domain_mapping.workspace, field_name), code: :email_domain_mapped_to_another_client)
  end

  def email_domain_error_msg(domain_ws, field_name)
    action = new_record? ? 'create' : 'update'
    # NOTE: `workspace_users` can contain both persisted and unsaved records.
    # `.first` gives the originally associated workspace (source workspace).
    # `.last` gives the latest association (target workspace), new one built during create/update.
    target_ws_id = workspace_users.pluck(:workspace_id).last
    target_ws = Account.current.workspaces_from_cache_by_display_ids[target_ws_id.to_i]
    # Change client validation only applies to existing contacts
    return change_client_error_msg(domain_ws, target_ws, field_name) if workspace_changed?
    translation_key = (Current.private_api? == false) ? "contacts.#{field_name}_domain_validate.api.public.#{action}" : "contacts.#{field_name}_domain_validate.api.private.#{action}"
    I18n.t(translation_key, mapped_id: domain_ws.display_id, mapped_name: domain_ws.name)
  end

  def change_client_error_msg(domain_ws, target_ws, field_name)
    translation_key = (Current.private_api? == false) ? "contacts.#{field_name}_domain_validate.api.public.change_client" : "contacts.#{field_name}_domain_validate.api.private.change_client"
    I18n.t(translation_key, target_id: target_ws.display_id, mapped_id: domain_ws.display_id, target_name: target_ws.name, mapped_name: domain_ws.name)
  end

  def workspace_changed?
    return false if new_record?
    persisted_ws_id = tagged_workspace_id
    latest_ws_id = workspace_users.last&.workspace_id
    persisted_ws_id.present? && latest_ws_id.present? && persisted_ws_id != latest_ws_id
  end

  def workspace_ids_for_privilege_without_global(privilege)
    (privileged_workspace_from_cache[privilege] || []) - [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID.to_i]
  end

  def play_god_admin?
    privilege?(:admin_tasks)
  end

  def manage_insights_settings?
    # Remove the backend logic and fetch the privilege directly when exposing it to UI
    ai_freddy_insights_privilege? && analytics_manage_tickets_privilege?
  end

  def ai_freddy_insights_privilege?
    user_roles.includes(:role).any? { |user_role| user_role.role&.privilege?(:ai_freddy_insights) }
  end

  def analytics_manage_tickets_privilege?
    report_privilege_mapping[:analytics_manage_tickets].present?
  end

  def portal_host
    client&.portal&.host
  end

  def show_ai_agents?
    is_account_admin? && Account.current.chat_ai_agent_studio_enabled?
  end

  private

  def resync_user_workspaces_to_freshid
    WorkspacePrivilege.sync_workspace_mappings_for_user(self)
  end

  def project_management_access_hash
    pm_access = {}
    if @requester_project_privileges.nil?
      pm_access[:view_projects] = privilege?(:view_projects, nil, options: {check_for_any_workspace: true})
      pm_access[:work_on_projects] = privilege?(:work_on_projects, nil, options: {check_for_any_workspace: true})
      pm_access[:manage_projects] = privilege?(:manage_own_projects, nil, options: {check_for_any_workspace: true})
      pm_access[:view_and_manage_project_task_reports] = privilege?(:view_manage_project_task_reports, nil, options: {check_for_any_workspace: true})
    else
      pm_access[:view_projects] = @requester_project_privileges.include?(:view_projects)
      pm_access[:work_on_projects] = @requester_project_privileges.include?(:work_on_projects)
      pm_access[:manage_projects] = @requester_project_privileges.include?(:manage_own_projects)
      pm_access[:view_and_manage_project_task_reports] = @requester_project_privileges.include?(:view_manage_project_task_reports)
    end
    pm_access
  end

  def secret_group_or_has_group_access(ticket, has_permission)
    original_user = Thread.current[:original_user_rec]
    return has_permission unless account.secret_groups_enabled? && original_user.present?
    return has_permission && (ticket.group_id == nil || original_user.unaccessible_group_ids_to_user.exclude?(ticket.group_id))
  end

  def permissible_group_ids(field_grp_privileges)
    @privilege_scopes ||= workspace_privileges_from_cache.map { |_, privilege| privilege[:privilege_scope] }.compact
    return [] if @privilege_scopes.blank?
    @privilege_scopes.flat_map { |scope| field_grp_privileges.map { |privilege| scope[privilege] } }.flatten.compact.uniq
  end

  def permissible_fields(field_grp_privileges)
    contact_fields = Account.current.contact_form.contact_fields_from_cache
    permissible_group_ids(field_grp_privileges).present? ? contact_fields.select { |field| field.user_field_group.all_admins? || permissible_group_ids(field_grp_privileges).include?(field.user_field_group.id) } : contact_fields.select { |field| field.user_field_group.all_admins? }
  end

  def requester_pm_access?
    access = @requester_project_privileges.nil? ? abilities : @requester_project_privileges
    (access & [:view_projects, :manage_own_projects, :work_on_projects, :view_manage_project_task_reports]).any?
  end

  def show_pm_access?
    Account.current.fr_pm_enabled? && requester_pm_access? && !forgot? && !deleted? && !via_forgot && !(@all_changes.present? && helpdesk_agent_updated?)
  end

  def privileges_updated?
    @all_changes.key?(:privileges)
  end

  def admin_priv?(user)
    return false if user.user_workspaces(:view_admin).blank? || ::Current::PartnerMigration.partner_migration_enabled?
    (Helpdesk::Roles::ADMIN_PRIVILEGES - [:manage_canned_responses, :view_roles, :view_agents]).any? do |privilege|
      user.user_workspaces(privilege).present?
    end
  end

  USER_ATTRIBUTES = {
      'phone' => 'Phone number',
      'mobile' => 'Mobile number',
      'crypted_password' => 'Password',
      'single_access_token' => 'API key'
  }.freeze

  def name_part(part)
    part = parsed_name[part].blank? ? 'particle' : part unless parsed_name.blank? and part == 'family'
    parsed_name[part].presence || name
  end

  def capture_audit_changes_for_privacy(privacy_changes)
    actor = Enrichment::Actor.new()
    object = agent? ? agent : self
    @changes_for_central = central_skeleton(object, actor, privacy_changes)
  end

  def opt_in_for_analytics
    update_column(:text_uc01, preferences.deep_merge(
      privacy: { analytics_disabled: false }
    ))
  end

  def opt_out_of_analytics
    update_column(:text_uc01, preferences.deep_merge(
      privacy: { analytics_disabled: true }
    ))
  end

  def parsed_name
    @parsed_name ||= Namae::Name.parse(name)
  end

  def converted_to_agent?
    helpdesk_agent_updated? && agent?
  end

  def converted_to_contact?
    helpdesk_agent_updated? && !agent?
  end

  def deactivating_agent?
    agent? && @all_changes.key?(:deleted) && deleted?
  end

  def deactivating_contact?
    customer? && @all_changes.key?(:deleted) && deleted?
  end

  def reactivating_agent?
    agent? && @all_changes.key?(:deleted) && !deleted?
  end

  def reactivating_contact?
    customer? && @all_changes.key?(:deleted) && !deleted?
  end

  def im_reverse_sync(operation, api_name, entity_hash)
    user = Account.current.all_users.find_by(api_name: api_name)
    return if user.blank?
    user.reverse_sync_for_im = true

    case operation.to_sym
    when :deactivate_user
      user.agent? ? user.deactivate_agent! : user.deactivate_contact!
    when :forget_user
      if user.agent?
        user.make_customer(via_forgot: true)
        opt = { agent: true }
      end
      user.forget(opt)
    when :reactivate_user
      user.agent? ? user.reactivate_agent! : user.reactivate_contact!
    end
  end

  def touch_role_change_for_add(user_role)
    @role_change_flag = true
    collect_role_changes(:add, user_role)
  end

  def touch_role_change_for_remove(user_role)
    @role_change_flag = true
    collect_role_changes(:remove, user_role)
  end

  def collect_role_changes(key, usr_role)
    @agent_scope_changes ||= agent.matching_scopes_adv if agent
    role = usr_role.role
    @agent_role_changes ||= {}
    @agent_role_changes[key] ||= []
    role_data = {
      id: role.id,
      name: role.name,
      scope: usr_role.scope,
      group_id: usr_role.group_id
    }
    account ? @agent_role_changes[key] << role_data.merge(workspace_data(usr_role.workspace_id)) : @agent_role_changes[key] << role_data
  end

  def roles_changed?
    !!@role_change_flag
  end

  def requester_privs_changed?
    customer? ? privileges_adv_changed? : false
  end

  def has_role?
    return true if account.id.present?
    errors.add(:base, I18n.t('activerecord.errors.messages.user_role')) if (@role_change_flag or new_record?) && roles_scope.values.flatten.blank?
  end

  def password_updated?
    @all_changes.key?(:crypted_password)
  end

  def validate_work_schedule
    return if account_id.nil? || !account.work_schedule_enabled? || system_user? || account.is_sandbox_account? || Thread.current[:account_clone]
    errors.add(:base, I18n.t("activerecord.errors.messages.invalid_work_schedule")) unless account.work_schedules.find_by(id: work_schedule_id)
  end

  def self.find_by_user_emails(login)
    begin
      user_email = UserEmail.find_by(email: login)
      login_user = user_email&.user
      login_user if login_user and login_user.active? and !login_user.blocked?
    rescue ActiveRecord::StatementInvalid => e
      Rails.logger.error("#{e.message}")
      return nil
    end
  end

  # This method verifies the current product user in FS by utilizing the emails presented in the MS Teams message_received payload. (secondary_email: UPN, profile_unique_id: email)
  # Adding product email as well before profile unique id and secondary email FS-261107
  def self.find_product_user(emails)
    begin
      if Account.current.mee_use_product_email_for_channel_auth?
        users = Account.current.user_emails.where(email: emails).joins(:user).where(users: { active: true, blocked: false }).map(&:user)
        users.find(&:agent?) || users.first
      else
        user_email = Account.current.user_emails.where(email: emails).first
        login_user = user_email&.user
        login_user if login_user&.active? and !login_user.blocked?
      end
    rescue ActiveRecord::StatementInvalid => e
      Rails.logger.error("#{e.message}")
      nil
    end
  end

    # This method is defined to here to overwrite the single_access_token verification in authlogic gem, to have additional checks for a user on our side
    def self.find_by_single_access_token(single_access_token)
      begin
        user = User.find_by(single_access_token: single_access_token)
        return user if user && !user.deleted && !user.blocked && user.active?
      rescue ActiveRecord::StatementInvalid => e
        Rails.logger.error("#{e.message}")
        return nil
      end
    end

    def self.get_users_by_ids(ids, account = Account.current)
      ids = ids.join(",") if ids.is_a?(Array)
      connection.execute(sanitize_sql_array("select id, coalesce(concat(name,' ',string_uc02), name) from users where account_id = #{account.id} and id in (#{ids})"))
    end

  def iris_jwt_payload
    {
      account_id: account_id.to_s,
      user_id: id.to_s,
      service_name: IrisNotificationsConfig["service_name"],
      jti: Digest::MD5.hexdigest(Time.now.to_i.to_s)
    }
  end

  def skip_same_user_check_for_business_agents?
    return User.current && User.current.id == id && User.current.business_agent?
  end

  def skip_check_for_agent_role_validity
    Thread.current[:sandbox_data_migration] || Thread.current[:account_clone] || reverse_sync_for_im || !roles_changed?
  end

  def process_api_options(default_options, current_options)
    default_options.each do |key, _value|
      current_options[key] = current_options.key?(key) ? current_options[key] & default_options[key] : default_options[key]
    end
  end

  # rubocop:disable Cop/CopDisableFinder
  # rubocop:disable Metrics/CyclomaticComplexity
  # rubocop:disable Metrics/PerceivedComplexity
  def property_change_notify_agent
    return if !(agent? || @all_changes&.key?(:helpdesk_agent)) || Thread.current['freshworks_support_mode_cleanup']
    if send(:transaction_include_any_action?, [:update])
      if @all_changes.key?(:deleted) && @all_changes[:deleted][1]
        subject = "mailer_notifier.security_notification.agent_deactivate.subject"
        notify_admins(self, subject, 'agent_deactivate', [], WorkspaceStrategies::Helpers::User.fetch('user_action_admin_notification_params', self, 'deactivate'))
      elsif @all_changes.key?(:deleted) && !via_forgot
        subject = "mailer_notifier.security_notification.agent_reactivate.subject"
        notify_admins(self, subject, 'agent_reactivate', [], WorkspaceStrategies::Helpers::User.fetch('user_action_admin_notification_params', self, 'reactivate'))
      elsif @all_changes.key?(:helpdesk_agent) && via_forgot
        subject = WorkspaceStrategies::Helpers::User.fetch('agent_forgot_admin_subject')
        notify_admins(self, subject, 'agent_delete', [], WorkspaceStrategies::Helpers::User.fetch('user_action_admin_notification_params', self, 'forgot'))
      elsif @all_changes.key?(:helpdesk_agent) && @all_changes[:helpdesk_agent][0]
        options = {}
        options[:contact_string] = account.features_included?(:msp_plugin) ? 'contact' : 'requester'
        subject = "mailer_notifier.security_notification.agent_convert_to_requester.subject"
        notify_admins( self, subject, 'agent_convert_to_requester', [], options)
      elsif !Account.current.freshid_org_v2_enabled? # TODO To be cleaned up as part of FS-143657
        changes = @all_changes.stringify_keys
        changed_attributes = changes.keys & USER_ATTRIBUTES.keys
        changed_attributes.select! { |attrib| changes[attrib].any?(&:present?) }
        return if changed_attributes.empty? || skip_agent_notification?(changes)
        changed_attributes_names = changed_attributes.map { |i| USER_ATTRIBUTES[i] }
        subject = I18n.t('mailer_notifier.security_notification.agent_information_change_alert.subject', changed_attributes_names: changed_attributes_names.to_sentence, account_name: account.name )
        SecurityEmailNotification.send_with_sidekiq(:agent_alert_mail, self, subject, changed_attributes_names)
      end
    elsif send(:destroyed?) && !deactivated_agent? && !Account.current.freshid_org_v2_enabled?
      return if Thread.current[:sandbox_signup]
      subject = "mailer_notifier.security_notification.agent_delete.subject"
      notify_admins(self, subject, 'agent_delete', [], {model_name: name, model_email: email, via_script: true })
    end
  end
  # rubocop:enable Metrics/CyclomaticComplexity
  # rubocop:enable Metrics/PerceivedComplexity
  # rubocop:enable Cop/CopDisableFinder

  def skip_agent_notification?(user_changes)
    return true if Thread.current["notifications_#{Account.current.try(:id)}"] || Thread.current[:account_clone]
    return true if user_changes.key?('crypted_password') and user_changes['crypted_password'][0].nil?
  end

  def set_project_privileges(params)
    privilege_list = params[:privileges]
    privilege_list ||= params[:user][:privileges] if params[:user]
    @old_project_privileges = abilities || []
    @requester_project_privileges = privilege_list.map(&:to_sym) if privilege_list
    @requester_project_privileges_changed = @old_project_privileges != Array(@requester_project_privileges)
    privilege_list
  end

  def update_count(valid_pwd, user_name = nil, ip = nil)
    if valid_pwd
      # reset failed_login_count only when it has changed. This is to prevent unnecessary save on user.
      if failed_login_count != 0
        self.failed_login_count = 0
        save
      end
      self
    else
      self.failed_login_count ||= 0
      self.failed_login_count += 1
      save
      Rails.logger.error "API Unauthorized Error: Failed login attempt '#{self.failed_login_count}' for '#{user_name}' from #{ip} at #{Time.now.utc}"
      nil
    end
  end

  def password_policy_not_present?
    return false if freshid_enabled_agent? || freshid_org_v2_enabled_account? || deactivated_user?
    (helpdesk_agent? ? Account.current.agent_password_policy_from_cache : Account.current.contact_password_policy_from_cache).blank?
  end

  def check_for_agent_role_validity
    return if roles_scope.blank? || skip_check_for_agent_role_validity || skip_same_user_check_for_business_agents?
    role = roles_scope.values.flatten.detect { |r| r.privilege?(:manage_account) }
    return unless role && User.current && !User.current.privilege?(:manage_account)
    errors.add(:role_ids, I18n.t('activerecord.errors.messages.agent_role_invalid', agent_name: User.current.name, role_name: role.name))
  end

  def dept_specific_customer_privilege?(dept_privilege)
    dept_priv = instance_variable_get("@#{dept_privilege}")
    dept_priv || (dept_priv.nil? && privilege?(dept_privilege))
  end

  def config_module_type
    :UserConfiguration
  end

  def report_privilege_mapping
    # it will add analytics report privileges in privileges array
    report_privileges = REPORT_PRIVILEGES.keys.index_with { [] }
    user_roles.includes(:role).find_each do |user_role|
      next unless user_role.role
      available_privileges = user_role.role.report_abilities & report_privileges.keys
      available_privileges.each { |privilege| report_privileges[privilege] << user_role.workspace_id }
    end
    report_privileges
  end

  def can_perform_validation?(options)
    options.blank? || options.fetch(:validate, true)
  end

  def handle_save(perform_validation = true)
    new_record? ? create_record_via_sobj(perform_validation) : update_record_via_sobj(perform_validation)
  end

  # TODO For now we are passing the whole user object to support nested attributes.Need to improve this in future
  def create_record_via_sobj(perform_validation)
    UserCreateService.new({ user_obj: self, options: { perform_validation: perform_validation }}).call
  end

  def update_record_via_sobj(perform_validation)
    UserUpdateService.new({ user_obj: self, options: { perform_validation: perform_validation }}).call
  end

  def log_save_action(method)
    Rails.logger.info "Overridden #{method} is triggered"
  end

  def perform_custom_save(*args, **kwargs)
    perform_validation = can_perform_validation?(kwargs)
    handle_save(perform_validation) ? true : false
  end

  def perform_custom_save!(*args, **kwargs)
    perform_validation = can_perform_validation?(kwargs)
    result = handle_save(perform_validation)
    raise ActiveRecord::RecordInvalid.new(self) unless result
    true
  end

  def resync_user_roles_to_freshid
    begin
      user_roles.each(&:create_freshid_user_role_mapping)
    rescue => e
      Rails.logger.error("Error occurred while syncing user roles to FID, Acc ID: #{account_id}, Msg: #{e.message}")
    end
  end
end

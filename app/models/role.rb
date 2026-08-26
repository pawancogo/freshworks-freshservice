class Role < ApplicationRecord
  include Cache::Memcache::User
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::UtilityConcerns::CentralService
  include ::PrivilegeModificationConcern
  include Role::FreshidMethods

  self.primary_key = :id

  xss_sanitize  only: [:name, :description], html_amp_sanitize: [:name, :description]
  include Authority::FreshdeskRails::ModelHelpers
  after_update :check_privilege_change
  after_update :push_workspace_privilege_to_central
  after_commit :update_user_privileges_and_scopes, :update_sandbox_role_priv, on: :update
  after_commit :analytics_role_update, on: :update, if: -> { report_privilege_change? || freddy_insights_privilege_changed? }
  after_commit :send_freddy_insights_metrics, on: :update
  before_save :handle_copilot_license, if: -> { Account.current&.freddy_copilot_addon? }
  after_commit :send_report_priviliges_metrics
  before_save :handle_clubbed_privileges
  before_save :handle_privilege_modifications # provide migration compatibility

  # Acutal recalculationg of privilege masks part should be
  # moved to background processing.
  belongs_to_account
  has_many :dynamic_role_permissions, class_name: 'DynamicRolePermission'
  has_many :user_roles, class_name: 'UserRole', autosave: true
  has_many :users, -> { where('user_roles.workspace_id in (?)', Account.current.workspaces.visible_include_global.map(&:display_id)).order('users.name ASC, users.string_uc02 ASC').distinct }, through: :user_roles
  scope :admin_roles, -> { where(role_type: Role::ROLE_TYPES[:admin]) }
  has_many :dynamic_role_permissions, dependent: :delete_all

  validates_presence_of :name

  validate :restrict_default_names, on: [:create, :update], unless: :default
  validate :restrict_role_type_switch, on: [:update]

  handle_record_not_unique(index: "index_roles_on_account_and_name", message: { name: :taken })
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }
  central_publishable central_target: :role, blueprint: RoleBlueprint

  API_OPTIONS = {
    except: [:account_id, :privileges, :report_privileges],
    rename_default_role: true
  }

  attr_accessor :skip_push_to_central, :allow_save, :allow_destroy
  alias_attribute :title, :name

  # admin_and_data is for existing roles in non-ESM world
  ROLE_TYPES = { admin_and_data: 0, admin: 1, data: 2 }.deep_freeze
  ESM_PERMISSIBLE_TYPES = [ ROLE_TYPES[:admin], ROLE_TYPES[:data] ].freeze
  CENTRAL_PUSH_REPORT_PRIVILEGES = %w(analytics_view_orchestration analytics_view_groups)
  # This will be removed post new gen pm migration
  NEW_GEN_PM_SPECIFIC_ROLES_PRIVILEGES = {
      'Project Manager': [:work_on_projects, :view_manage_project_task_reports, :view_admin, :manage_all_projects, :view_problems, :create_problems, :edit_problems],
      'Account Admin': [:work_on_projects, :manage_own_projects, :view_manage_project_task_reports],
      'Admin': [:work_on_projects, :view_manage_project_task_reports, :manage_own_projects],
      'SD Supervisor': [:view_manage_project_task_reports],
      'SD Agent': [:view_manage_project_task_reports],
      'Problem Manager': [:view_projects, :view_manage_project_task_reports],
      'Change Manager': [:view_manage_project_task_reports],
      'Project Member': [:work_on_projects, :view_manage_project_task_reports, :view_problems],
      'IT Ops Agent': [:view_manage_project_task_reports],
      'Configuration Manager': [:view_manage_project_task_reports]
  }.deep_symbolize_keys

  SKIP_ROLE_CHECK_ON_DESTROY = [Itil::RolesConstants::FREDDY_AI_ROLE_NAME, Itil::RolesConstants::FREDDY_INSIGHTS_ROLE_NAME, Itil::RolesConstants::FREDDY_LEGACY_ROLE_NAME, Itil::RolesConstants::EXECUTIVE_INSIGHTS_ROLE_NAME].freeze
  CLUBBED_PRIVILEGES = {
    publish_solution: %i(view_manage_knowledge_cues)
  }.freeze
  nilify_blanks only: [:description]

  def privilege_list=(privilege_data)
    reports_data = []
    priv_data = []
    privilege_data.each do |p|
      next if p.blank?
      reports_data.push(p.to_sym) and next if p =~ /^analytics/
      priv_data.push(p.to_sym)
    end
    priv_data = update_dependent_privileges(priv_data)
    # Check the user's field group privileges and prevent UI updates.
    priv_data.concat(abilities.select { |priv| [:view_field_groups, :edit_field_groups].include?(priv) })
    # TODO Add view_itil_advanced_reports to Problem, Change, Release Manager and CMDB_ADMIN roles once reports migration is done and remove this
    priv_data.push(:view_itil_advanced_reports) if access_itil_advanced_reports?(privilege_data)
    # Lines to be removed post new gen pm migration start
    priv_data = priv_data - new_gen_pm_specific_role_privileges(name) if name.present? && default?
    # Lines to be removed post new gen pm migration end
    # privilege_data = privilege_data.collect {|p| p.to_sym unless p.blank?}.compact
    # Adding log to capture privilege values for custom roles before updating via migration script
    Rails.logger.info("BPU acc #{Account.current.id} - rid: [#{id}], pv: [#{privileges}], rpv: [#{report_privileges}]") unless default? || User.current
    # we will not update report privileges if this method called from external trigger ex. supreme script
    # if you want to update report privileges then please use set_report_privileges method
    set_report_privileges(reports_data) if new_record? || User.current.present?
    self.privileges = self.class.privileges_mask(priv_data).to_s
  end

  def update_dependent_privileges(priv_data)
    Rails.logger.info("priv_data before updated_dependent_privileges :#{priv_data}")
    return priv_data if !Account.current
    Itil::RolesConstants::PRIVILEGE_SPLIT_UP_MAPPING.each do |existing_privilege, new_privileges_and_flag|
      next if Account.current.send("#{new_privileges_and_flag[:flag]}?")
      if priv_data.include?(existing_privilege)
        dependent_privileges = new_privileges_and_flag[:new_privileges]
        priv_data.concat(dependent_privileges - priv_data)
      else
        priv_data -= new_privileges_and_flag[:new_privileges]
      end
    end
    Rails.logger.info("priv_data after updated_dependent_privileges :#{priv_data}")
    priv_data
  end

  # we can pass role.report_abilities or privileges list(array of symbols) as input here
  def set_report_privileges(report_privilege_data)
    self.report_privileges = Role.reports_mask(report_privilege_data)
  end

  def access_itil_advanced_reports?(privilege_data)
    report_role_names = Helpdesk::Roles::ESSENTIALS_REPORT_PRIVILEGES_ROLES_NAMES if ::Subscription::CloudTypes.esm?
    report_role_names ||= Helpdesk::Roles::REPORT_PRIVILEGES_ROLES_NAMES
    default? && report_role_names.include?(name) &&
        Account.current&.access_only_analytics? && !privilege_data.include?(:view_itil_advanced_reports)
  end

  def modules_scope=(scope_value)
    self.scopes = scope_value.values.map { |i| 2** i.to_i }.inject(0, :|)
  end

  def self.privileges_mask(privilege_data)
    (privilege_data & PRIVILEGES_BY_NAME).map { |r| 2**PRIVILEGES[r] }.sum
  end

  def self.reports_mask(reports_data)
    (reports_data & REPORT_PRIVILEGES.keys).map { |r| 2**REPORT_PRIVILEGES[r] }.sum
  end

  def self.get_scopes(privileges)
    Helpdesk::Roles::ALL_SCOPE_PERMISSION_MAP.each_with_object({}) do |(permission, scope_id), scopes|
      scopes[permission] = scope_id if privileges.include?(permission)
    end
  end

  def report_abilities
    REPORT_PRIVILEGES.keys.select { |privilege| report_privilege?(privilege) }
  end

  def report_privilege?(privilege)
    return false if REPORT_PRIVILEGES[privilege].nil? # to handle cases like check_module_privilege_for_api method for ticket module
    !(self[:report_privileges].to_i & 2**REPORT_PRIVILEGES[privilege]).zero?
  end

  # Class method is defined here instead of named scope so that this can be overridded in itil
  def self.agent_role
    return find_by(name: Itil::RolesConstants::BUSINESS_AGENT_ROLE_NAME) if ::Subscription::CloudTypes.esm?
    return find_by(name: Itil::RolesConstants::IT_AGENT_ROLE_NAME)
  end

  def self.account_admin_role
    find_by(name: "Account Admin")
  end

  def self.seed_workspace_admin_role
    return if workspace_admin.present?
    ws_admin_role_constant = Helpdesk::Roles::WORKSPACE_ADMIN_ROLE
    role_params = {
      name: ws_admin_role_constant[0],
      privilege_list: ws_admin_role_constant[1],
      description: ws_admin_role_constant[2],
      default: true,
      role_type: ws_admin_role_constant[4]
    }
    RoleCreateService.new({role_params: role_params}).call
  end

  def self.workspace_admin
    find_by(name: Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME)
  end

  # When rename_default_role option is passed, we will rename the field default to default_role
  def serializable_hash(options = {})
    serialized_hash = super(options)
    serialized_hash['default_role'] = serialized_hash.delete('default') if serialized_hash.key?('default') && options[:rename_default_role]
    serialized_hash
  end

  def as_json(options = {})
    options.merge!(API_OPTIONS)
    # (options[:methods] ||= []).push(:system_role)
    super options
  end

  def to_xml(options = {})
    options.merge!(API_OPTIONS)
    # (options[:methods] ||= []).push(:system_role)
    super options
  end

  def system_role
    default?
  end

  def admin_role?
    role_type == ROLE_TYPES[:admin]
  end

  def data_role?
    role_type == ROLE_TYPES[:data]
  end

  def freshid_role_type
    admin_role? ? Itil::RolesConstants::FID_ROLE_TYPES[:admin] : Itil::RolesConstants::FID_ROLE_TYPES[:agent]
  end

  def self.role_count_hash
    active_workspace_ids = Account.current.workspaces_from_cache_by_display_ids.keys
    query = <<~SELECTQUERY.squish
      SELECT ur.role_id, count(DISTINCT ur.user_id)
      FROM user_roles as ur INNER JOIN
        users as u ON
        ur.user_id = u.id AND
        ur.account_id = u.account_id
      WHERE u.deleted = false AND
        ur.account_id = #{Account.current.id} AND
        (ur.workspace_id IS NOT NULL AND ur.workspace_id IN (#{active_workspace_ids.join(', ')}))
      GROUP BY ur.role_id
    SELECTQUERY
    ActiveRecord::Base.connection.execute(query).to_h
  end

  # Sandbox Sync related callbacks starts here

  def trigger_sb_pre_delete_callbacks
    destroy_user_privileges_and_scopes
  end

  def trigger_sb_pre_update_callbacks
    update_user_privileges_and_scopes
    handle_copilot_license
  end
  # Sandbox Sync related callbacks ends here

  def update_privileges(user, user_roles)
    privileges = {}
    user_roles.each do |scope, roles|
      priv = user.union_privileges(roles)
      priv |= Role.privileges_mask([:department_head]) if user.department_head? && scope == User::SCOPE_MAPPING_BY_TOKEN["entire_helpdesk"]
      privileges[User::SCOPE_MAPPING_KEY_BY_TOKEN[scope]] = priv.to_s
    end
    if privileges.present?
      user = UserUpdateService.new({user_params: { privileges_adv: privileges }, user_id: user.id}).call
    end
    user.reload
  end

  # update scopes needed in new ACL as well because for view_privilege checks we are still using the scopes of the agent instead of privileges_adv due to performance factor
  # we construct the scopes of the agent from privileges_adv from which the scope where the user has view privilege for specific module can be fetched.
  # the scopes in agent module used only for view_privilege
  def update_scopes(user, roles)
    scopes = user.agent.acl_view_privilege_scopes
    user.agent.update_attribute(:scopes, scopes)
  end

  def self.union_scopes(roles)
    roles.map { |r| r.scopes.to_i }.inject(0, :|)
  end

  def update_sandbox_role_priv
    return unless account.has_sandbox?
    prod_account = account
    prod_privileges = privileges
    prod_report_privileges = report_privileges
    begin
      if @privilege_changed || @report_privileges_changed
        Sharding.select_sandbox_shard do
          account = Account.fetch_by_id(prod_account.sandbox_account_id).make_current
          role = account.roles.find_by(id: id)
          if role.present?
            role_params = {privileges: prod_privileges, report_privileges: prod_report_privileges}
            RoleUpdateService.new({role_params: role_params, role_obj: role}).call
          end
        end
      end
    rescue => e
      NewRelic::Agent.notice_error(e)
    ensure
      Account.reset_current
      prod_account.make_current
    end
  end

  def users_with_agents
    @all_users ||= users.includes(:agent, :roles, :agent_groups)
  end

=begin
  current role users who are assigned to other copilot roles other than current role
=end
  def other_copilot_role_users
    @other_copilot_role_users ||= begin
      copilot_enabled_roles = account.copilot_enabled_roles
      copilot_enabled_roles.delete(id)
      account.users.joins(:user_roles).where('user_roles.role_id in (?) and user_roles.user_id in (?) and user_roles.workspace_id in (?)', copilot_enabled_roles, users.map(&:id), account.workspaces.visible.map(&:display_id)).group('users.id').map(&:id)
    end
  end

=begin
  current role users who are not assigned to other copilot roles
=end
  def non_copilot_users
    @non_copilot_users ||= users.where(deleted: false).reject { |user| other_copilot_role_users.include?(user.id) }
  end

=begin
  This method is used to check if the role has co-pilot abilities
  @return [Boolean] true if role has co-pilot abilities, false otherwise
=end
  def co_pilot_abilities?
    abilities.include?(:freddy_co_pilot)
  end

  def send_report_priviliges_metrics
    return unless report_privilege_change?
    Freddy::Instrumentation::AnalyticsViewTicketsPrivilegeMetricSender.new(role: self).call
  end

  def previous_report_abilities
    Role.new(report_privileges: previous_changes[:report_privileges].first).report_abilities
  end

  def self.privileges_list(privileges_list, privileges_bit_map)
    privilege_names = privileges_list.keys
    privilege_names.select { |privilege| Role.privilege?(privilege, privileges_list, privileges_bit_map) }
  end

  def self.privilege?(privilege, privileges, bit_map)
    !(bit_map.to_i & 2**privileges[privilege]).zero?
  end

  def collect_model_changes
    super

    if @central_changes[:privileges].present?
      # skip pushing the new privileges to central until the feature flag is enabled to prevent pushing to audit logs
      @central_changes[:privileges][0] = Role.privileges_list(PRIVILEGES, @central_changes[:privileges][0])
      @central_changes[:privileges][1] = Role.privileges_list(PRIVILEGES, @central_changes[:privileges][1])
    end

    return if @central_changes[:report_privileges].blank?

    @central_changes[:privileges] ||= [[], []]
    report_privileges = @central_changes.delete(:report_privileges)
    @central_changes[:privileges][0] += (Role.privileges_list(REPORT_PRIVILEGES, report_privileges[0]))
    @central_changes[:privileges][1] += (Role.privileges_list(REPORT_PRIVILEGES, report_privileges[1]))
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

  def destroy(...)
    log_save_action(:destroy)
    return super(...) if allow_destroy
    perform_custom_destroy(...)
  end

  def destroy_user_privileges_and_scopes
    # we consider active agents as well since during sandbox sync
    # it's possible a role being removed has active agents
    return if users_with_agents.length.zero?
    users_with_agents.each do |user|
      new_roles_attributes = user.user_roles.select { |user_role| user_role.role_id == id }.map { |user_role| { id: user_role.id, _destroy: true } }
      new_roles_attributes << {role_id: Role.agent_role.id, scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items']} if !SKIP_ROLE_CHECK_ON_DESTROY.include?(name) && !user.roles.where.not(id: id).exists?
      begin
        user.user_roles_attributes = new_roles_attributes
        raise unless user.save!
      rescue => e
        Rails.logger.error("Error when deleting role #{id}, Message - #{e.message}")
        throw(:abort)
      end
    end
    clear_agent_list_cache
  end

  def invalidate_roles_cache
    Account.current && Account.current.clear_roles_from_cache
  end

  private

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_id] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

  def push_workspace_privilege_to_central
    # ignore if role's privilege is changes since it will update
    # users workspace_privilege which will push central
    # ESM: cleanup Push to data only on reqiured privilege changes
    return unless saved_change_to_report_privileges? && !saved_change_to_privileges?
    users.includes(:workspace_privileges).find_in_batches(batch_size: 300) do |batch_users|
      batch_users.each do |batch_user|
        global_wp = batch_user.workspace_privileges.first { |priv| priv.workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }
        global_wp.send(:push_to_central_v2) if global_wp
      end
    end
  end

  def check_privilege_change
    @privilege_changed = saved_change_to_privileges?
    @report_privileges_changed = saved_change_to_report_privileges?
  end

  def freddy_insights_privilege_changed?
    begin
      return false unless @privilege_changed
      old_privileges = saved_change_to_privileges.first
      old_has_ai_insights = !(old_privileges.to_i & 2**PRIVILEGES[:ai_freddy_insights]).zero?
      current_has_ai_insights = privilege?(:ai_freddy_insights)
      old_has_ai_insights != current_has_ai_insights
    rescue => e
      Rails.logger.error("Error checking ai freddy insights privilege change: #{e.message}")
      false
    end
  end

  def analytics_manage_tickets_report_privilege_changed?
    begin
      return false unless @report_privileges_changed
      report_privileges_before_change = saved_change_to_report_privileges.first
      role_had_analytics_privilege = !(report_privileges_before_change.to_i & 2**REPORT_PRIVILEGES[:analytics_manage_tickets]).zero?
      role_has_analytics_privilege = !(report_privileges.to_i & 2**REPORT_PRIVILEGES[:analytics_manage_tickets]).zero?
      role_had_analytics_privilege != role_has_analytics_privilege
    rescue => e
      Rails.logger.error("Error checking analytics manage tickets report privilege change: #{e.message}")
      false
    end
  end

  def send_freddy_insights_metrics
    begin
      return unless freddy_insights_privilege_changed? || analytics_manage_tickets_report_privilege_changed?
      SidekiqWorker.enqueue(FreddyInsights::Handlers::RolePrivilegeChangeHandler, {
        user_ids: users_with_agents.ids
      })
    rescue => e
      Rails.logger.error("Error in send_freddy_insights_metrics: #{e.message}")
      NewRelic::Agent.notice_error(e)
    end
  end

  def update_user_privileges_and_scopes
    return unless @privilege_changed && !users_with_agents.length.zero?
    SidekiqWorker.enqueue(RoleUpdate, {account_id: account_id, role_id: id, privileges_changed: @privilege_changed })
  end

  def report_privilege_change?
    return false if BaseRedis.get_key(Redis::RedisKeys::ANALYTICS_USER_UPDATE)
    return true if @report_privileges_changed
    false
  end

  def analytics_role_update
    users.each do |user|
      SidekiqWorker.enqueue(Itil::AnalyticReports::UserUpdate, { updated_user: user.id, user_id: User.current.id, user_email: User.current.email })
    end
  end

  def handle_copilot_license
    new_priv = PRIVILEGES_BY_NAME.select { |priv| has_ability?(priv, privileges.to_i) }
    old_priv = PRIVILEGES_BY_NAME.select { |priv| has_ability?(priv, privileges_was.to_i) }
    copilot_priv_added = (new_priv & Itil::RolesConstants.co_pilot_privileges).any?
    copilot_priv_exists = (old_priv & Itil::RolesConstants.co_pilot_privileges).any?
    set_copilot_license_count(copilot_priv_added, copilot_priv_exists) unless copilot_priv_exists && copilot_priv_added
  end

=begin
  set license count only if current privilege list or new privilege list does not have copilot privileges
=end
  def set_copilot_license_count(copilot_priv_added, copilot_priv_exists)
    used_count = Account.current.used_co_pilot_count
    used_count += non_copilot_users.length if copilot_priv_added
    used_count -= non_copilot_users.length if copilot_priv_exists && used_count > 0
    if used_count > Account.current.co_pilot_lic_count
      errors.add(:base, I18n.t('validation.copilot_license_limit_error'))
    elsif used_count != Account.current.used_co_pilot_count
      BaseRedis.set_key(Account.current.copilot_license_key, used_count)
    end
  end

  # This is temporary, will be removed after all account is
  # migrated to new gen project management
  def new_gen_pm_specific_role_privileges(role_name)
    # Thread.current[:synergy_signup] marks the new gen pm account clone case
    return [] if Thread.current[:new_gen_pm] || Thread.current[:synergy_signup] || account&.features_included?(:fr_project)
    result = NEW_GEN_PM_SPECIFIC_ROLES_PRIVILEGES[role_name.to_sym] || []
    result
  end

  def restrict_default_names
    errors.add(:base, I18n.t('validation.restricted_name')) if Itil::RolesConstants::RESTRICTED_ROLE_NAMES.include?(name)
  end

  def restrict_role_type_switch
    errors.add(:base, I18n.t('validation.role_type')) if changes['role_type'].present?
  end

  def config_module_type
    :RoleConfiguration
  end

  def handle_clubbed_privileges
    return if changes['privileges'].blank?
    added_priv, removed_priv = diff_abilities(Role.new(privileges: changes['privileges'].first), Role.new(privileges: changes['privileges'].last))
    return if added_priv.blank? && removed_priv.blank?
    self.privileges = self.class.privileges_mask(populate_clubbed_privileges(added_priv, removed_priv)).to_s
  end

  def populate_clubbed_privileges(added_priv, removed_priv)
    privilege_list = abilities

    # Add clubbed privileges for newly added primary privileges
    added_priv.each do |privilege|
      privilege_list.concat(CLUBBED_PRIVILEGES[privilege]) if CLUBBED_PRIVILEGES.key?(privilege)
    end

    # Remove clubbed privileges when primary privilege is removed
    removed_priv.each do |privilege|
      privilege_list = privilege_list - CLUBBED_PRIVILEGES[privilege] if CLUBBED_PRIVILEGES.key?(privilege)
    end

    # This handles cases where roles were created/updated before clubbed privileges logic existed
    # or where clubbed privileges were manually removed
    CLUBBED_PRIVILEGES.each do |primary_privilege, clubbed_privileges|
      privilege_list.concat(clubbed_privileges - privilege_list) if privilege_list.include?(primary_privilege)
    end

    privilege_list
  end

  # This method will compare the given roles and return the changed (newly added/ removed) abilities to/from new role
  def diff_abilities(old_role, new_role)
    [
      new_role.abilities - old_role.abilities,
      old_role.abilities - new_role.abilities
    ]
  end

  def push_to_central_v2?
    !skip_push_to_central
  end

  def log_save_action(method)
    Rails.logger.info "Role :: Overridden #{method} is triggered"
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

  def perform_custom_destroy(*args, **kwargs)
    delete_record_via_sobj
  end

  def can_perform_validation?(options)
    options.blank? || options.fetch(:validate, true)
  end

  def handle_save(perform_validation = true)
    new_record? ? create_record_via_sobj(perform_validation) : update_record_via_sobj(perform_validation)
  end

  def create_record_via_sobj(perform_validation)
    RoleCreateService.new({role_obj: self, options: { perform_validation: perform_validation }}).call
  end

  def update_record_via_sobj(perform_validation)
    RoleUpdateService.new({role_obj: self, options: { perform_validation: perform_validation }}).call
  end

  def delete_record_via_sobj
    RoleDeleteService.new({role_obj: self}).call
  end
end

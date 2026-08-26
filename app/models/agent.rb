class Agent < ApplicationRecord
  self.primary_key = :id
  self.table_name = :agents

  include Cache::Memcache::Agent
  include Agents::Preferences
  include Agents::PermissionMethods
  include ::UtilityConcerns::CentralService
  include ::InstanceManagementConcerns::SandboxConcern
  include ::AgentLicenseChangeConcern
  include FsRabbitMq::Publisher
  include Enrichment::Constant
  include AgentsHelper
  include ::InfraConcerns::BigBrother
  include SecurityNotification
  include Gamification::GamificationUtil
  include ::AgentScorePoints
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::UserCentralConcern
  include ::FreshidConcerns::Syncable
  include Workspaces::Managers::Base
  include ::Cache::Memcache::AgentConfig

  before_destroy :check_for_associated_tickets

  concerned_with :associations, :constants
  include ::Agent::Associations
  include ::Agent::Constants

  before_destroy :remove_escalation
  before_destroy :store_agent_groups,  prepend: true

  accepts_nested_attributes_for :user
  accepts_nested_attributes_for :agent_groups, allow_destroy: true
  before_save :set_user_scope, :create_model_changes
  after_commit :enqueue_round_robin_process, on: :update
  after_commit :destroy_agent_canned_responses, :destroy_agent_scenarios, :nullify_dependent, :agent_destroy_cleanup, on: :destroy
  after_commit :agent_create_notification_to_admins, on: :create
  after_commit :update_project_service, on: :destroy, if: -> { Account.current.features_included?(:project) }
  after_commit :set_approval_mapping, if: -> { Account.current.features_included?(:secret_groups) }
  after_commit :update_agent_caches, on: :update
  after_commit :update_dependency_im_configuration, on: :create
  after_destroy :cancel_approvals
  after_destroy :cancel_pending_rest_group_approvals, if: -> { Account.current.features_included?(:secret_groups) }
  after_destroy :check_and_manual_publish_to_rmq
  after_destroy :remove_freshcaller_agent
  after_destroy :change_dashboard_ownership
  after_destroy :revoke_roles_and_workspaces
  after_destroy :remove_agent_group_mapping, if: :product_group_sync_enabled?
  handle_sandbox_operation parent_module: 'user', parent_column: :user_id
  populate_api_name api_name_generator: ->(instance) { instance.user.api_name }

  after_save :sync_fid_product_group , if: -> { product_group_sync_enabled? && !( Account.current.aloha_signup? ) }
  before_save :set_existing_agent_group_ids , if: :product_group_sync_enabled?

  central_publishable central_target: :agent, blueprint: AgentBlueprint
  validates_presence_of :user_id
  # validate :only_primary_email, :on => [:create, :update] moved to user.rb

  attr_accessor :approval_mapping_hash, :requested_by, :skip_agent_create_admin_email, :through_im_sandbox, :destroyed_agent_groups, :existing_group_ids
  xss_sanitize :only => [:signature_html], :html_sanitize => [:signature_html]

  scope :with_conditions, lambda { |conditions| where(conditions) }
  scope :full_time_agents, -> { where(occasional: false, 'users.deleted': false, license_type: Agent.license_types['it_agent']) }
  scope :full_time_business_agents, -> { where(occasional: false, 'users.deleted': false, license_type: Agent.license_types['business_agent']) }
  scope :occasional_agents, -> { where(occasional: true, 'users.deleted': false, license_type: Agent.license_types['it_agent']) }
  scope :occasional_business_agents, -> { where(occasional: true, 'users.deleted': false, license_type: Agent.license_types['business_agent']) }
  scope :list, -> { includes(:user).order(:name) }
  scope :freshworks_support_agents, -> { where('agent_type = ?', Agent::FRESHWORKS_AGENT_TYPE) }
  scope :ai_agents, -> { where(agent_type: agent_types['ai_agent']) }

  scope :all_deactivated_agents, -> { where(["users.helpdesk_agent = true and users.deleted = true and (users.user_role is null or users.user_role NOT IN (?))", [User::USER_TYPE_CODE[:system_user], User::USER_TYPE_CODE[:guest_user]]]).order('users.name' => 'asc', 'users.string_uc02' => 'asc') }
  delegate :configuration_label, to: :user

  enum license_type: {
    it_agent: 1,
    business_agent: 2
  }
  enum agent_type: {
    default: 1,
    fs_support: 2,
    ai_agent: 3
  }.freeze


  def wrapped_license_type
    Agent::LICENSE_TYPE_MAPPING[license_type.to_sym]
  end

  def department_names
    names = []
    department_users.each do |dept|
      names << CGI.unescapeHTML(dept.department.name) if dept.department.try(:name).present?
    end
    names.presence
  end

  def set_existing_agent_group_ids
    self.existing_group_ids = agent_groups.where.not(id: nil).pluck(:group_id).map(&:to_s)
  end

  def sync_fid_product_group
    update_product_group_attributes
  end
  def self.technician_list account_id
    User.joins("INNER JOIN agents ON agents.user_id = users.id AND agents.account_id = users.account_id").where(account_id: account_id, deleted: false).order(:name, :string_uc02)
  end

  def signature_htm
    self.signature_html
  end

  # for user_emails
  # def only_primary_email
  #   self.errors.add(:base, I18n.t('activerecord.errors.messages.agent_email')) unless (self.user.user_emails.length == 1)
  # end

  # State => Fulltime, Occational or Deleted
  #
  def self.filter_records(params, order = "name", order_type = "ASC", page = 1, per_page = 20)
    state = params[:state] || 'active'
    letter = params[:letter] || ''
    page = params[:page] || page
    order = "name" unless order && AgentsHelper::AGENT_SORT_ORDER_COLUMN.include?(order.to_sym)
    order_type = "ASC" unless order_type && AgentsHelper::AGENT_SORT_ORDER_TYPE.include?(order_type.to_sym)
    final_order = (order.to_s == "last_request_at") ? Arel.sql("COALESCE(GREATEST(users.last_request_at, users.current_login_at), users.last_request_at, users.current_login_at) #{order_type}") : "#{order} #{order_type}"
    final_order.concat(", string_uc02 #{order_type}") if order.to_s == "name"
    filter_condition(state, letter, params[:license_type]).includes(user: :avatar).order(final_order).paginate(per_page: per_page, page: page)
  end

  def self.filter_condition(state, letter, license_type = nil)
    unless "deactivated".eql?(state)
      ret = where(users: {deleted: false}, occasional: "occasional".eql?(state))
    else
      ret = where(users: {deleted: true})
    end
    if business_agent_addon_or_creation_flow
      license_type = license_type || 'it_agent'
      ret = ret.where(agents: { license_type: license_types[license_type] })
    end
    ret = ret.where("users.name like ?", "#{letter}%") if letter.present?
    ret
  end

  def assumable_agents(portal = nil)
    portal_host = portal.host if ::Account.current.multiple_portals_itsm_enabled? && portal.present? && portal.host.present?
    account.agents_from_cache.map do |agent|
      next if portal_host.present? && portal.login_config.login_type_specific? && !user.cached_accessible_portal_ids.include?(portal.id)

      agent.user if user.can_assume?(agent.user)
    end.compact
  end

  # This method returns true if atleast one of the groups that he belongs to has round robin feature
  def in_round_robin?
    return agent_groups.joins(:group).where(groups: {ticket_assign_type: Group::TICKET_ASSIGN_TYPE[:round_robin]}, agent_groups: {observer: false}).count > 0
  end

  def signature_value
    self.signature_html || (RedCloth.new(self.signature).to_html unless @signature.blank?)
  end

  def remove_escalation
    Group.update_all_in_batches({escalate_to: nil, assign_time: nil}, { account_id: account_id, escalate_to: user_id }, {
      exec_method_name: { push_to_central_v2: nil }
    })
    clear_group_cache
    # Remove workspace group cache
    user.workspaces.each { |workspace| workspace.clear_workspace_groups_from_cache }
  end

  def revoke_roles_and_workspaces
    user.revoke_roles_and_workspaces_of_user(id)
    # clearing cache as the workspace privileges are updated without a callback in somecases.
    user.clear_privileged_workspaces_cache
    user.clear_workspace_privileges_from_cache
    user.clear_user_acl_properties_cache
  end

  def clear_group_cache
    MemcacheKeys.delete_from_cache(MemcacheKeys.key(:account_groups, self.account_id))
  end

  def update_availability
    ServiceObjects::Agent::AvailabilityUpdater.new(agent: self).call
  end

  def update_round_robin_cache
    ServiceObjects::Agent::RoundRobinCacheUpdater.new(agent: self).call
  end

  def to_xml(options = {})
    options.merge!(API_OPTIONS)
    super(options)
  end

  def as_json(options = {})
    options.merge!(API_OPTIONS)
    json_hash = super options
    json_hash["agent"]["ticket_permission"] = nil
    json_hash["agent"].delete("scopes")
    json_hash['agent'].delete('availability_mode') unless Account.current.itsm_agent_availability?
    json_hash
  end

  def create_model_changes
    @model_changes = self.changes
    if self.changes["scopes"]
      @model_changes["agent_scopes"] = self.get_scope
      @model_changes["agent_scopes_adv"] = {} if new_record?
    end
    @model_changes
  end

  def enqueue_round_robin_process
    return unless @model_changes.key?(:available)
    SidekiqWorker.enqueue(Helpdesk::ToggleAgentFromAllGroups,
                          { account_id: account.id,
                            user_id: user_id })
  end

  def parse_model_changes(_changes)
    _changes.delete(:agent_scopes)
    _changes.delete(:agent_scopes_adv)
    _changes = convert_custom_field_changes_format(_changes)
    _changes
  end

  def parse_scope_changes(scope_changes)
    {}.tap do |hsh|
      matching_scopes_adv.each do |mod, scp_hsh|
        res_hsh = {}
        res_hsh[:scope_access] = [DONT_CARE_VALUE, scp_hsh[:scope]]
        old_groups = scope_changes.blank? ? [] : scope_changes[mod][:groups].to_a
        new_groups = scp_hsh[:groups].to_a
        combined_grps = old_groups | new_groups
        res_hsh[:spec_group_access] = { add: combined_grps - old_groups, remove: combined_grps - new_groups }
        hsh[mod] = res_hsh
      end
    end
  end

  def destroy_agent_canned_responses
    account.canned_responses.only_me(user).destroy_all
  end

  def destroy_agent_scenarios
    account.scn_automations.only_me(user).destroy_all
  end

  def agent_destroy_cleanup
    SidekiqWorker.enqueue(AgentDestroyCleanup, { user_id: self.user_id })
  end

  def get_path
    Rails.application.routes.url_helpers.agent_path(self)
  end

  def schedule_based_availability_update?
    availability_mode == AVAILABILITY_UPDATE_MODES[:scheduled]
  end

  def name
    user.name
  end

  def email
    user.email
  end

  def to_s
    name.blank? ? email : name
  end

  def deleted?
    user.deleted?
  end
  alias_method :deactivated?, :deleted?
  alias_method :deactivated_agent?, :deleted?

  def freshworks_support_agent?
    agent_type == 'fs_support'
  end

  def ai_agent?
    agent_type == 'ai_agent'
  end
  # Used by API V2
  def self.api_filter(agent_filter)
    {
      occasional: {
        conditions: { occasional: true }
      },
      fulltime: {
        conditions: { occasional: false }
      },
      type: {
        conditions: { agent_type: AGENT_TYPES_ENUM[agent_filter.type&.to_sym] }
      },
      email: {
        conditions: [ "users.email = ? ", agent_filter.email ]
      },
      phone: {
        conditions: [ "users.phone = ? ", agent_filter.phone ]
      },
      mobile: {
        conditions: [ "users.mobile = ? ", agent_filter.mobile ]
      },
      external_id: {
        conditions: [ "users.external_id = ? ", agent_filter.external_id ]
      },
      has_logged_in: {
          conditions: [ "users.active = ?", true ]
      },
      has_not_logged_in: {
          conditions: [ "users.active = ?", false ] 
      },
      active: {
          conditions: [ "users.deleted = ?", false ] 
      },
      deactive: {
          conditions: [ "users.deleted = ?", true ] 
      }
    }
  end

  def self.get_agents_count_by_tab
    if Account.current.er_fw_support_mode?
      Agent.select("count(if(occasional = false and agent_type = #{Agent.agent_types['default']} and deleted = false, 1, null)) as active_count,
      count(if(occasional = true and agent_type = #{Agent.agent_types['default']} and deleted = false, 1, null)) as occasional_count,
      count(if(deleted = true, 1, null)) as deactivated_count").joins("INNER JOIN users on users.account_id = agents.account_id
      and users.id = agents.user_id").where("agents.account_id = #{Account.current.id}").first
    else
      Agent.select("count(if(occasional = false and deleted = false, 1, null)) as active_count,
      count(if(occasional = true and deleted = false, 1, null)) as occasional_count,
      count(if(deleted = true, 1, null)) as deactivated_count").joins("INNER JOIN users on users.account_id = agents.account_id
      and users.id = agents.user_id").where("agents.account_id = #{Account.current.id}").first
    end
  end

  def self.get_agents_count_by_license_and_tab(license_type)
    if Account.current.er_fw_support_mode?
      Agent.select("count(if(occasional = false and agent_type = #{Agent.agent_types['default']} and deleted = false, 1, null)) as active_count,
      count(if(occasional = true and agent_type = #{Agent.agent_types['default']} and deleted = false, 1, null)) as occasional_count,
      count(if(deleted = true, 1, null)) as deactivated_count").joins("INNER JOIN users on users.account_id = agents.account_id
      and users.id = agents.user_id").where("agents.account_id = #{Account.current.id} and agents.license_type = #{license_types[license_type]}").first
    else
      Agent.select("count(if(occasional = false and deleted = false, 1, null)) as active_count,
      count(if(occasional = true and deleted = false, 1, null)) as occasional_count,
      count(if(deleted = true, 1, null)) as deactivated_count").joins("INNER JOIN users on users.account_id = agents.account_id
      and users.id = agents.user_id").where("agents.account_id = #{Account.current.id} and agents.license_type = #{license_types[license_type]}").first
    end
  end

  # Sandbox Sync related callbacks starts here
  def trigger_sb_pre_delete_callbacks
    check_for_associated_tickets
    destroy_agent_canned_responses
    destroy_agent_scenarios
    nullify_dependent
    agent_destroy_cleanup
    cancel_approvals
  end

  def trigger_sb_post_delete_callbacks
    check_and_manual_publish_to_rmq
    trigger_sb_central_changes
  end

  def trigger_sb_post_create_callbacks
    trigger_sb_central_changes
    sync_extensions_fid(:create)
  end

  def trigger_sb_central_changes
    collect_model_changes
    push_to_central_v2
  end
  # Sandbox Sync related callbacks ends here

  def excluded_groups
    awaiting_approvals = awaiting_approval_groups
    all_groups = if account.secret_groups_enabled?
                  account.groups_from_cache.reject { |group| group if awaiting_approvals.include?(group.id) }
                 else
                  account.groups_from_cache
                 end
    all_groups - groups
  end

  def awaiting_approval_groups
    account.approval_module_mappings.requested.where(actionable_data: user_id, actionable_type: 'Group').map(&:actionable_id).uniq
  end

  def points=(val)
    BaseRedis.set_key(agent_score_key, val)
    points_will_change!
  end

  def assume_identity_audit(assumed_identity)
    @agent_assumed = assumed_identity
    original_id = Current.original_user
    original_name = Account.current.technicians.select(:name, :string_uc02).find_by(id: original_id)&.name
    @actor = Enrichment::Actor.new({id: original_id, name: original_name, original_user_id: original_id, original_user_name: original_name})
    collect_model_changes
    push_to_central_v2
  end

  def scoreboard_level
    return nil unless gamification_feature?(Account.current)
    Account.current.scoreboard_levels.index(agent_level)&. + 1
  end

  def agent_level
    workspace_privileges.select { |wp| wp.workspace_id == Workspace.primary_workspace_display_id }.try(:first) &.level
  end

  def only_leader_groups(workspace_id = nil)
    restricted_account_groups = account.groups.restricted.where(agent_groups: {leader: true})
    restricted_account_groups = restricted_account_groups.where(workspace_id: workspace_id) if workspace_id.present?
    leader_groups(workspace_id) - restricted_account_groups.joins(:agent_groups).where.not(agent_groups: {user_id: user_id})
  end

  def leader_groups(workspace_id = nil)
    agent_groups = groups.restricted.where(agent_groups: {leader: true})
    workspace_id.nil? ? agent_groups : agent_groups.where(workspace_id: workspace_id)
  end

  def only_gatekeeper_workspaces
    gatekeeper_workspaces - account.workspaces.restricted.joins(:workspace_privileges).where.not(workspace_privileges: {user_id: user_id}).where(workspace_privileges: {leader: true})
  end

  def filter_sole_manager_workspaces(workspaces)
    workspace_ids = workspaces.map(&:display_id)
    sole_manager_ws_ids = Agent.all_sole_workspace_managers(workspace_ids: workspace_ids)[user_id] || []
    workspaces.select { |ws| sole_manager_ws_ids.include?(ws.display_id) }
  end

  def self.exclude_ba_agents(user_ids)
    Agent.where(user_id: user_ids, license_type: Agent.license_types['it_agent']).pluck(:user_id)
  end

  def gatekeeper_workspaces_with_role(role_id)
    workspace_ids_by_role = user.user_roles.where(role_id: role_id).select('DISTINCT workspace_id').pluck(:workspace_id)
    workspaces.restricted.where(display_id: workspace_ids_by_role)
  end

  def sole_manager_in_workspace?(workspace_id, use_preloaded_cache: false)
    if use_preloaded_cache
      ::Workspaces::Managers::Base.cached_sole_manager_workspaces(user_id).include?(workspace_id)
    else
      workspace_managers = Account.current.workspace_privileges
                                  .where(workspace_id: workspace_id, leader: true)
                                  .pluck(:user_id)
      workspace_managers.size == 1 && workspace_managers.first == user_id
    end
  end

  def workspace_leader?(workspace_id)
    workspace_privileges.where(workspace_id: workspace_id).first&.leader
  end

  def gatekeeper_workspaces
    workspaces.restricted.where(workspace_privileges: {leader: true})
  end

  def self.all_sole_workspace_managers(workspace_ids: [])
    sole_manager_workspaces_mapping = {}
    user_workspaces = WorkspacePrivilege.where(leader: true)
    user_workspaces = user_workspaces.where(workspace_id: workspace_ids) if workspace_ids.present?
    user_workspaces.group(:workspace_id)
                   .having('COUNT(user_id) = 1')
                   .pluck('MIN(user_id)', :workspace_id)
                   .each do |user_id, workspace_id|
      sole_manager_workspaces_mapping[user_id] = (sole_manager_workspaces_mapping[user_id] || []) << workspace_id
    end
    sole_manager_workspaces_mapping
  end

  def collect_properties_v2(options = {})
    @actor = Enrichment::Actor.new({id: requested_by.id, name: requested_by.name}) if requested_by
    options[:meta] = options[:meta] || {}
    options[:meta][:tmp_custom_fields_new_format] = BaseRedis.key_exists?(Redis::RedisKeys::USER_CENTRAL_PAYLOAD_NEW)
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

  def update_agent_caches
    return if (@model_changes.keys & AGENT_CACHE_CLEAR_ATTRIBUTES).blank?
    user.clear_agent_list_cache
  end

  def clone_esm_groups_roles(cloned_agent)
    # For biz agents global roles shouldn't be cloned
    biz_agent_condition = Agent::LICENSE_TYPE_REVERSE_MAPPING['business'].eql?(license_type.to_sym) ? "workspace_id != #{Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}" : {}
    cloned_agent.user.user_roles.where(user_role_condition(biz_agent_condition)).find_each { |obj| save_cloned_obj(obj.dup) }
    handle_agent_groups_for_cloned_agent(cloned_agent)
    clone_workspace_privileges(cloned_agent, biz_agent_condition) # workspace priv are cloned
  end

  def user_role_condition(biz_agent_condition)
    copilot_roles = Account.current.copilot_enabled_roles
    return biz_agent_condition unless Account.current.freddy_copilot_addon? && Account.current.available_co_pilot_count <= 0 && copilot_roles.present?
    copilot_roles_condition = "role_id not in (#{copilot_roles.join(', ')})"
    biz_agent_condition.present? ? "#{biz_agent_condition} and #{copilot_roles_condition}" : copilot_roles_condition
  end

  def handle_agent_groups_for_cloned_agent(agent_cloned_from)
    approval_accessor = Hash.new { |hash, key| hash[key] = [] }
    agent_cloned_from.agent_groups.includes(:group).find_each do |agent_group|
      if agent_group.group.approval_required?
        approval_action = get_restricted_group_approval_action(agent_group.leader?, agent_group.observer?)
        approval_accessor[approval_action] << agent_group.group_id
      else
        save_cloned_obj(agent_group.dup)
      end
    end
    self.approval_mapping_hash = approval_accessor
    set_approval_mapping
  end

  def agent_points_changed?
    points_changed?
  end

  def workspace_info # used in API v2
    workspace_privileges.exclude_archived_workspace.map do |ws_priv|
      next if ws_priv.workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
        { workspace_id: ws_priv.workspace_id, scoreboard_level_id: ws_priv.scoreboard_level_id, points: ws_priv.points }
    end.reject(&:blank?)
  end

  def scoreboard_level_id_updated?
    scoreboard_level_id_changed?
  end

  def groups_hash(workspace_id = nil, workspace_name = nil)
    groups = []
    agent_groups_data = workspace_id.nil? ? agent_groups.includes(:group) : agent_groups.includes(:group).where(workspace_id: workspace_id)
    agent_groups_data.find_each do |agent_group|
      groups << {
        id: agent_group.group_id,
        name: agent_group.group.name,
        leader: agent_group.leader,
        observer: agent_group.observer,
        workspace_id: workspace_id,
        workspace_name: workspace_name
      }
    end
    groups
  end

  def roles_hash(workspace_id = nil, workspace_name = nil)
    roles = []
    agent_groups = {}.tap { |hash| groups.select(:id, :name).map { |group| hash[group.id] = group } }
    user_roles_data = workspace_id.nil? ? user.user_roles.includes(:role).group_by(&:role_id) : user.user_roles.includes(:role).where(workspace_id: workspace_id).group_by(&:role_id)
    user_roles_data.each do |role_id, user_roles|
      user_role = user_roles.first
      role_type = Itil::RolesConstants::ROLE_TYPES[user_role.role.role_type]
      scope_groups_hash = map_scope_groups(user_roles, agent_groups)
      roles << {
        id: role_id,
        name: user_role.role.name,
        role_type: Itil::RolesConstants::SERVERLESS_ROLE_TYPES.fetch(role_type.to_sym, role_type),
        scope: User::TOKEN_MAPPING_BY_SCOPE[user_role.scope],
        scope_groups: scope_groups_hash,
        workspace_id: workspace_id,
        workspace_name: workspace_name
      }
    end
    roles
  end

  def save_agent!(user_params, agent_params)
    assign_attributes(agent_params)
    if occasional == false
      # convert to occasional if limit reached
      check_business_agent_limit if new_business_team_addon_agent?
      check_agent_limit if should_check_limit?
      return raise ActiveRecord::RecordInvalid.new(self) unless errors[:agent_limit].empty?
    end

    ActiveRecord::Base.transaction do
      if user.present?
        update_params = user_params
        update_params[:through_im_sandbox] = true
        update_params[:api_token] = user_params.delete(:single_access_token)
        user_obj = UserUpdateService.new({ user_params: update_params, agent_obj: self, user_id: user.id }).call
        raise ActiveRecord::RecordInvalid.new(self) if user_obj.nil?
      else
        user_params[:through_im_sandbox] = true
        user_params[:api_token] = user_params.delete(:single_access_token)
        user_obj = UserCreateService.new({user_params: user_params, agent_obj: self}).call
        raise ActiveRecord::RecordInvalid.new(self) if user_obj.nil?
        self.user_id = user_obj.id
      end
      save!
    end
  end

  # modules: [:ticket, :change, :problem]
  # privilege_type: :view (default) or :edit
  def module_permissions_of_workspaces(modules:, privilege_type: :view)
    ServiceObjects::Agent::ModulePermissionsBuilder.new(agent: self, modules: modules, privilege_type: privilege_type).call
  end

  def push_association_to_central(central_changes = {})
    @central_changes = central_changes
    push_to_central_v2
  end

  def push_agent_to_route_iq
    push_to_central_v2(collect_properties_v2({payload_type: IntelligentAssignment::Public::Constants::SYNC_PAYLOAD_TYPES[:agent]}))
  end

  def update_timestamp_and_push_to_central
    update_columns(updated_at: Time.zone.now)
    push_to_central_v2
  end

  def support_agent_create_notification_to_admins(user, options)
    subject = 'mailer_notifier.security_notification.support_agent_create.admin.subject'
    file_name = 'admin_notify_add_fs_support_agent'
    notify_admins(user, subject, file_name, nil, options)
    end

  def support_agent_create_notification_to_agent(user, options)
    options[:account_name] = account.portal_name
    options[:domain_url] = "https://#{account.organisation.domain}/login/support"
    subject = I18n.t('mailer_notifier.security_notification.support_agent_create.agent.subject', account_name: options[:account_name])
    SecurityEmailNotification.send_with_sidekiq(:fs_support_agent_mail, user, subject, options)
  end

  def update_user_work_schedule_im_dependencies
    user.update_work_schedule_im_dependencies
  end

  def product_group_sync_enabled?
    BaseRedis.get_key(Redis::RedisKeys::AMS_PRODUCT_GROUP_SYNC_DISABLED) != 'true'
  end

  private

  def remove_agent_group_mapping
    current_group_ids = destroyed_agent_groups&.map { |ag| ag.group_id.to_s } || []
    Rails.logger.info "[RemoveAgentGroupMapping] Current group IDs to unmap: #{current_group_ids.inspect}"
    return unless current_group_ids.any?
    params = {
      product_group_ids_to_unmap: current_group_ids
    }

    Rails.logger.info "updating Freshid user #{user.freshid_user_id} with params: #{params.inspect}"

    res = Freshid::V2::Models::User.new(id: user.freshid_user_id)
                                   .update({}, nil, false, { account_identifier: account.freshid_account_id.to_s}, {}, params)
    Rails.logger.error "[FID GroupSync Update] Failed to update agent #{user.freshid_user_id} with params: #{params.inspect}" if res.nil? || res == false

    # Increment version after successful user product group unmapping
    Users::Permissions::VersionManager.increment_if_successful(res)
    res
  end

  def update_product_group_attributes
    added_ids, removed_ids = compute_group_id_deltas
    Rails.logger.info "computed group ID deltas - Added: #{added_ids.inspect}, Removed: #{removed_ids.inspect}"

    return unless added_ids.any? || removed_ids.any?

    params = {
      product_group_ids_to_map: added_ids,
      product_group_ids_to_unmap: removed_ids
    }

    Rails.logger.info "updating Freshid user #{user.freshid_user_id} with params: #{params.inspect}"

    res = Freshid::V2::Models::User.new(id: user.freshid_user_id)
                             .update({}, nil, false, { account_identifier: account.freshid_account_id.to_s}, {}, params)

    Rails.logger.error "[FID GroupSync Update] Failed to update agent #{user.freshid_user_id} with params: #{params.inspect}" if res.nil? || res == false

    # Increment version after successful user product group mapping/unmapping
    Users::Permissions::VersionManager.increment_if_successful(res)
    res
  end

  def compute_group_id_deltas
    current_group_ids = agent_groups.where.not(id: nil).pluck(:group_id).map(&:to_s)
    added_ids = current_group_ids - (existing_group_ids || [])
    removed_ids = (existing_group_ids || []) - current_group_ids
    [added_ids, removed_ids]
  end

  def self.business_agent_addon_or_creation_flow
    Account.current.business_agent_type_addon? || (!Account.current.msp_account? && Account.current.plan_name.in?([:enterprise, :pro]))
  end

  def update_dependency_im_configuration
      return false if Account.current.cloned_account? && !Account.current.cloned_instance.completed?
      return unless can_populate_configuration?
      compute_dependencies(configuration)
    end

    def check_business_agent_limit
      errors.add(:agent_limit, :max_business_agent_reached, max_count: Account.current.subscribed_business_agent_licenses) if ApiUserHelper.business_agent_limit_reached?
    end

    def new_business_team_addon_agent?
      return false if Account.current.esm_cloud_type?
      if new_record?
        Agent::LICENSE_TYPE_REVERSE_MAPPING[wrapped_license_type] == :business_agent
      else
        converted_to_business_agent?
      end
    end

    def converted_to_business_agent?
      return false if new_record?
      license_type_previously_changed? && Agent::LICENSE_TYPE_REVERSE_MAPPING[wrapped_license_type] == :business_agent
    end

    def check_agent_limit
      agent_limit_reached, _ = ApiUserHelper.agent_limit_reached?
      self.occasional = true if agent_limit_reached
    end

    def should_check_limit?
      return false if new_business_team_addon_agent?
      if new_record?
        Agent::LICENSE_TYPE_REVERSE_MAPPING[wrapped_license_type] == :it_agent
      else
        converted_to_it_agent? || (occasional_previously_changed? && occasional == true)
      end
    end

    def converted_to_it_agent?
      return false if new_record?
      (license_type_changed? || license_type_previously_changed?) && Agent::LICENSE_TYPE_REVERSE_MAPPING[wrapped_license_type] == :it_agent
    end

    def map_scope_groups(user_roles, agent_groups)
      scope = user_roles.first.scope
      if scope == User::SCOPE_MAPPING_BY_TOKEN["specified_groups"]
        user_roles.map(&:group_id).map { |group_id| { id: group_id, name: agent_groups[group_id]&.name } }
      else
        []
      end
    end

    def clone_workspace_privileges(cloned_agent, biz_agent_condition)
      # cloned_agent.workspace_privileges represent the workspace priv from the agent is cloned from
      # user.workspace_privileges represent the self agent where the global workspace would already be created here.
      cloned_agent.workspace_privileges.where(biz_agent_condition).find_each do |obj|
        if obj.workspace_id.eql?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
          cloned_obj = user.workspace_privileges.find_by(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID )
        end
        cloned_workspace_privilege = cloned_obj || obj.dup
        cloned_workspace_privilege.populate_privileges_and_scopes # recalculation necessary when some of the roles get filtered in cloning process
        cloned_workspace_privilege.api_name = user.api_name
        save_cloned_obj(cloned_workspace_privilege, true)
      end
    end

    def save_cloned_obj(cloned_obj, set_leader = false)
      cloned_obj.leader = false if set_leader # Added for restricted workspaces
      cloned_obj.user_id = user.id
      cloned_obj.save!
    end

    def user_update_attributes
      fields =  %w(scoreboard_level_id)
      fields << 'license_type'
      fields.concat(%w[occasional signature_html])
      fields
    end

    def push_user_to_central?
      return false unless transaction_include_any_action?([:update])
      @central_changes.present? && user_update_attributes.any? { |agent_attribute| @central_changes.key?(agent_attribute) }
    end

    def agent_create_notification_to_admins
      return if skip_admin_notification? || skip_agent_create_admin_email
      subject = WorkspaceStrategies::Helpers::Agent.fetch('admin_notification_subject')
      roles_name = user.roles.map(&:name)
      file_name = WorkspaceStrategies::Helpers::Agent.fetch('admin_notification_file_name')
      options = WorkspaceStrategies::Helpers::Agent.fetch('admin_notification_additional_params', user)
      notify_admins(user, subject, file_name, roles_name, options)
    end

    def skip_admin_notification?
      account.contact_info[:email] == user.email || Thread.current["notifications_#{Account.current.try(:id)}"] || deleted? || Current::PartnerMigration.partner_migration_enabled?
    end

    def update_project_service
      SidekiqWorker.enqueue( UpdateProjectModule, {data: {model: self.class.name, id: user_id}})
    end

    # update scopes needed in new ACL as well because for view_privilege checks we are still using the scopes of the agent instead of privileges_adv due to performance factor
    # we construct the scopes of the agent from privileges_adv from which the scope where the user has view privilege for specific module can be fetched.
    # the scopes in agent module used only for view_privilege, for other privielges still privileges_adv only is used.
    def set_user_scope
      user_scope = {}
      self.scopes = acl_view_privilege_scopes
    end

    def cancel_approvals
      return if Account.current.approvals_writes_to_service?
      return unless user.deleted?
      user.approvals.requested_approvals.each { |approval| approval.cancel! if approval.approvable.is_a?(Itil::Change) }
    end

    def cancel_pending_rest_group_approvals
      pending_membership_approvals = account.approval_module_mappings.requested.agent_actions.where(actionable_data: user_id)
      pending_membership_approvals.each do |approval_mapping|
        approval_mapping.approvals.each { |approval| approval.update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]) }
        approval_mapping.update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
      end
    end

    def set_approval_mapping
      return unless @approval_mapping_hash
      approval_groups = account.groups.where(id: @approval_mapping_hash.values.flatten).index_by(&:id)
      to_be_cancelled_approvals = account.approval_module_mappings.where(actionable_id: @approval_mapping_hash[:cancellation], actionable_data: user_id).index_by(&:actionable_id)
      @approval_mapping_hash.each do |action, group_ids|
        group_ids.each do |group_id|
          if action == :cancellation
            approval_mapping = to_be_cancelled_approvals[group_id]
            approval_mapping.approval_status = ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:cancelled]
            approval_mapping.save
          else
            approval_mapping = approval_groups[group_id].approval_module_mappings.new
            approval_mapping.workspace_id = approval_groups[group_id].workspace_id
            approval_mapping.actionable_data = user_id
            approval_mapping.approval_status = ApprovalModuleMapping::APPROVAL_KEYS_BY_TOKEN[:requested]
            approval_mapping.actionable_method = ApprovalModuleMapping::ACTIONABLE_METHODS_KEYS_BY_TOKEN[action]
            approval_mapping.save
          end
        end
      end
      # clear this hash to handle duplicate data addition in approval mapping
      @approval_mapping_hash = nil
    end

    def nullify_dependent
      SidekiqWorker.enqueue(NullifyAgentDependents, { user_id: user_id } )
    end

    def collect_model_changes
      super()
      if @central_changes.present? && transaction_include_any_action?([:create])
        @central_changes.merge!({
          roles: {
            add: user.user_roles.includes(:role).map { |user_role| {id: user_role.role_id, name: user_role.role.name} }
          }
        })
      end
      @central_changes = {@agent_assumed ? :assumed_agent : :reverted_agent => [@actor.original_user_name, name]} unless @agent_assumed.nil?
      @central_changes
    rescue => e
      NewRelic::Agent.notice_error(e)
      @central_changes = nil
    end

    def push_to_central_v2?
      central_v2_operation.eql?(:destroy) || (@model_changes.keys - ["points"]).any?
    end

    def push_to_central_v2(params = collect_properties_v2)
      if push_user_to_central?
        user_params = user.collect_properties_v2
          model_changes_fields = ["license_type", "occasional", "signature_html", :scoreboard_level]
          user_changes = @central_changes.key?(:scoreboard_level_id) ? @central_changes.merge({ scoreboard_level: get_scoreboard_level_changes }) : @central_changes
          user_params[:central_changes][:model_changes] = user_changes.slice(*model_changes_fields)
        super(user_params)
        generate_event_id
      end
      params[:central_changes][:model_changes] = @central_changes || {}
      params[:central_changes][:model_changes].merge!(collect_destroy_ag_changes) if central_v2_operation.eql?(:destroy) && destroyed_agent_groups.present?
      super(params)
    end

    def collect_destroy_ag_changes
      {
        groups: {
          remove: destroyed_agent_groups.map { |ag| { agent_group_id: ag.id, id: ag.group_id } }
        }
      }
    end

    def store_agent_groups
      # Store the associated agent groups before destroy
      self.destroyed_agent_groups = agent_groups.to_a
    end

    def get_scoreboard_level_changes
      [
        account.scoreboard_levels.find_by(id: @central_changes[:scoreboard_level_id][0])&.name,
        agent_level.name
      ]
    end

    def check_for_associated_tickets
      @associated_ticket_ids = ActiveRecord::Base.execute("select id from helpdesk_tickets where account_id = ? and responder_id = ? ", Account.current.id, user_id).collect { |item| item[0] }
    end

    def check_and_manual_publish_to_rmq
      if @associated_ticket_ids.present?
        user.publish_to_rabbitmq('agent', 'destroy', { associated_ticket_ids: @associated_ticket_ids, skip_comparison: true })
      end
    end

    def remove_freshcaller_agent
      account.freshcaller_account and account.freshcaller_account.user_credentials.where(:user_id => self.user_id).destroy_all
    end

    def change_dashboard_ownership
      SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {agent_deleted: user_id, current_user_id: User.current&.id})
    end

  def current_context
    user.account
  end

  def agent_points_change
    points_will_change!
  end

  def levelup_context_id
    nil
  end
end

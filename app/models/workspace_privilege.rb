# frozen_string_literal: true
class WorkspacePrivilege < ApplicationRecord
  include ::InstanceManagementConcerns::SandboxConcern
  self.primary_key = :id
  include Agents::PermissionMethods
  include WorkspacePrivileges::Acl::ModelHelper

  include Users::Activator
  include ::UtilityConcerns::CentralService
  include Enrichment::Constant
  include ::AgentScorePoints
  include DataVersion::Model
  include Cache::Memcache::Itil::Filters::CustomItilFilter
  include ::InstanceManagementConcerns::ApiNameGenerator
  include Itil::Public::Concerns::AssociationUpdater
  include Workspaces::Managers::Base
  include FreshidWorkspaceMapping

  FRESHID_WORKSPACE_RELATION = Workspace::WORKSPACE_RELATION_HAS_ACCESS_TO

  # include ::InstanceManagement::ConfigurationConcern

  belongs_to_account
  belongs_to :workspace, class_name: 'Workspace', inverse_of: :workspace_privileges, primary_key: :display_id
  belongs_to :user, class_name: 'User', inverse_of: :workspace_privileges
  belongs_to :agent, class_name: 'Agent', inverse_of: :workspace_privileges, foreign_key: 'user_id', primary_key: 'user_id'
  belongs_to :level, class_name: 'ScoreboardLevel', foreign_key: 'scoreboard_level_id'
  has_many :achieved_quests, -> (ws_priv) { where("user_id = #{ws_priv.user_id}") }, class_name: 'AchievedQuest', through: :workspace
  after_destroy_commit :delete_email_notification_agents

  after_commit :update_event_uuid
  after_commit :send_freddy_metrics_to_baikal
  delegate :update_es_index, to: :user, allow_nil: true
  delegate :name, :clear_cache, to: :user
  scope :exclude_archived_workspace, -> { where.not(workspace_id: Account.current.archived_ws_ids_from_cache) if Account.current.archived_ws_ids_from_cache.present? }
  scope :non_global, -> { where.not(workspace_id:Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) }
  scope :exclude_archived_ws, -> { where(workspace_id: Account.current.workspaces_from_cache_by_display_ids.keys) }

  PERMITTED_PARAMS = [:privileges_adv, :user_id, :workspace_id, :scopes]

  ANALYTICS_MODULE_PRIVILEGE_MAPPING = {
    orchestration: :analytics_view_orchestration,
    group: :analytics_view_groups,
    oncall_schedule: :analytics_view_oncall,
    oncall_notification: :analytics_view_oncall
  }.deep_freeze

  ANALYTICS_PRIVILEGES = ANALYTICS_MODULE_PRIVILEGE_MAPPING.values.freeze

  serialize :privileges_adv, Hash
  validates :user_id, :account_id, :workspace_id, presence: true
  handle_record_not_unique(index: 'index_workspace_privileges_on_account_id_workspace_id_user_id', message: { user_id: :taken })
  delegate :agent?, :agent, :play_god_admin?, to: :user
  before_save :populate_privileges_and_scopes, unless: :deactivated_user?
  after_commit :clear_cache
  after_commit :clear_workspace_manager_cache
  after_commit :clear_workspace_agents_cache
  after_commit -> { ::ItamAgentPrivilege.clear_itam_agent_privileges_cache(self) }
  after_commit_for_account :add_admin_email_domain, on: :create, if: -> { agent? && play_god_admin? }, mode: :msp
  after_commit_for_account :update_admin_email_domain, on: :update, mode: :msp
  after_commit_for_account :remove_admin_email_domain, on: :destroy, if: -> { agent? && play_god_admin? }, mode: :msp
  after_commit :clear_filters_cache, if: -> { !skip_clear_filters_cache_callback && update_version_timestamp? }
  after_commit :analytics_role_update, if: -> { report_role_change? || freddy_insights_privilege_changed? }
  after_commit :send_freddy_insights_metrics
  after_commit :map_user_to_workspace_in_freshid, on: :create
  after_commit :unmap_user_from_workspace_in_freshid, on: :destroy
  after_commit :sync_leader_status_to_freshid, if: -> { saved_change_to_leader? && !saved_change_to_id? }
  after_commit :clear_user_acl_cache, on: [:create, :destroy]
  after_commit :clear_user_acl_cache, on: :update
  after_commit :handle_playgod_portal_mappings!

  after_destroy :clear_user_workspace_association_entities
  after_create :send_agent_addition_or_removal_email, unless: :skip_user_workspace_addition_email
  after_destroy :send_agent_addition_or_removal_email

  central_publishable central_target: :workspace_privilege, blueprint: WorkspacePrivilegeBlueprint, on: %i[create update destroy]
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { instance.user.api_name }
  handle_associations_updated_at parent_entity: :agent, update_when: proc { agent_should_be_updated? }

  include ::SearchConcerns::EsIndex

  attr_accessor :points_changed, :agent_id, :skip_user_workspace_addition_email, :skip_clear_filters_cache_callback, :old_matching_scopes_adv, :system_assignment

  delegate :deactivated_user?, to: :user

  def set_privilege_scope(scoped_roles)
    role_ids = scoped_roles.flat_map { |_, roles| roles.map(&:id) }
    privilege_scope_hash = DynamicRolePermission.where(role_id: role_ids).pluck(:privilege, :resource_id).each_with_object({}) do |(privilege, resource_id), hash|
      hash[privilege] ||= Set.new # Use Set to ensure uniqueness
      hash[privilege].add(resource_id) # Add resource_id to the Set
    end
    self.privilege_scope = privilege_scope_hash
  end

  def manager?
    leader
  end

  def configuration_label
    role_type = workspace.global_workspace? ? 'Account-wide' : 'Workspace'
    "#{user.name} - #{role_type} Permissions"
  end

  def populate_privileges_and_scopes
    scoped_roles = user.roles_scope(workspace_id)
    set_privilege(scoped_roles, customer_priv_value)
    self.scopes = acl_view_privilege_scopes
    set_privilege_scope(scoped_roles) unless Account.current.old_sandbox?
    true
  end

  def send_agent_addition_or_removal_email
    return if workspace.global_workspace? || Workspace.single_workspace_mode || workspace.archived? || Thread.current[:sandbox_data_migration]
    portal = Email::PortalResolver.resolve(
      resolution_type: :global_module,
      workspace: workspace
    ) if Account.current.multiple_portals_itsm_enabled?
    deliver_agent_addition_or_removal(portal, false, transaction_include_any_action?([:create]), workspace.name, user, workspace.primary_email_config)
  end

  def workspace_role(role_name)
    Account.current.roles.find_by(name: role_name)&.id
  end

  def it_supervisor_role
    user.user_roles.find_by(workspace_id: workspace_id, role_id: workspace_role(Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME))
  end

  def assign_workspace_manager_roles(workspace_id, user, template_type)
    mark_leader_flag(self)
    role_ids = []
    role_ids << Role.workspace_admin&.id
    non_esm_cloud_it_agent = !Account.current&.esm_cloud_type? && user.agent.license_type.eql?(Agent::LICENSE_TYPE_MAPPING.key('it').to_s)
    role_ids << ((template_type.eql?(Workspace::TEMPLATE_TYPE[:it]) || non_esm_cloud_it_agent) ? workspace_role(Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME) : workspace_role(Itil::RolesConstants::B_TEAM_SUPERVISOR))
    build_and_assign_workspace_roles(user, role_ids, workspace_id)
  end

  def apply_global_roles_in_workspace(workspace_id, user, template_type, params)
    role_ids = []
    role_ids << Role.workspace_admin.id if user.privilege?(:admin_tasks)
    role_ids.concat(user.user_roles.select { |ur| !ur.role.privilege?(:admin_tasks) && ur.workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID }.pluck(:role_id)) if params['action'].eql?('convert_to_restricted')
    role_ids.uniq!
    evaluate_roles_and_assign_leader_flag(role_ids, workspace_id, user)
    build_and_assign_workspace_roles(user, role_ids, workspace_id)
  end

  def evaluate_roles_and_assign_leader_flag(role_ids, workspace_id, user)
    assigned_role_ids = role_ids.dup
    assigned_role_ids.concat(user.user_roles.where(workspace_id: workspace_id).pluck(:role_id))
    mark_leader_flag(self) if Workspaces::Managers::Base.can_be_a_manager?(user.agent.license_type.to_sym, assigned_role_ids)
  end

  def build_and_assign_workspace_roles(user, role_ids, workspace_id)
    roles = []
    jrn_request_supervisor_role = Role.find_by(name: Itil::RolesConstants::JOURNEY_REQ_SUPERVISOR)
    role_ids << jrn_request_supervisor_role.id if jrn_request_supervisor_role.present? && Account.current.journeys_enabled?
    role_ids.each do |role_id|
      next unless role_id
      roles << { role_id: role_id, scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'], group_id: nil, workspace_id: workspace_id }
    end
    return if roles.blank?
    update_scopes_to_be_global(user, role_ids)
    create_non_existing_roles(user, role_ids, roles)
  end

  def create_non_existing_roles(user, role_ids, roles)
    existing_user_roles = {}
    user.user_roles.where(workspace_id: workspace_id, role_id: role_ids).find_each { |role| existing_user_roles[role.slice(:role_id, :scope, :group_id, :workspace_id).symbolize_keys] = role[:id] }
    if (intersecting_roles = (existing_user_roles.keys & roles)).present?
      return if intersecting_roles == roles
      roles = roles - existing_user_roles.keys
    end
    create_user_roles(roles, user)
  end

  def update_scopes_to_be_global(user, role_ids)
    non_global_roles = user.user_roles.where('workspace_id = ? and role_id in (?) and scope != ?', workspace_id, role_ids, User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'])
    non_global_roles.each do |non_global_role|
      user_role_params = { scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'] }
      RoleAssignmentService::Update.new(user_role_obj: non_global_role, user_role_params: user_role_params).call
    end
  end

  def create_user_roles(roles, user)
    roles.each do |role_hash|
      RoleAssignmentService::Create.new({role_hash: role_hash, user_obj: user}).call
    end
  end

  def revoke_role_in_ws(role_id)
    return {} unless role_id

    role_to_revoke = user.user_roles.find_by(
      workspace_id: workspace_id,
      role_id: role_id
    )
    return {} unless role_to_revoke

    role_to_revoke.destroy!
    { scope: role_to_revoke.scope, group_id: role_to_revoke.group_id }
  end

  def revoke_business_supervisor_role
    revoke_role_in_ws(workspace_role(Itil::RolesConstants::B_TEAM_SUPERVISOR))
  end

  def revoke_ws_admin_role
    revoke_role_in_ws(workspace_role(Itil::RolesConstants::WORKSPACE_ADMIN_ROLE_NAME))
  end

  # Converts an agent's role from Business Supervisor to IT Supervisor in a workspace
  def convert_business_to_it_supervisor
    Rails.logger.info("Promoting user #{user.id} from Business Supervisor to IT Supervisor")
    existing_scope_configuration = revoke_business_supervisor_role
    assign_workspace_data_role(workspace_id, user, Workspace::TEMPLATE_TYPE[:it], role_config_options: existing_scope_configuration)
  end

  def restricted_ws_sole_manager?
    workspace.restricted? && sole_manager_in_ws?
  end

  def sole_manager_in_ws?
    @sole_manager_in_ws ||= agent.sole_manager_in_workspace?(workspace_id, use_preloaded_cache: true)
  end

  def manager_promoted_or_demoted?
    previous_changes.key?(:leader) && (previous_changes.dig(:leader, 0).present? || manager?)
  end

  def clear_workspace_manager_cache
    return unless manager_promoted_or_demoted?

    cache_key = Workspaces::Managers::Cache::CACHE_KEYS[:sole_manager_workspaces_mapping]
    Workspaces::Managers::Cache.clear(cache_key)
  end

  def set_privilege(scoped_roles, priv_value)
    User::SCOPE_MAPPING_KEY_BY_TOKEN.each do |token, key|
      if user.agent?
        privileges_adv[key] = key.eql?(:gl) ? (priv_value.to_i | union_privileges((scoped_roles)[token])).to_s : union_privileges((scoped_roles)[token]).to_s
      else
        privileges_adv[key] = key.eql?(:gl) ? (priv_value.to_i | Role.privileges_mask(abilities - ContactConstants::REQUESTER_PRIVILEGES).to_i).to_s : '0'
      end
    end
  end

  def populate_matching_scopes
    self.old_matching_scopes_adv = matching_scopes_adv
  end

  def parse_model_changes(_changes)
    _changes[:agent_scopes] = {}.tap { |h| matching_scopes.each { |key, value| h[key] = [DONT_CARE_VALUE, value] } } if _changes.key?(:agent_scopes)
    _changes[:agent_scopes_adv] = parse_scope_changes(_changes[:agent_scopes_adv]) if _changes.key?(:agent_scopes_adv)
    _changes
  end

  def parse_scope_changes(scope_changes)
    {}.tap do |hsh|
      matching_scopes_adv.each do |mod, scp_hsh|
        res_hsh = {}
        res_hsh[:scope_access] = [DONT_CARE_VALUE, scp_hsh[:scope]]
        old_groups = scope_changes.blank? ? [] : scope_changes[mod][:groups].to_a
        new_groups = scp_hsh[:groups].to_a
        res_hsh[:spec_group_access] = { add: new_groups - old_groups, remove: old_groups - new_groups }
        hsh[mod] = res_hsh
      end
    end
  end

  def collect_model_changes_v2
    @central_changes = {}
    @central_changes[:roles] =  user.instance_variable_get(:@agent_role_changes).clone if user.instance_variable_get(:@agent_role_changes).present?
    @central_changes[:agent_scopes_adv] = old_matching_scopes_adv.presence || matching_scopes_adv if user.agent?
    Rails.logger.info "@central_changes #{@central_changes[:agent_scopes_adv]}"
    @central_changes[:agent_scopes] = get_scope
  end

  def push_to_central_v2?
    return false if @central_changes.blank? && points_changed
    collect_model_changes_v2 if @central_changes.blank?
    @central_changes.present?
  end

  # This method is overriden from CentralService.
  # Used for sending workspace_priv audit data for audit logs. To avoid n+1 query
  def collect_properties_v2(options = {})
    if system_assignment
      system_user = Account.current.system_user_from_cache
      @actor = Enrichment::Actor.new({id: system_user.id, name: system_user.name})
    end
    params = super(options)
    params[:central_properties].merge!({ agent_name: user.name, agent_email: user.email })
    params.merge!(associations: blueprint.render_as_hash(self, view: :central_associations)) if destroyed?
    params
  end

  def push_to_central_v2(params = collect_properties_v2)
    super(params) if user.agent?
    return unless push_user_to_central?

    user_params = user.collect_properties_v2({freddy_copilot_license: freddy_copilot_license_properties})
    user_params[:central_changes][:model_changes].merge!(params[:central_changes][:model_changes].slice(:roles)) if params.dig(:central_changes, :model_changes)&.key?(:roles)
    user_params[:payload_type] = 'user_sync'
    super(user_params)
  end

  def report_role_change?
    return false if BaseRedis.get_key(Redis::RedisKeys::ANALYTICS_USER_UPDATE)
    all_role_changes = []
    # check roles when reactivating agent
    if user.valid_changes[:deleted]&.first && report_privilege?(user.roles)
      Rails.logger.info "[FV-USER-UPDATE]: Analytics privilege update #{UPDATE_LOGGER}"
      return true
    end
    # check roles when agent role is changed
    user.instance_variable_get(:@agent_role_changes)&.each do |_, role_changes|
      all_role_changes.concat(role_changes.map { |each_role| each_role[:id] })
    end
    if all_role_changes.present? && report_privilege?(Role.find(all_role_changes))
      Rails.logger.info "[FV-USER-UPDATE]: Analytics privilege update #{UPDATE_LOGGER}"
      return true
    end
    false
  end

  def playgod_admin_privilege_role_revoked?
    removed_role_ids = user.instance_variable_get(:@agent_role_changes)&.dig(:remove)&.map { |role| role[:id] } || []
    removed_roles = ::Role.where(id: removed_role_ids)
    !user.privilege?(:admin_tasks) &&
    removed_roles.any? { |role| role.privilege?(:admin_tasks) }
  end

  def playgod_admin_privilege_role_assigned?
    added_role_ids = user.instance_variable_get(:@agent_role_changes)&.dig(:add)&.map { |role| role[:id] } || []
    return false if added_role_ids.blank?

    user_existing_role_ids = user.user_roles.pluck(:role_id) - added_role_ids
    existing_user_roles = ::Role.where(id: user_existing_role_ids)
    user.privilege?(:admin_tasks) && existing_user_roles.none? { |role| role.privilege?(:admin_tasks) }
  end

  def handle_playgod_portal_mappings!
    return unless ::Account.current.multiple_portals_itsm_enabled?

    main_portal = ::Account.current.main_portal_from_cache
    return unless main_portal.login_config.login_type_specific?

    if playgod_admin_privilege_role_revoked?
      remove_playgod_portal_mappings(main_portal)
    elsif playgod_admin_privilege_role_assigned?
      add_playgod_portal_mappings(main_portal)
    end
  end

  def remove_playgod_portal_mappings(main_portal)
    user_portal_mapping = user.user_portal_mapping
    return if user_portal_mapping.blank?
    return if skip_remove_playgod_mapping?(user_portal_mapping, main_portal)

    update_or_destroy_portal_mapping_for_removal(user_portal_mapping, main_portal)
    user.sync_portal_mappings_with_freshid([], [user.portal_sync_info(main_portal)])
  end

  def add_playgod_portal_mappings(main_portal)
    freshid_main_portal_info = user.portal_sync_info(main_portal)
    if user.user_portal_mapping.present?
      add_main_portal_to_existing_mapping(main_portal, freshid_main_portal_info)
    else
      create_portal_mapping_with_main_portal(main_portal, freshid_main_portal_info)
    end
    user.sync_portal_mappings_with_freshid([freshid_main_portal_info], [])
  end

  def skip_remove_playgod_mapping?(user_portal_mapping, main_portal)
    accessible_portal_ids = user_portal_mapping.portal_ids || []
    !accessible_portal_ids.include?(main_portal.id) || user.accessible_portal?(main_portal)
  end

  def update_or_destroy_portal_mapping_for_removal(user_portal_mapping, main_portal)
    accessible_portal_ids = (user_portal_mapping.portal_ids || []) - [main_portal.id]
    portal_versions = user_portal_mapping.portal_versions.except(main_portal.id.to_s)
    if accessible_portal_ids.blank?
      user_portal_mapping.destroy!
    else
      user_portal_mapping.update!(portal_ids: accessible_portal_ids, portal_versions: portal_versions)
    end
  end

  def add_main_portal_to_existing_mapping(main_portal, freshid_main_portal_info)
    user_portal_mapping = user.user_portal_mapping
    accessible_portal_ids = user_portal_mapping.portal_ids || []
    return if accessible_portal_ids.include?(main_portal.id)

    portal_versions = user_portal_mapping.portal_versions.merge(
      main_portal.id.to_s => freshid_main_portal_info[:version]
    )
    user_portal_mapping.update!(
      portal_ids: accessible_portal_ids + [main_portal.id],
      portal_versions: portal_versions
    )
  end

  def create_portal_mapping_with_main_portal(main_portal, freshid_main_portal_info)
    portal_versions = { main_portal.id.to_s => freshid_main_portal_info[:version] }
    UserPortalMapping.create!(
      account_id: ::Account.current.id,
      user_id: user.id,
      portal_ids: [main_portal.id],
      portal_versions: portal_versions
    )
  end

  def report_privilege?(roles)
    roles.each { |each_role| return true if each_role.report_abilities.present? }
    false
  end

  def analytics_role_update
    SidekiqWorker.enqueue(Itil::AnalyticReports::UserUpdate, { updated_user: user.id, user_id: User.current.id, user_email: User.current.email })
  end

  def freddy_copilot_license_properties
    return if previous_changes[:privileges_adv].blank?
    Freddy::CopilotReports::WorkspacePrivilege.new(params: {old_abilities: old_abilities, new_abilities: abilities}).call
  end

  def send_freddy_insights_metrics
    begin
      role_changes = user.instance_variable_get(:@agent_role_changes)
      return if role_changes.blank?
      SidekiqWorker.enqueue(FreddyInsights::Handlers::UserRoleChangeHandler, {
        user_id: user.id,
        role_changes: role_changes
      })
    rescue => e
      Rails.logger.error("Error enqueueing UserRoleChangeHandler: #{e.message}")
      NewRelic::Agent.notice_error(e)
    end
  end

  def old_abilities
    old_workspace_privileges = WorkspacePrivilege.new(privileges_adv: previous_changes[:privileges_adv][0], user_id: user_id)
    old_workspace_privileges.abilities
  end

  def clear_workspace_agents_cache
    workspace.clear_workspace_agents_from_cache
  end

  def clear_user_workspace_association_entities
    # check if an agent has any other non global workspace to avoid the agent being removed from the agent_groups
    workspace_exist = id.present? && user.workspace_privileges.non_global.exists?
    unless workspace_exist
      agent_groups = user.agent_groups.where.not(workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      group_ids_to_unmap = agent_groups.pluck(:group_id).map(&:to_s)
      agent_groups.find_each(&:destroy)
      remove_agent_group_mapping(group_ids_to_unmap) if product_group_sync_enabled? && group_ids_to_unmap.any?
    end
    user.user_roles.where(workspace_id: workspace_id).find_each do |user_role|
      RoleAssignmentService::Delete.new({user_role_obj: user_role, user_obj: user}).call
    end
    destroy_pending_group_approvals
  end

  def customer_priv_value
    requester_privileges = []
    [:department_head, :change_department_head].each do |key|
      requester_privileges << key if department_specific_privilege?(key)
    end

    requester_privileges << :ticket_workspace_head if tickets_specific_privilege.present?
    project_privileges = user.instance_variable_get('@requester_project_privileges')
    requester_privileges.concat(project_privileges) if project_privileges.present?
    requester_privileges.present? ? Role.privileges_mask(requester_privileges) : 0
  end

  def department_specific_privilege?(dept_privilege)
    return false if dept_privilege.eql?(:change_department_head) && agent?
    dept_priv = user.instance_variable_get("@#{dept_privilege}")
    dept_priv || (dept_priv.nil? && WorkspaceStrategies::Helpers::User.fetch('privilege?', dept_privilege, user, workspace_id))
  end

  def tickets_specific_privilege
    return false if agent?

    new_priv = user.instance_variable_get('@ticket_workspace_head_ids')&.include?(workspace_id)
    new_priv || (new_priv.nil? && WorkspaceStrategies::Helpers::User.fetch('privilege?', :ticket_workspace_head, user, workspace_id))
  end

  def event_info_for_central_v2
    event_info = super
    event_info.merge!(account_wide_access: user_analytics_scope)
  end

  def all_solutions_in_atleast_one_workspace(priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[:solution])
    check_scope_adv?(:all, :solution, priv)
  end

  def group_solutions_permission(priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[:solution])
    check_scope_adv?(:group, :solution, priv)
  end

  def assigned_solutions_permission(priv = CommonConstants::VIEW_PRIVILEGE_MAPPING[:solution])
    check_scope_adv?(:assigned, :solution, priv)
  end

  def report_mapping
    report_privileges = ANALYTICS_PRIVILEGES.to_h { |privilege_name| [privilege_name, []] }
    user.user_roles.includes(:role).find_each do |user_role|
      available_privileges = user_role.role.report_abilities & ANALYTICS_PRIVILEGES
      available_privileges.each { |privilege| report_privileges[privilege] << user_role.workspace_id }
    end
    report_privileges
  end

  def analytics_scope(privilege, report_hash)
    accessible_workspace = report_hash[privilege]
    return 'None' if accessible_workspace.blank?
    if accessible_workspace.include?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      'Global Access'
    else
      'Workspace Access'
    end
  end

  def assign_workspace_data_role(workspace_id, user, template_type, role_config_options: {})
    role_id = (template_type.eql?(Workspace::TEMPLATE_TYPE[:it]) ? workspace_role(Itil::RolesConstants::IT_SUPERVISOR_ROLE_NAME) : workspace_role(Itil::RolesConstants::B_TEAM_SUPERVISOR))
    return if role_id.blank?
    roles = [
      {
        role_id: role_id,
        scope: role_config_options[:scope] || User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'],
        group_id: role_config_options[:group_id],
        workspace_id: workspace_id
      }
    ]
    create_non_existing_roles(user, [role_id], roles)
  end

  # Assign feature-based roles to the given user.
  # - Assigns the "Journey Request Owner" role if the Journeys module is enabled.
  # - Assigns the "Freddy Copilot"  roles if the Copilot add-on is enabled.
  # - This method is typically called when a primary workspace through signup flow
  def assign_feature_based_roles(workspace_id, user)
    roles_to_assign = []

    if Account.current.journeys_enabled?
      jrn_request_owner_role = Role.find_by(name: 'Journey Request Owner')
      if jrn_request_owner_role.present?
        roles_to_assign << {
          role_id: jrn_request_owner_role.id,
          scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'],
          group_id: nil,
          workspace_id: workspace_id
        }
      end
    end
    if Account.current.freddy_copilot_addon?
      copilot_role = Account.current.roles.find_by(
        default: true,
        name: Itil::RolesConstants::FREDDY_AI_ROLE_NAME
      )
      if copilot_role.present?
        roles_to_assign << {
          role_id: copilot_role.id,
          scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'],
          group_id: nil,
          workspace_id: Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
        }
      end
    end
    return if roles_to_assign.blank?
    role_ids = roles_to_assign.filter_map { |r| r[:role_id] }.uniq
    create_non_existing_roles(user, role_ids, roles_to_assign)
  end

  def user_analytics_scope
    report_hash = report_mapping
    report_scope = {}
    ANALYTICS_MODULE_PRIVILEGE_MAPPING.each do |report_key, report_privilege|
      report_scope[report_key] = analytics_scope(report_privilege, report_hash)
    end
    report_scope
  end

  def agent_points_changed?
    points_changed
  end

  private

  def product_group_sync_enabled?
    BaseRedis.get_key(Redis::RedisKeys::AMS_PRODUCT_GROUP_SYNC_DISABLED) != 'true'
  end

  def remove_agent_group_mapping(current_group_ids)
    Rails.logger.info "[RemoveAgentGroupMapping WorkspacePrivilege] Current group IDs to unmap: #{current_group_ids.inspect}"
    params = {
      product_group_ids_to_unmap: current_group_ids
    }
    Rails.logger.info "updating Freshid user #{user.freshid_user_id} with params: #{params.inspect}"
    res = Freshid::V2::Models::User.new(id: user.freshid_user_id)
                                   .update({}, nil, false, { account_identifier: account.freshid_account_id.to_s}, {}, params)
    Rails.logger.error "[FID GroupSync Update] Failed to update agent #{user.freshid_user_id} with params: #{params.inspect}" if res.nil? || res == false
    res
  end

  def update_event_uuid
    user.event_uuid = event_uuid
  end

  def freddy_insights_privilege_changed?
    begin
      return false unless saved_change_to_privileges_adv?
      old_privileges_adv = saved_change_to_privileges_adv.first || {}
      new_privileges_adv = saved_change_to_privileges_adv.last || {}
      old_has_ai_insights = privilege_has_ai_insights_enabled?(old_privileges_adv)
      new_has_ai_insights = privilege_has_ai_insights_enabled?(new_privileges_adv)
      old_has_ai_insights != new_has_ai_insights
    rescue StandardError => e
      Rails.logger.error("Error checking workspace freddy insights privilege change: #{e.message}")
      false
    end
  end

  def privilege_has_ai_insights_enabled?(privileges)
    privileges.values.any? { |value| !(value.to_i & 2**PRIVILEGES[:ai_freddy_insights]).zero? }
  end

  def send_freddy_metrics_to_baikal
    Freddy::Instrumentation::FreddyInsightPrivilegeMetricSender.new(privilege: self).call
  end
  def destroy_pending_group_approvals
    account.approval_module_mappings.agent_actions.requested.where(actionable_data: user_id, workspace_id: workspace_id).map(&:cancel)
  end

  def push_user_to_central?
    return account.features_included?(:fr_project)
  end

  def current_context
    workspace
  end

  def agent_points_change
    self.points_changed = true
  end

  def increment_agent_score(value)
    BaseRedis.incr_value_of_hash_key(agent_score_key, workspace_id, value)
  end

  def remove_agent_score
    BaseRedis.hdel(agent_score_key, workspace_id)
  end

  def agent_score_key
    Redis::RedisKeys.multi_key(:ws_agent_score, account_id, user_id)
  end

  def scoreboard_level_id_updated?
    saved_change_to_scoreboard_level_id?
  end

  def retrieve_agent_score
    Account.current.memoize_results("@retrieve_agent_score_#{id}_#{user_id}") do
      BaseRedis.get_value_from_hash_key(agent_score_key, workspace_id)
    end
  end

  def update_version_timestamp?
    # If points_changed and no other changes, then don't update version timestamp.
    # If points_changed and changes present, then update version timestamp.
    !points_changed || (points_changed && changes.present?)
  end

  def delete_email_notification_agents
    EmailNotificationAgent.joins(:email_notification).where(email_notifications: {notification_type: EmailNotification::NEW_TICKET, workspace_id: workspace_id}, email_notification_agents: { user_id: user_id }).destroy_all
  end

  def config_module_type
    :WorkspacePermissionConfiguration
  end

  def agent_should_be_updated?
    agent? && !agent.saved_change_to_id? && !agent.destroyed?
  rescue => e
    Rails.logger.error "Error in agent_should_be_updated? in Association Updater  => #{e.message} "
    false
  end

  def push_parent_entity_changes_to_central
    agent.push_association_to_central
  end

  # This callback is called when a new agent is created and the agent is a play god admin
  # The agent's email domain is added to the redis set of admin email domains in the following cases:
  # 1. An agent is created and is given play god admin privileges
  def add_admin_email_domain
    BaseRedis.sadd(Redis::RedisKeys.key(:admin_email_domains, Account.current.id), user.email_domain)
  end

  # This callback is called when an agent's privileges are updated
  # The agent's email domain is added to the redis set of admin email domains in the following cases:
  # 1. For an existing agent, role with play god admin privileges is added
  # 2. For the role that the agent has, play god admin privileges are given
  # 3. For a de-activated agent with play god admin privileges, the agent is re-activated
  #
  # The agent's email domain is removed from the redis set of admin email domains in the following cases:
  # 1. An agent is converted to requester
  # 2. An agent is de-activated
  # 3. An agent is forgotten
  # 4. For an existing agent, role with play god admin privileges is removed
  # 5. For the role that the agent has, play god admin privileges are removed
  # 6. For an existing agent with play god admin role, the role is deleted
  def update_admin_email_domain
    play_god_admin? ? add_admin_email_domain : remove_admin_email_domain
  end

  # This callback is called when an agent is deleted
  # The agent's email domain is removed from the redis set of admin email domains
  def remove_admin_email_domain
    SidekiqWorker.enqueue(Agents::EmailDomainUpdateWorker, { account_id: Account.current.id, email_domain: user.email_domain, user_id: user.id })
  end

  def clear_user_acl_cache
    user.clear_user_acl_properties_cache
  end
end

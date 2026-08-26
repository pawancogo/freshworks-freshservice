class AgentGroup < ApplicationRecord
  self.primary_key = :id

  include Cache::Memcache::Itil::Filters::CustomItilFilter
  include ::UtilityConcerns::CentralService
  include FsRabbitMq::Publisher
  include Authority::FreshdeskRails::ModelHelpers
  include SecurityNotification
  include DataVersion::Model
  include ::InstanceManagementConcerns::SandboxConcern
  include Workspace::NonArchivedScope

  belongs_to_account
  belongs_to :user
  belongs_to :group
  belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id, inverse_of: :agent_groups

  attr_accessor :requested_by, :sandbox_operation

  delegate :update_es_index, to: :user, allow_nil: true
  after_save :assign_changes
  after_create :restricted_attributes_create, if: :send_membership_email?
  after_update :restricted_attributes_update, if: :send_membership_email?
  after_update :check_for_rest_group_approvals_on_update, if: -> { Account.current.features_included?(:secret_groups) }
  after_destroy :check_for_rest_group_approvals_on_destroy, if: -> { Account.current.features_included?(:secret_groups) }
  after_destroy :restricted_attributes_destroy, if: :send_membership_email?
  after_commit :add_agent_to_round_robin, on: [:create, :update]
  after_commit :update_event_uuid, on: [:create, :destroy]
  after_commit :update_es_index, on: [:create, :destroy]
  after_commit :group_updation_clear_cache
  after_commit :clear_unaccessible_group_id_cache, if: -> { Account.current.secret_groups_enabled? }
  after_commit :update_dashboard_filter, :change_dashboard_ownership, on: :destroy, if: -> { Account.current.custom_dashboard_enabled? }
  after_commit :update_ocs_user_group, on: [:create, :update]
  after_commit :remove_from_ocs_rosters, on: [:update, :destroy], if: -> { group.schedule? }
  after_commit :nullify_agent_on_unresolved_items, on: [:destroy]
  after_commit :clear_agent_member_observer_group_ids_cache
  after_commit :clear_group_members_count_cache, on: [:create, :update, :destroy]
  after_commit -> { ::ItamAgentPrivilege.clear_itam_agent_privileges_cache(self) }
  after_commit :clear_user_acl_cache, on: [:create, :destroy]
  after_destroy :clear_cache_and_update_group
  before_create :set_workspace_id, if: -> { workspace_id.nil? }
  after_update :clear_user_privilege_groups_esm, if: -> { saved_changes.include?(:privileges) }

  handle_sandbox_operation parent_module: 'group', parent_column: :group_id

  central_publishable on: %i[create update destroy]

  scope :available_agents, -> { 
    where(agents:{ available: true},agent_groups:{ observer: false })
    .select("agents.user_id")
    .joins(%(INNER JOIN agents on agents.user_id = agent_groups.user_id and agents.account_id = agent_groups.account_id))
  }

  # for non ESM account, need to pass nil as param
  scope :members_of_agent_workspace, lambda { |workspace_id|
    workspace_id.present? ? joins(:group).where(groups: { type: "Group" }, agent_groups: { observer: false, workspace_id: workspace_id }) : joins(:group).where(groups: { type: "Group" }, agent_groups: { observer: false })
  }

  # for non ESM account, need to pass nil as param
  scope :observer_of_agent_workspace, lambda { |workspace_id|
    workspace_id.present? ? joins(:group).where(groups: { type: "Group" }, agent_groups: { observer: true, workspace_id: workspace_id }) : joins(:group).where(groups: { type: "Group" }, agent_groups: { observer: true })
  }

  scope :participant, -> { where(observer: false) }

  scope :exclude_archived_ws, -> { where(workspace_id: Account.current.workspaces_from_cache_by_display_ids.keys) }

  CENTRAL_UPDATE_ATTRIBUTES = [:leader, :observer].freeze
  # Sandbox Sync related callbacks starts here
  def trigger_sb_post_create_callbacks
    self.sandbox_operation = 'create'
    trigger_sb_central_changes
    restricted_attributes_create(true)
    cancel_prod_approvals if group.restricted? && group.approval_required?
    update_version_timestamp
  end

  def trigger_sb_post_update_callbacks
    self.sandbox_operation = 'update'
    trigger_sb_central_changes
    check_for_rest_group_approvals_on_update
    restricted_attributes_update
    cancel_prod_approvals if group.restricted? && group.approval_required? && leader_changed? && changes[:leader][0] == false
    update_version_timestamp
  end

  def trigger_sb_post_delete_callbacks
    trigger_sb_central_changes
    check_for_rest_group_approvals_on_destroy
    restricted_attributes_destroy
    nullify_agent_on_unresolved_items
    update_version_timestamp
  end

  # Sandbox Sync related callbacks ends here

  def update_dashboard_filter
    SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {access_changes: {removed_from_group_id: group_id,
        agent_id: user_id}})
  end

  def change_dashboard_ownership
    return if group.destroyed?
    SidekiqWorker.enqueue(Dashboard::Updater::FilterLevel, {agent_removed: user_id, group_id: group_id, current_user_id: User.current&.id})
  end

  private

  def push_to_central_v2?
    return true if transaction_include_any_action?([:create, :destroy])
    return true if transaction_include_any_action?([:update]) && @changes.present? && (@changes.keys & (CENTRAL_UPDATE_ATTRIBUTES)).present?
    false
  end

  def get_requested_by
    destroyed_by_association ? group.requested_by : requested_by
  end

  def update_event_uuid
    user.event_uuid = event_uuid
  end

  def push_to_central_v2
    agent_group_params = agent_group_changes
    # for the user
      user_params = user.collect_properties_v2
      user_params[:central_changes][:model_changes] = agent_group_changes(true).slice(:groups)
      super(user_params)
    #for the agent.
    if !user.agent.nil? # requesters can also be added via CAB; need to fix this - FS-54732
      user.agent.requested_by = get_requested_by
      params = user.agent.collect_properties_v2
      params[:central_changes][:model_changes] = agent_group_params.slice(:groups)
      workspace = self.workspace || Workspace.current
      params[:central_properties].merge!(workspace_filter: workspace.display_id,
                                          workspace_name: workspace.name,
                                          logo_id: workspace.logo_id,
                                          workspace_logo:  workspace.logo_url) if params.dig(:central_changes, :model_changes, :groups).present?
      user.agent.event_uuid = event_uuid
      super(params)
    end
    #for the group.
    group.requested_by = get_requested_by
    params = group.collect_properties_v2
    params[:central_changes][:model_changes] = agent_group_params.slice(:agents)

    # push group change as update even though, this was triggered by group's create
    # inverse_of relationship ensures transaction state is still valid.
    if destroyed_by_association || params[:central_operation].eql?(:create)
      params[:central_operation] = 'update'
      params[:payload_type] = 'group_update'
    end
    group.event_uuid = event_uuid
    super(params)
  end

  def agent_group_changes(add_workspace_data = false)
    group_details = {
      id: group.id,
      name: group.name
    }
    group_details.merge!(user.workspace_data(workspace_id)) if add_workspace_data
    {
      groups:
      {
        membership_operation => [group_details.merge!(additional_agent_group_parameters)]
      },
      agents:
      {
        membership_operation => [{
          id: user.agent&.id,
          user_id: user.id,
          name: self.user.name,
          email: self.user.email
        }.merge!(additional_agent_group_parameters)
        ]
      }
    }
  end

  def additional_agent_group_parameters
    case membership_operation
    when :add, :remove
      { agent_group_id: id, leader: leader, observer: observer, created_at: created_at, updated_at: updated_at }
    else
      @central_changes ||= {}
      @central_changes.slice(*CENTRAL_UPDATE_ATTRIBUTES)
    end
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end

  def membership_operation
    if transaction_include_any_action?([:create]) || sandbox_operation.eql?('create')
      :add
    elsif transaction_include_any_action?([:update]) || sandbox_operation.eql?('update')
      :update
    else
      :remove
    end
  end

  def assign_changes
    @changes = saved_changes.symbolize_keys
  end

  def add_agent_to_round_robin
    # enqueue in resque to avoid duplicate when list is created in group callback
    return unless send(:transaction_include_any_action?, [:create, :update])
    group = self.group
    return unless group.round_robin_enabled? && ((send(:transaction_include_any_action?, [:create]) && !observer) || @changes.include?(:observer))
    add = !observer
    add = false if it_ws_business_agent?
    SidekiqWorker.enqueue(Helpdesk::AddAnAgentToRoundRobin,
                          { account_id: account_id,
                            user_id: user_id,
                            group_id: group_id,
                            add: add }) # maintain state for new key
  end

  def it_ws_business_agent?
    workspace.it_like_template? && user.business_agent?
  end

  # rubocop:disable Metrics/AbcSize
  def clear_cache_and_update_group
    clear_cache
    group.remove_agent_from_round_robin(user_id) if group.round_robin_enabled?
    return unless account.advanced_access_control_enabled? && group_user_roles = user.user_roles.where(group_id: group.id, workspace_id: workspace_id).presence
    if (user.user_roles - group_user_roles).present?
      group_user_roles.each { |user_role| RoleAssignmentService::Delete.new({user_role_obj: user_role, user_obj: user}).call }
    else
      group_user_roles.each do |user_role|
        user_role_params = { scope: User::SCOPE_MAPPING_BY_TOKEN['assigned_items'], group_id: nil }
        RoleAssignmentService::Update.new(user_role_obj: user_role, user_role_params: user_role_params).call
      end
      user.user_roles.reload
    end
    user.populate_privileges
    user.clear_privilege_group_cache
  end
  # rubocop:enable Metrics/AbcSize

  def clear_unaccessible_group_id_cache
    user.clear_unaccessible_group_cache
  end

  def clear_user_privilege_groups_esm
    user.clear_privilege_groups_esm_cache
  end

  def clear_agent_member_observer_group_ids_cache
    user.clear_agent_observer_group_ids_from_cache
    user.clear_agent_member_group_ids_from_cache
  end

  def clear_group_members_count_cache
    return if transaction_include_any_action?([:update]) && !saved_change_to_group_id?

    group.clear_members_count_cache if group.present?
    return unless saved_change_to_group_id?

    old_group_id, = saved_change_to_group_id
    Group.find_by(id: old_group_id, account_id: account_id)&.clear_members_count_cache if old_group_id.present?
  end

  def clear_user_acl_cache
    user.clear_user_acl_properties_cache
  end

  def update_ocs_user_group
    return unless user.ocs_in_sync?

    Ocs::Worker::UpdateUser.enqueue(UserBlueprint.render_as_hash(user, view: :ocs_internal)) if (transaction_include_any_action?([:update]) && !observer) || transaction_include_any_action?([:create])
  end

  def remove_from_ocs_rosters
    Ocs::Worker::UpdateSchedule.enqueue({schedule_id: group.ocs_schedule_id, user_removed: user.id, action: :remove_agent}) if (transaction_include_any_action?([:update]) && observer) || transaction_include_any_action?([:destroy])
  end

  def auto_refresh_key
    MemcacheKeys::AUTO_REFRESH_AGENT_DETAILS % { account_id: account_id, user_id: user_id }
  end

  def clear_cache
    MemcacheKeys.delete_from_cache auto_refresh_key
  end

  def send_membership_email?
    return false if account.cloned_account? && !account.cloned_instance.completed?
    account.secret_groups_enabled? && group.agent_group? && !group.marked_for_destruction?
  end

  def restricted_attributes_create(sb_callback = false)
    return unless group.restricted?
    return if !sb_callback && group.approval_required
    notify_group_membership_changes({action: 'added', leader: leader})
  end

  def restricted_attributes_destroy
    return if destroyed_by_association || !group.restricted?
    notify_group_membership_changes({action: 'removed', leader: leader})
  end

  def restricted_attributes_update(sb_callback = false)
    return unless saved_change_to_leader?
    return if !sb_callback && group.approval_required
    action = (saved_changes[:leader][0] == true) ? 'revoked' : 'added'
    is_leader = (action == 'revoked') ? true : leader
    notify_group_membership_changes({action: action, leader: is_leader})
  end

  def notify_group_membership_changes(params = {})
    leader_emails = group.leaders.map(&:email)
    leader_changed_removed = leader_changed? || (destroyed? && leader)
    to_emails = if leader_changed_removed
                  account.admin_task_agents.map(&:email) | leader_emails | [user.email]
                else
                  leader_emails
                end
    Account.current.technicians.where(email: to_emails).group_by(&:language).each do |locale, agents|
      UserNotifier.send_with_sidekiq(:notify_group_membership_changes, {
        action: params[:action],
        leader: params[:leader],
        agent_type: observer,
        user: user,
        model: group,
        performed_by: User.current,
        to_emails: agents.map(&:email),
        language: locale
      })
    end
  end

  def nullify_agent_on_unresolved_items
    # All module can be assigned only agent groups, can exclude all other group ie. CAB groups
    return if destroyed_by_association
    return unless group.type.eql?("Group")
    SidekiqWorker.enqueue(DetachGroupAndAgent, { user_id: user_id, group_id: group_id })
  end

  def check_for_rest_group_approvals_on_destroy
    return unless Account.current.features_included?(:secret_groups) && group.restricted? && group.approval_required?
    transfer_rest_group_approvals_and_cancel
  end

  def check_for_rest_group_approvals_on_update
    return unless Account.current.features_included?(:secret_groups) && group.restricted? && group.approval_required? && saved_change_to_leader? && saved_changes[:leader][0] == true
    transfer_rest_group_approvals_and_cancel
  end

  def transfer_rest_group_approvals_and_cancel
    return if destroyed_by_association
    rest_group_approvals = user.approvals.joins("INNER JOIN approval_module_mappings ON approval_module_mappings.id = itil_approvals.approvable_id AND approval_module_mappings.account_id = itil_approvals.account_id").where("approval_module_mappings.actionable_id = #{group_id}
      AND itil_approvals.approval_status = ? AND itil_approvals.approvable_type = ?", Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested], 'ApprovalModuleMapping')
    rest_group_approvals.each do |approval|
      parent = approval.approvable
      other_approvals = parent.approvals.where("member_id != #{user_id}")
      if other_approvals.blank?
        parent.create_leader_approvals
      end
      approval.cancel!
    end
  end

  def cancel_prod_approvals
    pending_approval = account.approval_module_mappings.agent_actions.requested.where(actionable_id: group_id, actionable_data: user_id)
    return unless pending_approval.present?
    pending_approval.each do |approval_mapping|
      approval_mapping.approvals.each { |approval| approval.update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled]) }
      approval_mapping.update_column(:approval_status, Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:cancelled])
    end
  end

  def set_workspace_id
    self.workspace_id = group.workspace_id || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
  end
end

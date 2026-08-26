# frozen_string_literal: true
class AgentWorkspaceGroupDelegator < BaseDelegator
  include AgentsHelper

  validate :validate_workspace, :validate_user_workspace_mapping, if: -> { @workspace_id.present? }
  validate :valid_member_of, if: -> { @member_of.present? }
  validate :valid_observer_of, if: -> { @observer_of.present? }
  validate :invalid_member_observer_combo, if: -> { @member_of.present? && @observer_of.present? }
  validate :edit_group_permission, if: -> { id && @member_of.present? }
  validate :validate_only_group_removal, if: -> { Account.current.secret_groups_enabled? }
  validate :validate_pending_approval_request

  def initialize(record, item = nil, current_user)
    @member_of = record[:member_of]
    @observer_of = record[:observer_of]
    @workspace_id = record[:workspace_id]
    @current_user = current_user
    @item = item
    observer_groups, member_groups = @item.member_observer_groups.where(workspace_id: @workspace_id).partition(&:observer)
    current_groups = []
    current_groups += member_groups.map(&:group_id) if @member_of
    current_groups += observer_groups.map(&:group_id) if @observer_of
    new_groups = (@member_of || []) + (@observer_of || [])
    @member_groups_to_be_removed = current_groups - new_groups
    @user_workspace_ids = record[:workspace_ids].presence || item.user.workspace_privileges.pluck(:workspace_id)
    super(item.user)
  end

  def validate_workspace
    @workspace = Account.current.workspaces.where('state != ?', Workspace::ARCHIVED_STATE).find_by(display_id: @workspace_id)
    errors.add(:workspace, message: :workspace_not_present, workspace_id: @workspace_id) if @workspace.nil?
  end

  def validate_user_workspace_mapping
    return if @workspace.nil?
    return unless (!Account.current.msp_account_with_client_acl? || @user_workspace_ids.exclude?(Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)) && @user_workspace_ids.exclude?(@workspace_id)
    error_attr = @member_of.present? ? :member_of : :observer_of
    errors.add(error_attr, message: :agent_not_in_workspace, workspace_id: @workspace_id, nested_field: :workspaces)
  end

  def check_for_restricted_workspaces
    return if @workspace.nil? || errors.added?(:roles) || !@workspace.restricted?

    can_access = @current_user.privilege?(:manage_agents, nil, options: { workspace_id: @workspace_id })
    errors.add(:roles, message: :restricted_workspace, workspace_id: @workspace_id) unless can_access
  end

  def valid_member_of
    account_group_ids = @workspace.present? ? @workspace.groups_from_cache&.map(&:id) : Account.current.groups_from_cache.map(&:id)
    invalid_member_of = @member_of - account_group_ids
    return if invalid_member_of.blank?
    errors.add(:member_of, message: :invalid_list, list: invalid_member_of.join(', '))
  end

  def valid_observer_of
    account_group_ids = @workspace.present? ? @workspace.groups_from_cache&.map(&:id) : Account.current.groups_from_cache.map(&:id)
    invalid_observer_of = @observer_of - account_group_ids
    return if invalid_observer_of.blank?
    errors.add(:observer_of, message: :invalid_list, list: invalid_observer_of.join(', '))
  end

  def invalid_member_observer_combo
    mem_obs_intersect = @member_of & @observer_of
    return if mem_obs_intersect.blank?
    errors.add(:member_of, message: :invalid_member_observer, list: mem_obs_intersect.join(', '))
  end

  def edit_group_permission
    return if can_manage_group?(agent, @workspace_id)
    errors.add(:member_of, message: :group_permission)
  end

  def current_user
    @current_user
  end

  def validate_only_group_removal
    return if errors.include?(:member_of)
    return if @member_groups_to_be_removed.empty?
    only_leader_group_removed = @item.only_leader_groups(@workspace_id).map(&:id) & @member_groups_to_be_removed
    return if only_leader_group_removed.empty?
    errors.add(:member_of, message: :only_group_leader_present, list: only_leader_group_removed.join(', '))
  end

  def validate_pending_approval_request
    return unless !@item.new_record? && Account.current.secret_groups_enabled?
    approval_module_mappings = Account.current.approval_module_mappings.requested.agent_actions.where(actionable_data: @item.user_id, workspace_id: @workspace_id).index_by(&:actionable_id)
    observer_of, member_of = fetch_approval_pending_users(approval_module_mappings)
    add_user_mismatch_error(member_of, 'member') if member_of.present?
    add_user_mismatch_error(observer_of, 'observer') if observer_of.present?
  end

  def fetch_approval_pending_users(approval_module_mappings)
    observer_of = []
    member_of = []
    approval_module_mappings.each do |group_id, approval_mapping|
      approval_waiting_for = ApprovalModuleMapping::ACTIONABLE_METHODS_TOKENS_BY_KEY[approval_mapping.actionable_method]
      case approval_waiting_for
      when :member_addition
        observer_of << group_id if @observer_of && group_id.in?(@observer_of)
      when :observer_addition
        member_of << group_id if @member_of && group_id.in?(@member_of)
      end
    end
    [observer_of, member_of]
  end

  def add_user_mismatch_error(group_ids, user_type)
    errors.add("#{user_type}_of".to_sym, message: "cannot_convert_to_#{user_type}_when_approval_request_is_pending".to_sym, list: group_ids.join(', '))
  end

  def current_account
    Account.current
  end

  def current_account
    Account.current
  end
end

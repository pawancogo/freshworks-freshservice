# frozen_string_literal: true
class AuditLogExportDelegator < BaseDelegator
  validate :sla_policy_validation, :workflow_validation, :agent_validation, :actor_validation, :change_lifecycle_validation, :group_validation, :ola_policy_validation, if: -> { @filters.present? && errors.blank? }
  validate :user_validation, if: -> { @filters.present? && errors.blank? }
  validate :workspace_validation, if: -> { errors.blank? }

  def initialize(params)
    @filters = params[:filters]
    @workspace_display_id = params[:filters][:workspace_display_id] if @filters.present?
  end

  def agent_validation
    return unless @filters[:agent_id]
    @filters.delete(:agent_id) and return unless @filters[:type].include?('agent')
    errors.add(:agent, :invalid_agent_id) unless valid_agent(@filters[:agent_id])
    @filters[:agent_id] = [@filters[:agent_id].to_s] unless errors.include?(:agent)
  end

  def user_validation
    return unless @filters[:user_id]
    @filters.delete(:user_id) and return unless @filters[:type].include?('user')
    errors.add(:requester, :invalid_requester_id) unless valid_requester(@filters[:user_id])
    @filters[:user_id] = [@filters[:user_id].to_s] unless errors.include?(:requester)
  end

  def actor_validation
    return unless @filters[:actor]
    errors.add(:actor, :invalid_actor_id) unless valid_actor(@filters[:actor])
    @filters[:actor] = [@filters[:actor].to_s] unless errors.include?(:actor)
  end

  def workflow_validation
    return unless @filters[:workflow_id]
    @filters.delete(:workflow_id) and return unless @filters[:type].include?('workflow')
    errors.add(:workflow, :invalid_workflow_id) unless Account.current.all_workflows.ids.include?(@filters[:workflow_id])
    @filters[:workflow_id] = [@filters[:workflow_id].to_s] unless errors.include?(:workflow)
  end

  def workspace_validation
    return unless @workspace_display_id
    if @workspace_display_id == Workspace::WORKSPACE_DISPLAY_ID_ZERO
      errors.add(:workspace, :invalid_workspace_display_id) if User.current.user_workspaces(:manage_audit_logs).map(&:display_id).empty?
    else
      errors.add(:workspace, :invalid_workspace_display_id) unless User.current.user_workspaces(:manage_audit_logs).map(&:display_id).include?(@workspace_display_id)
    end
  end

  def sla_policy_validation
    return unless @filters[:sla_policy_id]
    @filters.delete(:sla_policy_id) and return unless @filters[:type].include?('sla_policy')
    errors.add(:sla_policy, :invalid_sla_policy_id) unless Account.current.sla_policies.ids.include?(@filters[:sla_policy_id])
    @filters[:sla_policy_id] = [@filters[:sla_policy_id].to_s] unless errors.include?(:sla_policy)
  end

  def change_lifecycle_validation
    return unless @filters[:change_lifecycle_id]
    @filters.delete(:change_lifecycle_id) and return unless @filters[:type].include?('change_lifecycle')
    change_lifecycle_ids = Account.current.stateflows.where(status: [StateMachine::StateFlow::STATES[:inactive], StateMachine::StateFlow::STATES[:active]]).ids
    errors.add(:change_lifecycle, :invalid_change_lifecycle_id) unless change_lifecycle_ids.include?(@filters[:change_lifecycle_id])
    @filters[:change_lifecycle_id] = [@filters[:change_lifecycle_id].to_s] unless errors.include?(:change_lifecycle)
  end

  def group_validation
    return unless @filters[:group_id]
    @filters.delete(:group_id) and return unless @filters[:type].include?('group')
    errors.add(:group, :group_invalid) unless Account.current.groups_from_cache.detect { |groups| groups.id == @filters[:group_id] }
    @filters[:group_id] = [@filters[:group_id].to_s] unless errors.include?(:group)
  end

  def ola_policy_validation
    return unless @filters[:ola_policy_id]
    @filters.delete(:ola_policy_id) and return unless @filters[:type].include?('ola_policy')
    errors.add(:ola_policy, :invalid_ola_policy_id) unless Account.current.ola_policies.ids.include?(@filters[:ola_policy_id])
    @filters[:ola_policy_id] = [@filters[:ola_policy_id].to_s] unless errors.include?(:ola_policy)
  end

  private

  def valid_actor(actor_id)
    return false if Account.current.all_users.where(id: actor_id).blank?
    true
  end

  def valid_agent(agent_id)
    return false unless Account.current.agents_from_cache.detect { |a| a.id == agent_id } || Account.current.deactivated_agents_from_cache.detect { |a| a.id == agent_id }
    true
  end

  def valid_requester(requester_id)
    return false if Account.current.all_users.contacts.where(id: requester_id).blank?
    true
  end
end

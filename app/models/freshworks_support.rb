# frozen_string_literal: true
class FreshworksSupport < ApplicationRecord
  include ::UtilityConcerns::CentralService
  self.primary_key = :id
  serialize :role_configuration, Hash
  belongs_to_account
  validates :account_id, :role_configuration, :access_end_date, presence: true
  before_save :assign_created_or_updated_by_user
  after_commit :add_schedule_job, on: :create, if: :access_active?
  after_commit :update_schedule_job, on: :update, if: :access_end_date_changed_while_active?
  after_commit :add_or_remove_schedule_job, on: :update, if: :freshworks_support_mode_status_changed?
  after_commit :remove_schedule_job, on: :destroy
  after_commit :update_fw_support_agent_roles, on: [:update]
  after_commit :enqueue_fw_support_cleanup_after_disable, if: :disabled_or_destroyed?

  central_publishable central_target: :freshworks_support, blueprint: FreshworksSupportBlueprint

  def account_wide_role_ids=(account_wide_role_ids)
    role_configuration[:account_wide_role_ids] = account_wide_role_ids
  end

  def account_wide_role_ids
    role_configuration[:account_wide_role_ids]
  end

  def workspace_ids=(workspace_ids)
    role_configuration[:workspace_ids] = workspace_ids
  end

  def workspace_ids
    role_configuration[:workspace_ids]
  end

  def workspace_wide_role_ids=(workspace_wide_role_ids)
    role_configuration[:workspace_wide_role_ids] = workspace_wide_role_ids
  end

  def workspace_wide_role_ids
    role_configuration[:workspace_wide_role_ids]
  end

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

  private

  def assign_created_or_updated_by_user
    if new_record?
      self.created_by = User.current.id
    else
      self.updated_by = User.current.id
    end
  end

  def add_schedule_job
    end_date = Time.zone.parse(access_end_date.to_s)
    args = { method: 'enque_job', id: id, scheduled_time: end_date.iso8601, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: account.id, to_invoke: 'disable_freshworks_support_mode' } }
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, **args)
  end
  alias_method :update_schedule_job, :add_schedule_job

  def remove_schedule_job
    args = { method: 'deque_job', id: id, partition: KairosWrapper::LOW_RPM, webhook_params: { to_invoke: 'disable_freshworks_support_mode' } }
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, **args)
  end

  def add_or_remove_schedule_job
    if active?
      add_schedule_job
    else
      remove_schedule_job
    end
  end

  def access_active?
    active? && access_end_date.present?
  end

  def access_end_date_changed_while_active?
    !previous_changes.key?(:active) && active && previous_changes.key?(:access_end_date)
  end

  def freshworks_support_mode_status_changed?
    previous_changes.key?(:active)
  end

  def disabled_or_destroyed?
    (previous_changes.key?(:active) && !active?) || destroyed?
  end

  def update_fw_support_agent_roles
    pre_role_val, cur_role_val = previous_changes[:role_configuration]
    return unless pre_role_val.is_a?(Hash) && cur_role_val.is_a?(Hash)
    ac_wide_roles_changed = (pre_role_val[:account_wide_role_ids] != cur_role_val[:account_wide_role_ids])
    ws_wide_roles_changed = pre_role_val.slice(:workspace_ids, :workspace_wide_role_ids) != cur_role_val.slice(:workspace_ids, :workspace_wide_role_ids)
    options = { account_wide_roles_changed: ac_wide_roles_changed, workspace_wide_roles_changed: ws_wide_roles_changed }
    options[:unmap_workspaces] = pre_role_val[:workspace_ids] - workspace_ids if ws_wide_roles_changed
    SidekiqWorker.enqueue(UpdateFreshworksSupportAgentRoles, options) if ac_wide_roles_changed || ws_wide_roles_changed
  end

  def enqueue_fw_support_cleanup_after_disable
    SidekiqWorker.enqueue(FreshworksSupportModeCleanup, { account_id: Account.current.id })
  end
end

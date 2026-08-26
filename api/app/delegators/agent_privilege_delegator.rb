# frozen_string_literal: true

class AgentPrivilegeDelegator < BaseDelegator
  attr_reader :current_user

  validate :validate_work_schedule_privilege, if: -> { @work_schedule_id.present? }
  validate :validate_workload_configs_privilege, if: -> { @workload_configs.present? }

  def initialize(params, current_user)
    @current_user = current_user
    @work_schedule_id = params[:work_schedule_id]
    @workload_configs = params[:workload_configs]
  end

  private

  def validate_work_schedule_privilege
    can_manage = current_user.manage_work_schedule_privilege?
    errors.add(:access_denied, :access_denied) unless can_manage
  end

  def validate_workload_configs_privilege
    can_manage = current_user.manage_workload_configs_privilege?
    errors.add(:access_denied, :access_denied) unless can_manage
  end
end

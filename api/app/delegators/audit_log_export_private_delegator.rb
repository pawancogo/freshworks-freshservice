# frozen_string_literal: true
class AuditLogExportPrivateDelegator < BaseDelegator
  validate :workspace_validation, if: -> { errors.blank? }

  def initialize(params)
    @filters = params[:filters]
    @workspace_display_id_filter_param = Array(params[:filters][:workspace_display_id]).map(&:to_i) if @filters.present?
  end

  def workspace_validation
    return if @workspace_display_id_filter_param.blank?
    privileged_workspace_display_ids = User.current.user_workspaces(:manage_audit_logs).map(&:display_id)
    if @workspace_display_id_filter_param.any? { |id| id == Workspace::WORKSPACE_DISPLAY_ID_ZERO }
      errors.add(:workspace, :invalid_workspace_display_id) if privileged_workspace_display_ids.empty?
    else
      errors.add(:workspace, :invalid_workspace_display_id) unless @workspace_display_id_filter_param.all? { |id| privileged_workspace_display_ids.include?(id) }
    end
  end
end

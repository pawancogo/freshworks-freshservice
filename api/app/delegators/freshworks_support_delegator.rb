# frozen_string_literal: true
class FreshworksSupportDelegator < BaseDelegator
  validate :validate_account_wide_role_ids
  validate :validate_workspace_ids
  validate :validate_workspace_wide_role_ids
  validate :validate_access_end_date_on_activation, if: -> { @active && @access_end_date.blank? }, on: :update

  def initialize(params)
    @access_end_date = params[:access_end_date]
    @active = params[:active]
    @account_wide_role_ids = params[:account_wide_role_ids]
    @workspace_ids = params[:workspace_ids]
    @workspace_wide_role_ids = params[:workspace_wide_role_ids]
  end

  def validate_account_wide_role_ids
    return if @account_wide_role_ids.blank?
    roles = Workspace.single_workspace_mode ? Account.current.roles_from_cache : Account.current.roles_from_cache.select(&:admin_role?)
    invalid_ids = @account_wide_role_ids - roles.map(&:id)
    errors.add(:account_wide_role_ids, message: :invalid_list, list: invalid_ids.join(', ')) if invalid_ids.present?
  end

  def validate_workspace_ids
    return if @workspace_ids.blank?
    invalid_ids = @workspace_ids - Account.current.workspaces_from_cache.visible.map(&:display_id)
    errors.add(:workspace_ids, message: :invalid_list, list: invalid_ids.join(', ')) if invalid_ids.present?
  end

  def validate_workspace_wide_role_ids
    return if @workspace_wide_role_ids.blank?
    invalid_ids = @workspace_wide_role_ids - Account.current.roles_from_cache.map(&:id)
    errors.add(:workspace_wide_role_ids, message: :invalid_list, list: invalid_ids.join(', ')) if invalid_ids.present?
  end

  def validate_access_end_date_on_activation
    errors.add(:access_end_date, message: :freshworks_access_expired_access_end_date) if Account.current.freshworks_support.access_end_date.past?
  end
end

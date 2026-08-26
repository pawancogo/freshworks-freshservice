# frozen_string_literal: true
class FreshworksSupportValidation < ApiValidation
  attr_accessor :access_end_date, :account_wide_role_ids, :workspace_ids, :workspace_wide_role_ids, :active
  validates :access_end_date, required: true, on: :create
  validates :access_end_date, date_time: true
  validates :active, data_type: { rules: 'Boolean' }
  validates :account_wide_role_ids, required: true, on: :create, if: -> { Workspace.single_workspace_mode }
  validates :account_wide_role_ids, :workspace_ids, :workspace_wide_role_ids, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0 }}
  validates :workspace_ids, :workspace_wide_role_ids, absence: true, if: -> { Workspace.single_workspace_mode }
  validate :valid_access_end_date?, if: -> { errors[:access_end_date].blank? }

  private

  def valid_access_end_date?
    return false if @access_end_date.blank?
    acc_end_date = Time.zone.parse(@access_end_date)
    errors.add(:access_end_date, message: :freshworks_access_invalid_access_end_date) if acc_end_date.past? || acc_end_date > 30.days.from_now
  end
end

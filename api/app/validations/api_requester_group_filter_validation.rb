# frozen_string_literal: true

class ApiRequesterGroupFilterValidation < FilterValidation
  include FilterHelper
  include Msp::Validation::WorkspaceValidation

  validates :order_by, data_type: { rules: String }, custom_inclusion: { in: RequesterGroupConstants::ORDER_BY_FIELDS }, if: -> { order_by }
  validates :workspace_ids, data_type: { rules: Array , allow_nil: true }, array: { custom_numericality: { only_integer: true, greater_than: 0 } }, if: -> { workspace_ids.present? }
  validates :workspace_id, data_type: { rules: Integer }, if: -> { workspace_id.present? }
  validate_for_account :validate_workspace_ids, if: -> { workspace_ids.present? }, mode: :itsm
  validate_for_account :validate_workspace_ids_for_msp, if: -> { workspace_ids.present? }, mode: :msp
  validate_workspace_id mod: :requester_groups, message: :workspace_not_allowed, if: -> { workspace_id.present? }

  private

  attr_reader :order_by, :workspace_ids, :workspace_id

  def validate_workspace_ids
    return if errors[:workspace_ids].present?

    errors.add(:workspace_ids, message: :workspaces_not_present, workspace_ids: workspace_ids.join(',')) if workspace_ids != [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
  end

  def validate_workspace_ids_for_msp
    return if errors[:workspace_ids].present?

    invalid_workspaces = workspace_ids - Account.current.workspaces_from_cache_by_display_ids.keys
    errors.add(:workspace_ids, message: :workspaces_not_present, workspace_ids: invalid_workspaces.join(',')) unless invalid_workspaces.empty?
  end
end

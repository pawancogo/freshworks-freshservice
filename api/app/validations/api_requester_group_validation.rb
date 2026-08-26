# frozen_string_literal: true

class ApiRequesterGroupValidation < ApiValidation
  validates :name, data_type: { rules: String, required: true }
  validates :name, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :workspace_id, data_type: { rules: Integer }
  validate_for_account :valid_workspace_id_msp, mode: :msp, if: -> { workspace_id.present? }
  validate_for_account :valid_workspace_id_itsm, mode: :itsm, if: -> { workspace_id.present? }

  def attributes_to_be_stripped
    RequesterGroupConstants::ATTRIBUTES_TO_BE_STRIPPED
  end

  private

  attr_reader :name, :workspace_id

  def valid_workspace_id_msp
    return if Account.current.workspaces_from_cache_by_display_ids[workspace_id].present?

    errors.add(:workspace_id, message: :invalid_id, id: workspace_id)
  end

  def valid_workspace_id_itsm
    return if workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID

    errors.add(:workspace_id, message: :invalid_id, id: workspace_id)
  end
end

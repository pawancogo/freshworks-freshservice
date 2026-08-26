# frozen_string_literal: true

module Catalog
  class ApiItemFilterValidation < FilterValidation
    validates_for_account :applicable_to_workspace_id, custom_numericality: { only_integer: true, ignore_string: :allow_string_param }, mode: :msp
    validate_for_account :validate_applicable_to_workspace_id, mode: :msp, if: -> { applicable_to_workspace_id.present? && errors[:applicable_to_workspace_id].blank? }

    private

    attr_reader :applicable_to_workspace_id

    def validate_applicable_to_workspace_id
      valid_workspace_ids = [-1, *Account.current.workspaces_from_cache_by_display_ids.keys]
      errors.add(:applicable_to_workspace_id, :invalid_client_id, invalid_client_ids: applicable_to_workspace_id, code: :invalid_workspace_id) if valid_workspace_ids.exclude?(applicable_to_workspace_id.to_i)
    end
  end
end

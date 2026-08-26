# frozen_string_literal: true
module Itil
  class ItilExportValidation < ExportValidation
    attr_accessor :state_filter, :workspace_id

    validates :state_filter, data_type: { rules: String, required: true }
    validates :workspace_id, custom_numericality: { only_integer: true, greater_than: 0 }, if: -> { workspace_id.present? }
  end
end

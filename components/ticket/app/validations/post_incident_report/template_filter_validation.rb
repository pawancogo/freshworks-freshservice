# frozen_string_literal: true

module PostIncidentReport
  class TemplateFilterValidation < FilterValidation
    attr_accessor :workspace_id

    validates :workspace_id, custom_numericality: { only_integer: true, allow_nil: true, ignore_string: :allow_string_param }, if: -> { workspace_id.present? }
  end
end

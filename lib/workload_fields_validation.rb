# frozen_string_literal: true

module WorkloadFieldsValidation
  extend ActiveSupport::Concern

  included do
    attr_accessor :planned_start_date, :planned_end_date, :planned_effort

    validates :planned_start_date, data_type: { allow_nil: true, allow_blank: true, rules: String,  message: :invalid_date_params, code: :invalid_date_params }, date_time: { allow_nil: true, allow_blank: true, code: :invalid_date_params, message: :invalid_date_params }
    validates :planned_end_date, data_type: { allow_nil: true, allow_blank: true, rules: String,  message: :invalid_date_params, code: :invalid_date_params }, date_time: { allow_nil: true, allow_blank: true, code: :invalid_date_params, message: :invalid_date_params }
    validates :planned_effort, custom_format: { with: ApiConstants::DURATION_REGEX, allow_nil: true, message: :invalid_effort_format }
  end
end

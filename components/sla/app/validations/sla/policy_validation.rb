# frozen_string_literal: true
module Sla
  class PolicyValidation < ::ApiValidation

    attr_reader :name, :description, :conditions, :escalations, :resolution, :active, :sla_details_attributes

    validates :name, allow_nil: false, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long }
    validates :description, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long }
    validates :conditions, data_type: { rules: Hash, allow_nil: false },
              custom_length: { maximum: 1, minimum: 1, message: :too_long_too_short, element_type: :key },
              hash: {
                any: { data_type: { rules: Array, allow_nil: false }, custom_length: { minimum: 1, maximum: PolicyConstants::MAX_CONDITIONS_PER_SLA, element_type: :conditions } },
                all: { data_type: { rules: Array, allow_nil: false }, custom_length: { minimum: 1, maximum: PolicyConstants::MAX_CONDITIONS_PER_SLA, element_type: :conditions } },
              }
    validates :escalations, data_type: { rules: Hash, allow_nil: false },
              custom_length: { maximum: 1, minimum: 1, message: :too_long_too_short, element_type: :escalation },
              hash: {
                resolution: {
                  data_type: { rules: Hash, required: true, allow_nil: false },
                }
              }
    validates :sla_details_attributes, data_type: { rules: Array }, custom_length: { maximum: Itil::ChangeConstants::PRIORITIES.size, message: :too_long, element_type: :sla_details_attributes }

    validates :active, data_type: { rules: 'Boolean', force_allow_string: true }

    validate :sla_details_validation, if: -> { sla_details_attributes.present? }

    def initialize(request_params, item = nil, allow_string_param = nil)
      self.skip_hash_params_for_parameters = ['resolution']
      super
    end

    def sla_details_validation
      sla_details_attributes.each_with_index do |sla_detail, index|
        detail_validation(sla_detail, index)
      end
    end

    def detail_validation(sla_detail, index)
      validation = SlaDetailValidation.new(sla_detail)
      return if validation.valid?
      validation.errors.each do |error|
        error_obj = { message: error.message, nested_field: "[#{index}].#{error.attribute}" }.merge(validation.error_options[error.attribute])
        errors.add("sla_details_attributes", **error_obj)
      end
    end
  end
end

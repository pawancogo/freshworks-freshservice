# frozen_string_literal: true
module IntelligentAssignment
  class PolicyValidation < ::ApiValidation
    attr_reader :module_type, :workspace_id, :data, :name, :description, :conditions, :assignment_config, :active, :modules, :ticket_id

    validates :module_type, data_type: { rules: String }, required: true, custom_inclusion: { in: IntelligentAssignment::Public::Constants::MODULE_TYPES }, on: [:create, :update]
    validates :name, required: true, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long } , on: [:create, :update]
    validates :description, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT, message: :too_long }, on: [:create, :update]
    validates :data, data_type: { rules: Hash }, required: true, on: [:create, :update]
    validates :ticket_id, data_type: { rules: String, allow_nil: false }, required: true, on: [:preview]
    validates :assignment_config, data_type: { rules: Hash, required: true, allow_nil: false },
              custom_length: { maximum: 3, minimum: 3, message: :too_long_too_short, element_type: :key },
              hash: {
                availability: { data_type: {rules: 'Boolean'} },
                load_score: {data_type: {rules: Integer}},
                skill_score: {data_type: {rules: Integer}},
              }, on: [:create, :update]
    validates :conditions, data_type: { rules: Hash, required: true, allow_nil: false },
              hash: {
                any: { data_type: { rules: Array, allow_nil: false, required: false }, custom_length: { minimum: 0, maximum: IntelligentAssignment::Public::Constants::MAX_CONDITIONS, element_type: :conditions, message: :too_long_too_short } },
                all: { data_type: { rules: Array, allow_nil: false, required: false }, custom_length: { minimum: 0, maximum: IntelligentAssignment::Public::Constants::MAX_CONDITIONS, element_type: :conditions, message: :too_long_too_short } },
              }, on: [:create, :update]
    validates :active, required: true, data_type: {rules: 'Boolean'}, on: [:toggle]

    validates :modules, required: true, data_type: { rules: Array, allow_nil: false, required: true },
              custom_length: { minimum: 2, maximum: 2 },
              array: { inclusion: { in: %w(requester ticket) } }, on: [:filter_component_source_data]

    def initialize(request_params)
      super(request_params)  if request_params
    end
  end
end

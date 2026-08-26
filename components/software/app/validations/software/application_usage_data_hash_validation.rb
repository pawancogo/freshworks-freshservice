# frozen_string_literal: true

module Software
  class ApplicationUsageDataHashValidation < ApiValidation
    attr_accessor :data

    validates :data, data_type: { rules: Array }, array: { data_type: { rules: Integer }, custom_numericality: { custom_message: 'should be an array of positive integer or -1 for unlimited', only_integer: true, greater_than: -2, allow_nil: false }}, custom_length: { minimum: 1, maximum: 2, element_type: 'Integer', message: :too_long_too_short }, unless: -> { @nested_data }
    validates :data, data_type: { rules: Array }, array: { data_type: { rules: Hash, required: true, allow_nil: false }, 
                                                         hash: {
                                                           name: { data_type: { rules: String, allow_nil: false }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short } },
                                                           data: { data_type: { rules: Array }, array: { data_type: { rules: Integer }, custom_numericality: { custom_message: 'should be an array of positive integer or -1 for unlimited', only_integer: true, greater_than: -2, allow_nil: false }}, custom_length: { minimum: 1, maximum: 2, element_type: 'Integer', message: :too_long_too_short } }
                                                         }  
                                                       }, if: -> { @nested_data }

    def initialize(line_item, is_nested_data = false)
      @nested_data = is_nested_data
      super(line_item)
    end
  end
end

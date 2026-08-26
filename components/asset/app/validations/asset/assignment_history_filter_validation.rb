# frozen_string_literal: true
module Asset
  class AssignmentHistoryFilterValidation < FilterValidation
    def initialize(request_params, item = nil, allow_string_param = true)
      super(request_params, item, allow_string_param)
    end

    attr_accessor :module_name, :module_id

    validates :module_name, custom_inclusion: { in: %w(assets users) }
    validates :module_id, required: :true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  end
end

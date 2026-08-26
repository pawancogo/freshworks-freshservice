# frozen_string_literal: true

module Entity
  class EntityFilterValidation < FilterValidation
    attr_accessor :status

    validates :status, data_type: { rules: String, allow_nil: true },
                       custom_inclusion: { in: Constants::STATUSES.keys.map(&:to_s), message: :not_included_in_list },
                       allow_nil: true

    def initialize(request_params, item = nil, allow_string_param = true)
      super(request_params, item, allow_string_param)
    end
  end
end

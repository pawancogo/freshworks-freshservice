# frozen_string_literal: true

module Itam
  class ServiceRequestFulfillmentsValidationFactory
    def self.create(params, item = nil, allow_string_param = false)
      "Itam::ServiceRequestFulfillmentsValidation::#{params[:action].classify}".constantize.new(params, item, allow_string_param)
    end
  end
end

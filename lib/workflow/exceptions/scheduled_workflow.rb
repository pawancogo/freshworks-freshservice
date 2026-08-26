# frozen_string_literal: true
module Workflow
  module Exceptions
    module ScheduledWorkflow
      class StaleError < Workflow::Exceptions::Base::BadRequestError
        def initialize(message = self.class.name.split("::").last, details: {})
          @status_code = details[:response_code] || 500
          @message = message
          @details = details
          @error_type = details[:error_type]
          super(message)
        end
      end
    end
  end
end

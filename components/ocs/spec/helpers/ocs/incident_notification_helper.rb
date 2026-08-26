# frozen_string_literal: true

module Ocs
  module IncidentNotificationHelper
    private

    def unaccepted_response
      wrap_response_object(false)
    end

    def accepted_response
      wrap_response_object(true)
    end

    def wrap_response_object(bool)
      allow_any_instance_of(Oncall::Response).to receive(:accepted?).and_return(bool)
      Oncall::Response.new(response: nil)
    end
  end
end

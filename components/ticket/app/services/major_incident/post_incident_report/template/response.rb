# frozen_string_literal: true
module MajorIncident
  module PostIncidentReport
    module Template
      # Represents a response object for the post-incident-report-template.
      class Response
        attr_accessor :success, :item, :error_options_present
        alias :success? :success

        # Initializes a new Response object.
        #
        # @param success_status [Boolean] The success status of the response.
        # @param response_object [Object] The response object.
        # @param error_options_present [Boolean] Whether error options are present.
        def initialize(success_status, response_object, error_options_present = false)
          self.success = success_status
          self.item = response_object
          self.error_options_present = error_options_present
        end
      end
    end
  end
end

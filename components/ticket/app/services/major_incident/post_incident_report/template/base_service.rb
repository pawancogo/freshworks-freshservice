# frozen_string_literal: true

module MajorIncident
  module PostIncidentReport
    module Template
      # Base service class for building and saving post-incident-report-template.
      class BaseService < ApplicationService
        # Initialize the BaseService.
        #
        # @param item [Helpdesk::PostIncidentReportTemplate] The item to be processed.
        # item will be of Helpdesk::PostIncidentReportTemplate when invoked from CreateService,
        # @param params [Hash] The parameters to be used during processing.
        def initialize(item = nil, params)
          @item = item
          @params = params
        end

        def call
          build_template
          save_template
        end

        private

        attr_reader :item, :params

        # Raises a NotImplementedError. Subclasses should implement this method.
        def build_template
          raise NotImplementedError
        end

        # Saves the item and builds a response object based on the result.
        #
        # @return [Response] The response object.
        def save_template
          if item.save
            build_response(success_status: true, item: item, error_options_present: false)
          else
            build_response(success_status: false, item: item, error_options_present: true)
          end
        end

        # Builds a response object based on the provided parameters.
        #
        # @param success_status [Boolean] The status of the response (success or failure).
        # @param item [Object] The item to be included in the response.
        # @param error_options_present [Boolean] Whether error options are present in the response.
        # @return [Response] The response object.
        def build_response(success_status:, item:, error_options_present:)
          Response.new(success_status, item, error_options_present)
        end
      end
    end
  end
end

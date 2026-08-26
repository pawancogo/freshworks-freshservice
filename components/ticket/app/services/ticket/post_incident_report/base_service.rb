# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    # Base service class for building and saving post-incident reports.
    class BaseService < ApplicationService
      # Initialize the BaseService.
      #
      # @param item [Helpdesk::Ticket, Helpdesk::PostIncidentReport] The item to be processed.
      # item will be of Helpdesk::Ticket when invoked from CreateService,
      # @param params [Hash] The parameters to be used during processing.
      def initialize(item, params)
        @item = item
        @params = params
      end

      # Executes the service, including building, and saving the post-incident report.
      # This method combines the process of building the post-incident report and saving the report.
      #
      # @return [Response] The response object.
      def call
        build_post_incident_report
        save_post_incident_report
      end

      private

      attr_reader :item, :params

      # Raises a NotImplementedError. Subclasses should implement this method.
      def build_post_incident_report
        raise NotImplementedError
      end

      # Saves the item and builds a response object based on the result.
      #
      # @return [Response] The response object.
      def save_post_incident_report
        if item.save
          build_response(success_status: true, item: item, error_options_present: false)
        else
          build_response(success_status: false, item: item, error_options_present: false)
        end
      end

      # Parses the HTML content using the TemplateParser.
      #
      # @param ticket [Helpdesk::Ticket] The ticket object for which the template is being parsed.
      # @return [String] The parsed HTML content.
      def parse_template(ticket)
        TemplateParser.call(ticket, params[:content_html])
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

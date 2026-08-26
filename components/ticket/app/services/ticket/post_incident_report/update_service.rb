# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    # Service class responsible for updating a post-incident report.
    class UpdateService < BaseService
      private

      # Builds the updated post-incident report based on the provided parameters.
      def build_post_incident_report
        item.assign_attributes(params)
        item.content_html = parse_template(item.ticket) if params[:content_html].present?
      end
    end
  end
end

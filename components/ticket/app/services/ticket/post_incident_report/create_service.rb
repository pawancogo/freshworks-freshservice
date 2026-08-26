# frozen_string_literal: true

module Ticket
  module PostIncidentReport
    # Service class responsible for creating a new post-incident report.
    class CreateService < BaseService
      private

      # Builds a new post-incident report based on the provided parameters.
      def build_post_incident_report
        @item = item.build_post_incident_report(params).tap do |pir|
          pir.updated_by = current_user.id
          pir.content_html = parse_template(item)
          pir.workspace_id = item.workspace_id
        end
      end
    end
  end
end

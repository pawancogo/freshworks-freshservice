# frozen_string_literal: true

module MajorIncident
  module PostIncidentReport
    module Template
      # Service class responsible for creating a new post-incident-report-template.
      class CreateService < BaseService
        private

        # Builds a new post-incident-report-template based on the provided parameters.
        def build_template
          template_params = { name: params[:name], template_data: params[:template_data], workspace_id: Workspace.current.display_id }
          template_params[:state] = params[:state] if params[:state].present?
          template_params[:is_related_incident_enabled] = params[:is_related_incident_enabled] if params[:is_related_incident_enabled].present?
          @item = Helpdesk::PostIncidentReportTemplate.new(template_params)
        end
      end
    end
  end
end

# frozen_string_literal: true
module PostIncidentReport
  class TemplateBlueprint < ApplicationBlueprint
    view :table_ui_private do
      include_view :skeleton
      field :name, name: :title
      field :state_before_type_cast, name: :state
      fields :created_by, :updated_by, :primary, :workspace_id, :is_related_incident_enabled
      field :post_incident_reports do |template|
        {
          count: template.post_incident_reports.count
        }
      end
    end

    view :list_view do
      include_view :table_ui_private
      excludes :created_by, :updated_by, :state, :is_related_incident_enabled, :post_incident_reports, :created_at, :updated_at
    end

    view :private_api do
      include_view :table_ui_private
      field :template_data, name: :content_html
    end

    view :public_api do
      include_view :private_api
      excludes :post_incident_reports, :is_related_incident_enabled, :created_by
      field :related_incident_enabled?, name: :related_incident_enabled
      field :primary?, name: :primary
    end

    view :public_api_index do
      include_view :public_api
      excludes :content_html
    end
  end
end

# frozen_string_literal: true
module PostIncidentReport
  class PersonalisedColumnsViewsController < ::PersonalisedColumnsViewsController
    before_action :api_set_locale

    private

    def cname
      'post_incident_report'
    end

    def fetch_all_fields
      @header_fields = []
      @selected_columns = @personalised_columns_view.present? ? @personalised_columns_view.data_set['columns'].symbolize_keys! : {}
      @frozen_columns = @personalised_columns_view.present? ? @personalised_columns_view.data_set['frozen_columns'] : []
      @header_fields.concat(fetch_table_default_fields)
      fetch_position_and_selected if @personalised_columns_view
    end

    def fetch_table_default_fields
      headers = Ticket::PostIncidentReport::TableViewConstants::TABLE_UI_COLUMNS

      if Workspace.multi_workspace_mode?
        workspace_columns = Ticket::PostIncidentReport::TableViewConstants::WORKSPACE_UI_COLUMNS.map(&:dup)
        max_position = headers.filter_map { |h| h[:position] }.max || 0
        workspace_columns.each { |col| col[:position] = max_position + 1 }
        headers = headers | workspace_columns
      end

      headers
    end

    def sanitize_columns
      params[:columns].present? && (params[:columns].keys - Ticket::PostIncidentReport::TableViewConstants::HEADER_COLUMNS).blank?
    end

    def personalised_column_view_name
      :post_incident_report_table_ui_headers
    end

    def render_fields
      render_view(PersonalisedColumnsViewBlueprint, @header_fields, 200, view: personalised_column_view_name, root: :headers)
    end

    def ember_view?
      true
    end
  end
end

# frozen_string_literal: true
module Task
  class PersonalisedColumnViewsController < PersonalisedColumnsViewsController
    before_action :api_set_locale, only: [:show]

    private

    def cname
      'task'
    end

    def fetch_all_fields
      @header_fields = []
      @selected_columns = @personalised_columns_view.present? ? @personalised_columns_view.data_set['columns'].symbolize_keys! : {}
      @frozen_columns = @personalised_columns_view.present? ? @personalised_columns_view.data_set['frozen_columns'] : nil
      @header_fields.concat(fetch_table_default_fields)
      fetch_position_and_selected if @personalised_columns_view
    end

    def fetch_table_default_fields
      headers = Task::ApiTasksContants::TABLE_UI_COLUMNS
      headers |= Task::ApiTasksContants::WORKLOAD_TABLE_UI_COLUMNS if Account.current.workload_management_enabled?
      headers |= Task::ApiTasksContants::WORKSPACE_UI_COLUMNS.map { |x| x.merge(label: CustomTranslate.by_strategy(x[:label])) } if Workspace.multi_workspace_mode?
      headers
    end

    def sanitize_columns
      params[:columns].keys.present? && (params[:columns].keys - Task::ApiTasksContants::HEADER_COLUMNS).blank?
    end

    def personalised_column_view_name
      :task_table_ui_headers
    end

    def render_fields
      render_view(PersonalisedColumnsViewBlueprint, @header_fields, 200, view: personalised_column_view_name, root: :headers)
    end

    def ember_view?
      true
    end
  end
end

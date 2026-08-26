# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  manage_team_dashboards do
    resource :"dashboard/board", only: [:create, :update, :destroy, :clone], visible_to: [:business_agent]
  end

  helpdesk_actions do
    resource :"dashboard/board", only: [
      :show, :update, :index, :more_info,
      :widgets_data, :widget_data_preview, :fetch_filter_data, :fetch_task_parent_module_data], visible_to: [:business_agent]
  end
end

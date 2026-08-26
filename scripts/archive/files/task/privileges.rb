# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  # Add Privileges here
  manage_ticket_tasks do
    resource :"itil/it_task", visible_to: [:business_agent]
    resource :"ticket/task", visible_to: [:business_agent]
    resource :"itil/ticket_task_field", visible_to: [:business_agent]
  end

  manage_tickets do
    resource :"itil/it_task", visible_to: [:business_agent]
    resource :"ticket/task", visible_to: [:business_agent]
    resource :"itil/ticket_task_field", visible_to: [:business_agent]
    resource :sample_data_loader, only: [:load_sample_data],  visible_to: [:business_agent]
  end

  view_changes do
    resource :"itil/it_task"
    resource :"change/change_task", only: [:index, :show]
  end

  manage_changes do
    resource :"change/change_task"
    resource :"itil/it_task"
  end

  create_changes do
    resource :"change/change_task", only: [:show, :index]
  end

  edit_changes do
    resource :"itil/it_task"
    resource :"change/change_task"
  end

  delete_changes do
    resource :"change/change_task", only: [:show, :index]
  end

  view_problems do
    resource :"itil/it_task"
    resource :"problem/problem_task", only: [:index, :show]
    resource :"itil/problem_task_field", only: [:index]
  end

  manage_problems do
    resource :"problem/problem_task"
    resource :"itil/it_task"
  end

  create_problems do
    resource :"problem/problem_task", only: [:show, :index]
  end

  edit_problems do
    resource :"problem/problem_task"
    resource :"itil/it_task"
    resource :"itil/problem_task_field", only: [:index]
  end

  view_releases do
    resource :"itil/it_task"
    resource :"release/release_task", only: [:index, :show]
  end

  manage_releases do
    resource :"release/release_task"
    resource :"itil/it_task"
  end

  create_releases do
    resource :"release/release_task", only: [:index, :show]
  end

  edit_releases do
    resource :"release/release_task"
    resource :"itil/it_task"
  end

  delete_releases do
    resource :"release/release_task", only: [:index, :show]
  end

  view_projects do
    resource :"task", only: [:filter, :task_dashboard], visible_to: [:business_agent]
    resource :"itil/it_task", visible_to: [:business_agent]
    resource :"project/api_task", only: [:index, :show, :destroy, :create, :update], visible_to: [:business_agent]
    resource :"project/task", visible_to: [:business_agent]
    resource :"task_comment", only: [:new, :create, :edit, :update, :destroy], visible_to: [:business_agent]
  end

  manage_configuration_settings do
    resource :"itil/problem_task_field"
    resource :"itil/change_task_field"
    resource :"itil/release_task_field"
  end

end

# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  # Add Privileges here
  manage_ticket_tasks do
    resource :"itil/it_task", visible_to: [:business_agent]
    resource :"ticket/task", only: [:create, :index, :show, :update, :destroy, :update_tasks], visible_to: [:business_agent]
    resource :"itil/ticket_task_field", visible_to: [:business_agent]
    resource :"task/task_list", visible_to: [:business_agent]
    resource :"task/task_filter", only: [:index, :create, :update, :show, :destroy, :star, :unstar], visible_to: [:business_agent]
    resource :"task/task_bulk_action", only: [:update_multiple, :delete_multiple], visible_to: [:business_agent]
  end

  manage_tickets do
    resource :"itil/it_task", visible_to: [:business_agent]
    resource :"ticket/task", only: [:create, :index, :show, :update, :destroy], visible_to: [:business_agent]
    resource :"itil/ticket_task_field", visible_to: [:business_agent]
    resource :"task/task_list", visible_to: [:business_agent]
    resource :"task/task_filter", only: [:index, :create, :update, :show, :destroy, :star, :unstar], visible_to: [:business_agent]
    resource :"task/task_bulk_action", only: [:update_multiple, :delete_multiple], visible_to: [:business_agent]
  end

  edit_ticket_tasks_dependency do
    resource :"ticket/task", only: [:update_dependency], visible_to: [:business_agent]
  end

  reorder_ticket_tasks do
    resource :"ticket/task", only: [:update_tasks], visible_to: [:business_agent]
  end

  view_changes do
    resource :"itil/it_task"
    resource :"change/change_task", only: [:index, :show]
    resource :"task/task_list"
    resource :"task/task_filter", only: [:index, :create, :update, :show, :destroy, :star, :unstar]
    resource :"task/task_bulk_action", only: [:update_multiple, :delete_multiple]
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
    resource :"change/change_task", only: [:create, :index, :show, :update, :destroy]
  end

  manage_change_tasks do
    resource :"itil/it_task"
    resource :"change/change_task", only: [:create, :index, :show, :update, :destroy, :update_tasks]
  end

  edit_change_tasks_dependency do
    resource :"change/change_task", only: [:update_dependency]
  end

  reorder_change_tasks do
    resource :"change/change_task", only: [:update_tasks]
  end

  delete_changes do
    resource :"change/change_task", only: [:show, :index]
  end

  view_problems do
    resource :"itil/it_task"
    resource :"problem/problem_task", only: [:index, :show]
    resource :"itil/problem_task_field", only: [:index]
    resource :"task/task_list"
    resource :"task/task_filter", only: [:index, :create, :update, :show, :destroy, :star, :unstar]
    resource :"task/task_bulk_action", only: [:update_multiple, :delete_multiple]
  end

  manage_problems do
    resource :"problem/problem_task"
    resource :"itil/it_task"
  end

  create_problems do
    resource :"problem/problem_task", only: [:show, :index]
  end

  edit_problems do
    resource :"problem/problem_task", only: [:create, :index, :show, :update, :destroy], owned_by: { scoper: :problems, find_by: :display_id, param_name: :problem_id }
    resource :"itil/it_task"
    resource :"itil/problem_task_field", only: [:index]
  end

  manage_problem_tasks do
    resource :"problem/problem_task", only: [:create, :index, :show, :update, :destroy, :update_tasks], owned_by: { scoper: :problems, find_by: :display_id, param_name: :problem_id }
    resource :"itil/it_task"
    resource :"itil/problem_task_field", only: [:index]
  end

  edit_problem_tasks_dependency do
    resource :"problem/problem_task", only: [:update_dependency]
  end

  reorder_problem_tasks do
    resource :"problem/problem_task", only: [:update_tasks]
  end

  view_releases do
    resource :"itil/it_task"
    resource :"release/release_task", only: [:index, :show]
    resource :"task/task_list"
    resource :"task/task_filter", only: [:index, :create, :update, :show, :destroy, :star, :unstar]
    resource :"task/task_bulk_action", only: [:update_multiple, :delete_multiple]
  end

  manage_releases do
    resource :"release/release_task"
    resource :"itil/it_task"
  end

  create_releases do
    resource :"release/release_task", only: [:index, :show]
  end

  edit_releases do
    resource :"release/release_task", only: [:create, :index, :show, :update, :destroy]
    resource :"itil/it_task"
  end

  manage_release_tasks do
    resource :"release/release_task", only: [:create, :index, :show, :update, :destroy, :update_tasks]
    resource :"itil/it_task"
  end

  edit_release_tasks_dependency do
    resource :"release/release_task", only: [:update_dependency]
  end

  reorder_release_tasks do
    resource :"release/release_task", only: [:update_tasks]
  end

  delete_releases do
    resource :"release/release_task", only: [:index, :show]
  end

  view_projects do
    resource :"task", only: [:filter, :task_dashboard], visible_to: [:business_agent]
    resource :"itil/it_task", visible_to: [:business_agent]
    resource :"project/api_task", only: [:index, :show, :destroy, :create, :update], visible_to: [:business_agent]
    resource :"project/task", visible_to: [:business_agent]
    resource :"project/task_comment", only: [:new, :create, :edit, :update, :destroy], visible_to: [:business_agent]
  end

  manage_configuration_settings do
    resource :"itil/problem_task_field"
    resource :"itil/change_task_field"
    resource :"itil/release_task_field"
  end

  helpdesk_actions do
    resource :"task/personalised_column_view", only: [:save, :show], visible_to: [:business_agent]
    resource :"task/task_list", only: [:set_view_preference], visible_to: [:business_agent]
    # Agent with view_problem access can able to view/edit assigned task belongs to change.
    resource :"itil/ticket_task_field", only: [:index]
    resource :"itil/problem_task_field", only: [:index]
    resource :"itil/change_task_field", only: [:index]
    resource :"itil/release_task_field", only: [:index]
  end
end

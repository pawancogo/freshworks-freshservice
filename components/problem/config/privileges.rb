# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  admin_tasks do # need to be removed after ESM migration
    resource :"problem/problem", only: [:api_form_fields]
  end

  manage_fields_and_tags do
    resource :"problem/problem", only: [:api_form_fields]
  end
  
  view_problems do
    resource :"itil/problem", only: [:index]
    resource :"itil/problem", only: [:show, :view_tab, :list_incidents, :list_changes,
                                     :full_paginate, :custom_search, :common_filter_options,
                                     :custom_view_save, :problem_summary, :load_freshrelease_modals, :export_activities, :refresh_filter_fields], owned_by: { scoper: :problems, find_by: :display_id }
    resource :"problem/problem", only: [:index, :filtered_index, :set_view_preference, :fetch_drop_down_values, :itil_search, :api_form_fields, :export]
    resource :"problem/problem_filter", only: [:index, :create, :update, :show, :destroy, :star, :unstar]
    resource :"problem/problem_note", only: [:index, :show], owned_by: { scoper: :problems, find_by: :display_id, param_name: :problem_id }
    resource :"problem/problem_note", only: [:create]
    resource :'itil/note', only: [:create]
    resource :"problem/ticket", only: [:index]
    resource :"problem/change", only: [:index]

    resource :"problem/personalised_columns_view", only: [:show, :save, :save_frozen_columns]
    resource :"problem/problem", only: [:api_form_fields]
    resource :"problem/asset", only: [:index]
    resource :"problem/watcher"
    resource :"problem/planning_field", only: [:index]
    resource :"problem/solution", only: [:index]
    # used for API V2
    resource :"problem/problem", only: [:show, :tabs, :activities, :export_activities, :adjacent_items], owned_by: { scoper: :problems, find_by: :display_id }
  end

  manage_problems do
    resource :"itil/problem", only: [:new, :create, :new_problem]
    resource :"itil/problem", only: [:edit, :update, :create_resolution, :known_error, :unlink_resolution,
                                     :link_incident, :unlink_incident, :link_change, :unlink_change, :assign, :pick_problems,
                                     :close, :quick_assign, :assign_to_agent, :attach_ci, :detach_ci,
                                     :problem_summary, :solution_categories, :load_freshrelease_modals], owned_by: { scoper: :problems, find_by: :display_id }
    resource :"itil/link_module", only: [ :search_incident, :search_change, :search_solution, :link_solution ]
    resource :"itil/planning"

    resource :"problem/problem", only: [:quick_assign, :create, :update, :pick_up, :assign_multiple]
    resource :"problem/problem_note"
    resource :"itil/note"
  end

  create_problems do
    resource :"itil/problem", only: [:new, :create, :new_problem, :apply_workspace]
    resource :"itil/problem", only: [:link_incident, :unlink_incident, :load_detach, :custom_search,
                                     :common_filter_options, :custom_view_save, :load_freshrelease_modals], owned_by: { scoper: :problems, find_by: :display_id }
    resource :"problem/problem", only: [:create]

    resource :"itil/note", only: [:new, :create, :autocomplete]
    resource :"itil/link_module", only: [ :search_incident]
  end

  edit_problems do
    resource :"itil/problem", only: [:edit, :update, :link_incident, :unlink_incident, :link_change,
                                     :unlink_change, :create_resolution, :known_error, :unlink_resolution,
                                     :assign, :pick_problems, :close, :quick_assign, :assign_to_agent,
                                     :attach_ci, :detach_ci, :problem_summary, :load_detach,
                                     :custom_search, :common_filter_options, :custom_view_save,
                                     :solution_categories, :load_freshrelease_modals], owned_by: { scoper: :problems, find_by: :display_id }
    resource :"itil/link_module", only: [ :search_incident, :search_change, :search_solution, :link_solution ]
    resource :"itil/planning"
    resource :"itil/note"

    resource :"problem/problem", only: [:pick_up, :assign_multiple]
    resource :"problem/problem", only: [:update, :quick_action, :quick_assign], owned_by: { scoper: :problems, find_by: :display_id }
    resource :"problem/problem_note", owned_by: { scoper: :problems, find_by: :display_id, param_name: :problem_id }
    resource :"problem/ticket", only: [:api_search]
    resource :"problem/ticket", only: [:associate, :destroy], owned_by: { scoper: :problems, find_by: :display_id, param_name: :problem_id }
    resource :"problem/change", only: [:associate, :destroy], owned_by: { scoper: :problems, find_by: :display_id, param_name: :problem_id }
    resource :"problem/asset", only: [:associate, :detach], owned_by: { scoper: :problems, find_by: :display_id, param_name: :problem_id }
    resource :"problem/planning_field", only: [:create, :update, :destroy], owned_by: { scoper: :problems, find_by: :display_id, param_name: :problem_id }
    resource :"problem/solution", only: [:update, :search_solution], owned_by: { scoper: :problems, find_by: :display_id, param_name: :problem_id }
  end

  move_problems do
    resource :"itil/problem", only: [:move_workspace], owned_by: { scoper: :problems, find_by: :display_id }
    resource :"problem/problem", only: [:move_ws]
    resource :"problem/problem", only: [:move_workspace], owned_by: { scoper: :problems, find_by: :display_id }
  end

  delete_problems do
    resource :"itil/problem", only: [:destroy, :restore, :delete_forever, :empty_trash]
    resource :"problem/problem", only: [:delete_multiple, :restore_multiple, :empty_trash]
    resource :"problem/problem", only: [:destroy, :restore, :delete_forever], owned_by: { scoper: :problems, find_by: :display_id }
  end

  # ************** TIMESHEET **************************

  view_time_entries do
    resource :'problem/time_entry', only: [:index, :show, :create, :toggle_timer, :update, :destroy], owned_by: { scoper: :problems, find_by: :display_id, param_name: :problem_id }
  end
end

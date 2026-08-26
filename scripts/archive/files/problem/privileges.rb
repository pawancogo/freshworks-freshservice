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
                                     :custom_view_save, :problem_summary, :load_freshrelease_modals, :export_activities], owned_by: { scoper: :problems, find_by: :display_id }
    resource :"problem/problem", :only => [:index, :show, :filtered_index, :set_view_preference, :fetch_drop_down_values]
    resource :"problem/problem_note", :only => [:index, :show]
    resource :"problem/problem_task", only: [:index, :show]

    resource :"itil/it_task"

    resource :"problem/personalised_columns_view", only: [:save,:save_frozen_columns]
  end

  manage_problems do
    resource :"itil/problem", only: [:new, :create, :new_problem]
    resource :"itil/problem", only: [:edit, :update, :create_resolution, :known_error, :unlink_resolution,
                                     :link_incident, :unlink_incident, :link_change, :unlink_change, :assign, :pick_problems,
                                     :close, :quick_assign, :assign_to_agent, :attach_ci, :detach_ci,
                                     :problem_summary, :solution_categories, :load_freshrelease_modals], owned_by: { scoper: :problems, find_by: :display_id }
    resource :"itil/link_module", only: [ :search_incident, :search_change, :search_solution, :link_solution ]
    resource :"itil/planning"

    resource :"problem/problem", :only => [:quick_assign, :create, :update]
    resource :"problem/problem_note"
    resource :"problem/problem_task"

    resource :"itil/it_task"
    resource :"itil/note"
  end

  create_problems do
    resource :"itil/problem", only: [:new, :create, :new_problem]
    resource :"itil/problem", only: [:link_incident, :unlink_incident, :load_detach, :custom_search,
                                     :common_filter_options, :custom_view_save, :load_freshrelease_modals], owned_by: { scoper: :problems, find_by: :display_id }
    resource :"problem/problem", only: [:create]
    resource :"problem/problem_note", only: [:show, :index]
    resource :"problem/problem_task", only: [:show, :index]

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

    resource :"problem/problem", :only => [:quick_assign, :update]
    resource :"problem/problem_note"
    resource :"problem/problem_task"

    resource :"itil/it_task"
    resource :"itil/note"
  end

  delete_problems do
    resource :"itil/problem", only: [:destroy, :restore, :delete_forever, :empty_trash]
    resource :"problem/problem", only: [:destroy, :restore]
  end
end

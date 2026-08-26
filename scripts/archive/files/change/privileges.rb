# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  # ************** ACCOUNT **************************
  manage_change_lifecycle do
    resource :"itil/change", only: [:cab_change_search]
    resource :"change/change_window" , only: [:create, :update, :index, :show, :destroy, :matching_windows, :map_changes, :overlapping_windows]
    resource :"change/cab_meeting" , only: [:create, :update, :index, :show, :destroy, :matching_windows, :map_changes,
                                             :overlapping_windows, :save_agenda, :associated_changes, :get_agenda_comment,
                                             :save_agenda_comment, :send_cab_summary, :meeting_summary]
  end

  # ************** CHANGES **************************
  view_changes do
    resource :"itil/change", only: [:index, :full_paginate, :custom_search, :change_properties, :custom_view_save]
    resource :"itil/change", only: [:show, :list_releases, :list_problems, :list_incidents, :list_projects, :view_tab, :rhs_menu,
                                    :load_analysis, :common_filter_options, :print, :possible_states, :change_summary,
                                    :show_removed_state_changes, :export_activities, :load_freshrelease_modals], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change", only: [:index, :filtered_index, :form_fields, :set_view_preference, :fetch_drop_down_values, :api_form_fields]
    resource :"change/change", only: [:show, :fetch_change_status_values], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/cab_meeting", only: [:show]
    resource :"change/change_window" , only: [:calendar_data, :show]
    resource :"change/change_window" , only: [:matching_windows], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change_note", only: [:index, :show], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/change_task", only: [:index, :show]

    resource :"itil/it_task"

    resource :"change/personalised_columns_view", only: [:save, :save_frozen_columns]
  end

  manage_changes do
    resource :"itil/change", only: [:new, :new_change, :create, :pick_changes, :assign_to_agent, :assign, :custom_view_save, :cab_change_search]
    resource :"itil/change", only: [:edit, :update, :close, :quick_assign, :update_review, :delete_review, :link_incident,
                                    :unlink_incident, :link_problem, :unlink_problem, :link_project, :unlink_project, :link_release, :unlink_release,
                                    :load_detach, :attach_ci, :detach_ci, :change_summary, :custom_search, :common_filter_options, :possible_states, :load_freshrelease_modals], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change", only: [:create]
    resource :"change/change", only: [:update, :quick_assign], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change_note", owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/change_task"

    resource :"itil/it_task"
    resource :"itil/note", owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id  }
    resource :"itil/link_module", only: [ :search_incident, :search_problem, :search_release, :search_project ]
    resource :"itil/planning", owned_by: { scoper: :itil_changes, find_by: :display_id }
  end

  create_changes do
    resource :"itil/change", only: [:new, :create, :new_change, :apply_template, :custom_view_save]
    resource :"itil/change", only: [:link_incident, :unlink_incident, :link_problem, :unlink_problem, :link_project, :unlink_project,
                                    :load_detach, :custom_search, :common_filter_options,
                                    :possible_states, :detect_collision, :load_freshrelease_modals], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change", only: [:create, :form_fields]
    resource :"change/change_note", only: [:create], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/change_task", only: [:show, :index]

    resource :"itil/note", only: [:new, :create, :autocomplete], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"itil/link_module", only: [ :search_incident, :search_problem, :search_project ]
  end

  edit_changes do
    resource :"itil/change", only: [:pick_changes, :assign_to_agent, :assign, :custom_view_save]
    resource :"itil/change", only: [:edit, :update, :close, :quick_assign,
                                    :update_review, :delete_review, :load_detach, :attach_ci, :detach_ci,
                                    :link_incident, :unlink_incident, :link_problem, :unlink_problem, :link_project, :unlink_project, :link_release,
                                    :unlink_release, :custom_search, :common_filter_options, :possible_states, :detect_collision, :load_freshrelease_modals], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change", only: [:update, :quick_assign], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change_note", owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/change_task"

    resource :"itil/it_task"
    resource :"itil/note", owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"itil/link_module", only: [ :search_incident, :search_problem, :search_project, :search_release ]
    resource :"itil/planning", owned_by: { scoper: :itil_changes, find_by: :display_id }

  end

  delete_changes do
    resource :"itil/change", only: [:destroy, :restore, :delete_forever, :empty_trash]
    resource :"change/change", only: [:destroy, :restore], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change_task", only: [:show, :index]
  end

  view_changes do
    resource :'change/change_filter', only: [:show]
  end
end

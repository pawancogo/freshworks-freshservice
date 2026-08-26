# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  # ************** ACCOUNT **************************
  manage_change_lifecycle do
    resource :"itil/change", only: [:cab_change_search]
    resource :"change/change_window" , only: [:create, :update, :index, :show, :destroy, :matching_windows, :map_changes, :overlapping_windows, :impacted_services]
    resource :"api_change_management", only: [:matching_lifecycle_info]
    resource :"change/cab_meeting" , only: [:create, :update, :index, :show, :destroy, :matching_windows, :map_changes,
                                             :overlapping_windows, :save_agenda, :associated_changes, :get_agenda_comment,
                                             :save_agenda_comment, :send_cab_summary, :meeting_summary]
  end

  admin_tasks do # need to be removed after ESM migration
    resource :"change/change", only: [:api_form_fields]
  end

  manage_fields_and_tags do
    resource :"change/change", only: [:api_form_fields]
  end

  # ************** CHANGES **************************
  view_changes do
    resource :"itil/change", only: [:index, :full_paginate, :custom_search, :change_properties, :custom_view_save]
    resource :"itil/change", only: [:show, :list_releases, :list_problems, :list_incidents, :list_projects, :view_tab, :rhs_menu,
                                    :load_analysis, :common_filter_options, :print, :possible_states, :change_summary,
                                    :show_removed_state_changes, :export_activities, :load_freshrelease_modals, :component, :refresh_filter_fields], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change", only: [:index, :filtered_index, :form_fields, :set_view_preference, :fetch_drop_down_values, :api_form_fields, :itil_search, :export, :api_association_fields]
    resource :"change/change", only: [:show, :tabs, :fetch_change_status_values, :activities, :export_activities, :adjacent_items, :get_adjacent_items, :risk_analysis], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/cab_meeting", only: [:show]
    resource :"change/change_window" , only: [:calendar_data, :show]
    resource :"change/change_window" , only: [:matching_windows], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change_note", only: [:index, :show], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/change_note", only: [:create]
    resource :'itil/note', only: [:create]
    resource :"change/asset", only: [:index]
    resource :"change/personalised_columns_view", only: [:show, :save, :save_frozen_columns]
    resource :"change/planning_field", only: [:index]
    resource :"change/change_review", only: [:index]
    resource :"change/ticket", only: [:index], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/problem", only: [:index], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/release", only: [:index], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"api_change_management", only: [:matching_lifecycle_info, :show]
    resource :"change/watcher"
    resource :"change/change_approval", only: [:index]
    resource :"change/change_approval_chain", only: [:index]
    resource :"change/change_approval_group", only: [:index]
    resource :'change/devop', only: [:index, :associated_urls], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :id }
    resource :"change/change_filter_via_devops_association", only: [:index]
  end

  manage_changes do
    resource :"itil/change", only: [:new, :new_change, :create, :pick_changes, :assign_to_agent, :assign, :custom_view_save, :cab_change_search]
    resource :"itil/change", only: [:edit, :update, :close, :quick_assign, :update_review, :delete_review, :link_incident,
                                    :unlink_incident, :link_problem, :unlink_problem, :link_project, :unlink_project, :link_release, :unlink_release,
                                    :load_detach, :attach_ci, :detach_ci, :change_summary, :custom_search, :common_filter_options, :possible_states, :load_freshrelease_modals,
                                    :refresh_impacted_services], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change", only: [:create]
    resource :"change/change", only: [:update, :quick_assign, :refresh_risk_analysis], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change_note", owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"itil/note", owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id  }
    resource :"itil/link_module", only: [ :search_incident, :search_problem, :search_release, :search_project ]
    resource :"itil/planning", owned_by: { scoper: :itil_changes, find_by: :display_id }
  end

  create_changes do
    resource :"itil/change", only: [:new, :create, :new_change, :apply_template, :custom_view_save, :apply_workspace]
    resource :"itil/change", only: [:link_incident, :unlink_incident, :link_problem, :unlink_problem, :link_project, :unlink_project,
                                    :load_detach, :custom_search, :common_filter_options,
                                    :possible_states, :detect_collision, :load_freshrelease_modals], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change", only: [:create, :form_fields, :detect_collision]

    resource :"itil/note", only: [:new, :create, :autocomplete], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"itil/link_module", only: [ :search_incident, :search_problem, :search_project ]
  end

  edit_changes do
    resource :"itil/change", only: [:pick_changes, :assign_to_agent, :assign, :custom_view_save]
    resource :"itil/change", only: [:edit, :update, :close, :quick_assign,
                                    :update_review, :delete_review, :load_detach, :attach_ci, :detach_ci,
                                    :link_incident, :unlink_incident, :link_problem, :unlink_problem, :link_project, :unlink_project, :link_release,
                                    :unlink_release, :custom_search, :common_filter_options, :possible_states, :detect_collision, :load_freshrelease_modals,
                                    :refresh_impacted_services], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change", only: [:quick_action, :update, :quick_assign, :pick_up, :assign_multiple, :detect_collision, :refresh_impacted_services, :refresh_risk_analysis], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change_note", owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"itil/note", owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"itil/link_module", only: [ :search_incident, :search_problem, :search_project, :search_release ]
    resource :"itil/planning", owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/asset", only: [:associate, :detach], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/planning_field", only: [:create, :update, :destroy], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/change_review", only: [:create, :update, :destroy], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/ticket", only: [:associate, :destroy], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/ticket", only: [:api_search]
    resource :"change/problem", only: [:api_search]
    resource :"change/problem", only: [:associate, :destroy], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/change_approval"
    resource :"itil/api_cab", only: [:index, :show]
    resource :"change/release", only: [:update], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
    resource :"change/release", only: [:api_search]
    resource :'change/devop', only: [:associate, :disassociate], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :id }
  end

  move_changes do
    resource :"itil/change", only: [:move_workspace], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"change/change", only: [:move_workspace, :move_ws], owned_by: { scoper: :itil_changes, find_by: :display_id }
  end

  edit_change_approval_groups do
    resource :"change/change_approval_group", only: [:create, :update, :cancel]
    resource :"api_requester_group", only: [:index]
  end

  edit_change_approval_chains do
    resource :"change/change_approval_chain", only: [:update]
  end

  delete_changes do
    resource :"itil/change", only: [:destroy, :restore, :delete_forever, :empty_trash]
    resource :"change/change", only: [:destroy, :restore, :delete_forever, :delete_multiple, :restore_multiple, :empty_trash], owned_by: { scoper: :itil_changes, find_by: :display_id }
  end

  view_changes do
    resource :'change/change_filter', only: [:index, :create, :update, :show, :destroy, :star, :unstar]
  end

  # ************** TIMESHEET **************************

  view_time_entries do
    resource :'change/time_entry', only: [:index, :show, :create, :toggle_timer, :update, :destroy], owned_by: { scoper: :itil_changes, find_by: :display_id, param_name: :change_id }
  end
end

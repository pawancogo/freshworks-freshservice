# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  admin_tasks do # need to be removed after ESM migration
    resource :"release/release", only: [:api_form_fields]
  end

  manage_fields_and_tags do
    resource :"release/release", only: [:api_form_fields]
  end

  view_releases do
    resource :"itil/release", only: [:index]
    resource :"itil/release", only: [:show, :list_changes, :view_tab, :full_paginate, :custom_search, :common_filter_options, :custom_view_save, :release_summary, :refresh_filter_fields], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"itil/note", only: [:create]
    resource :"release/release", only: [:index, :filtered_index, :form_fields, :set_view_preference, :fetch_drop_down_values, :export, :api_form_fields]
    resource :"release/release", only: [:show, :tabs, :activities, :export_activities, :adjacent_items], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release_note", only: [:index, :show], owned_by: { scoper: :releases, find_by: :display_id, param_name: :release_id }
    resource :"release/release_note", only: [:create]
    resource :"release/personalised_columns_view", only: [:show, :save, :save_frozen_columns]
    resource :"release/planning_field", only: [:index]
    resource :"release/asset", only: [:index]
    resource :"release/watcher"
    resource :"release/activity", only: [:index]
    resource :"release/change", only: [:index], owned_by: { scoper: :releases, find_by: :display_id, param_name: :release_id }
    resource :'release/release_filter', only: [:index, :create, :update, :show, :destroy, :star, :unstar]
  end

  manage_releases do
    resource :"itil/release", only: [:new, :create, :new_release]
    resource :"itil/release", only: [:edit, :update, :quick_assign, :pick_releases, :assign_owner_to_release,
                                     :assign_to_agent, :assign, :close, :link_change, :unlink_change, :load_detach,
                                     :attach_ci, :detach_ci, :release_summary, :completed_check, :show_close_form, :custom_search, :common_filter_options, :custom_view_save], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release", only:[:create]
    resource :"release/release", only:[:update, :quick_assign], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release_note"
    resource :"itil/note"
    resource :"itil/link_module", only: [ :search_change ]
    resource :"itil/planning"
  end

  create_releases do
    resource :"itil/release", only: [:new, :create, :new_release, :apply_workspace]
    resource :"itil/release", only: [:link_change, :unlink_change, :load_detach, :custom_search, :common_filter_options, :custom_view_save], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release", only: [:create]

    resource :"itil/note", only: [:new, :create, :autocomplete]
    resource :"itil/link_module", only: [ :search_change ]
  end

  edit_releases do
    resource :"itil/release", only: [:edit, :update, :link_change, :unlink_change, :quick_assign, :pick_releases,
                                     :assign_to_agent, :assign, :close, :load_detach, :custom_search, :common_filter_options, :custom_view_save,
                                     :attach_ci, :detach_ci, :completed_check, :show_close_form, :custom_search, :common_filter_options, :custom_view_save], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release", only: [:pick_up, :assign_multiple]
    resource :"release/release", only: [:update, :quick_action, :quick_assign], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release_note", owned_by: { scoper: :releases, find_by: :display_id, param_name: :release_id }
    resource :"itil/note"
    resource :"itil/link_module", only: [ :search_change ]
    resource :"itil/planning"
    resource :"release/asset", only: [:associate, :detach], owned_by: { scoper: :releases, find_by: :display_id, param_name: :release_id }
    resource :"release/planning_field", only: [:create, :update, :destroy], owned_by: { scoper: :releases, find_by: :display_id, param_name: :release_id }
    resource :"release/change", only: [:api_search]
    resource :"release/change", only: [:associate, :destroy], owned_by: { scoper: :releases, find_by: :display_id, param_name: :release_id }
  end

  move_releases do
    resource :"itil/release", only: [:move_workspace], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release", only: [:move_workspace, :quick_action, :quick_assign], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release", only: [:move_ws]
  end

  delete_releases do
    resource :"itil/release", only: [:destroy, :restore, :delete_forever, :empty_trash]
    resource :"release/release", only: [:delete_multiple, :restore_multiple, :empty_trash]
    resource :"release/release", only: [:destroy, :restore, :delete_forever], owned_by: { scoper: :releases, find_by: :display_id }
  end

  # ************** TIMESHEET **************************

  view_time_entries do
    resource :'release/time_entry', only: [:index, :show, :create, :toggle_timer, :update, :destroy], owned_by: { scoper: :releases, find_by: :display_id, param_name: :release_id }
  end
end

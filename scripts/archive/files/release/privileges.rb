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
    resource :"itil/release", only: [:show, :list_changes, :view_tab, :full_paginate, :custom_search, :common_filter_options, :custom_view_save, :release_summary], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release", only: [:index, :filtered_index, :form_fields, :set_view_preference, :fetch_drop_down_values]
    resource :"release/release", only: [:show], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release_note", :only => [:index, :show]
    resource :"release/release_task", only: [:index, :show]

    resource :"itil/it_task"

    resource :"release/personalised_columns_view", only: [:save,:save_frozen_columns]
  end

  manage_releases do
    resource :"itil/release", only: [:new, :create, :new_release]
    resource :"itil/release", only: [:edit, :update, :quick_assign, :pick_releases, :assign_owner_to_release,
                                     :assign_to_agent, :assign, :close, :link_change, :unlink_change, :load_detach,
                                     :attach_ci, :detach_ci, :release_summary, :completed_check, :show_close_form, :custom_search, :common_filter_options, :custom_view_save], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release", only:[:create]
    resource :"release/release", only:[:update, :quick_assign], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release_note"
    resource :"release/release_task"

    resource :"itil/it_task"
    resource :"itil/note"
    resource :"itil/link_module", only: [ :search_change ]
    resource :"itil/planning"
    resource :sample_data_loader, only: [:load_sample_data]
  end

  create_releases do
    resource :"itil/release", only: [:new, :create, :new_release]
    resource :"itil/release", only: [:link_change, :unlink_change, :load_detach, :custom_search, :common_filter_options, :custom_view_save], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release", only: [:create]
    resource :"release/release_note", only: [:create]
    resource :"release/release_task", only: [:index, :show]

    resource :"itil/note", only: [:new, :create, :autocomplete]
    resource :"itil/link_module", only: [ :search_change ]
    resource :sample_data_loader, only: [:load_sample_data]
  end

  edit_releases do
    resource :"itil/release", only: [:edit, :update, :link_change, :unlink_change, :quick_assign, :pick_releases,
                                     :assign_to_agent, :assign, :close, :load_detach, :custom_search, :common_filter_options, :custom_view_save,
                                     :attach_ci, :detach_ci, :completed_check, :show_close_form, :custom_search, :common_filter_options, :custom_view_save], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release", only: [:update, :quick_assign], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release_note"
    resource :"release/release_task"

    resource :"itil/it_task"
    resource :"itil/note"
    resource :"itil/link_module", only: [ :search_change ]
    resource :"itil/planning"

  end

  delete_releases do
    resource :"itil/release", only: [:destroy, :restore, :delete_forever, :empty_trash]
    resource :"release/release", only: [:destroy, :restore], owned_by: { scoper: :releases, find_by: :display_id }
    resource :"release/release_task", only: [:index, :show]
  end
end
# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  # **************** super admin *******************
  # super_admin
  admin_tasks do
    # ************ need to be removed after ESM migration **************
    resource :ticket_field
    resource :"ticket/ticket_field", :only => [:index, :sources]
    # ************ need to be removed after ESM migration **************
    resource :"ticket/ticket_field_suggester", only: [:toggle, :save, :fetch_fields, :change_field_status, :fetch_accuracy_for_all_confidence_thresholds, :update_confidence_for_field, :toggle_for_ticket]
  end

  # ************** ACCOUNT **************************
  manage_configuration_settings do
    resource :"ticket/ticket_task_field"
  end

  # *************** TICKETS **********************

  helpdesk_actions do
    # by default we should allow all agents  to create ticket.
    resource :"helpdesk/ticket", :only => [:new, :create]
    resource :"catalog/request_item", only: [:index, :show, :purchase_order, :additional_items, :find_availability,
                                             :paginate_searched_items, :search_catalog_items, :fetch_paginated_items,
                                             :fetch_catalog_items]

    #used for api v2
    resource :"ticket/ticket", :only => [:create]
    resource :"ticket/request_item", only: [:create]

    resource :"ticket/related_ticket", only: [:fetch_child_tickets, :fetch_parent_ticket]
    resource :"ticket/bulk_ticket_action", only: [:update_multiple]
  end

  manage_tickets do
    resource :"helpdesk/note", :only => [:index, :agents_autocomplete]
    resource :"helpdesk/reminder"
    resource :"helpdesk/ticket", only: [:index, :user_tickets, :recent_tickets, :old_tickets]
    resource :"helpdesk/ticket", :only => [:show,
                                           :user_ticket, :custom_search , :export_csv,
                                           :latest_ticket_count, :add_requester, :view_ticket,
                                           :get_ca_response_content,:merge_with_this_request,
                                           :print, :latest_note,  :prevnext, :show_scenarios, :custom_search, :configure_export,
                                           :canned_reponse,:full_paginate, :custom_view_save, :filter_options, :status, :get_top_view,
                                           :summary, :apply_template, :ticket_properties],:owned_by => { :scoper => :tickets, find_by: :display_id }
    resource :"helpdesk/ticket", :only => [:component], owned_by: { scoper: :tickets }
    resource :"helpdesk/fd_ticket", only: [:fd_notes, :fd_ticket]
    resource :"catalog/request_item", only: [:ticket_request_items, :fetch_requested_item, :add_additional_items]
    resource :"helpdesk/subscription"
    resource :"mobile/ticket"
    resource :"helpdesk/conversation", :only => [:note, :full_text, :send_and_set_as]
    resource :"helpdesk/collab_ticket"
    resource :"helpdesk/ticket", :only => [:fetch_all_children]

    resource :"itil/ticket", only: [:attach_ci, :replace_ci, :view_tab, :render_activities, :record_notifications, :drop_notifications, :notifications_status, :rhs_menu, :load_freshrelease_modals], :owned_by => { :scoper => :tickets, find_by: :display_id }
    resource :"itil/it_task"
    resource :"itil/ticket_template", :only => [:accessible_templates, :search_templates]

    resource :"search/ticket", only: [:index]

    # Used for API V2
    resource :"ticket/conversation", only: [:create, :index, :ticket_conversations, :fetch_conversations]
    resource :"ticket/ticket", only: [:index ,:filtered_index, :set_view_preference, :fetch_drop_down_values, :export, :filter, :latest_note, :board_view]
    resource :"ticket/ticket", :only => [:show,:search, :requested_items, :export_activities, :activities, :mappings, :load_miniature_ticket_details, :tabs, :acknowledge], :owned_by => { :scoper => :tickets, find_by: :display_id }
    resource :"ticket/note", only: [:create, :ticket_notes]

    resource :"ticket/personalised_columns_view", only: [:show, :save, :save_frozen_columns]
    resource :'ticket/requested_item', only: [:index, :show]
    resource :'ticket/channel/migration/ticket', only: [:create, :update]
    resource :"ticket/ticket_subscription"
    resource :'ticket/ticket', only: [:list_problems, :associated_problem, :link_problem, :unlink_problem, :list_changes, :associated_change, :link_change, :unlink_change, :recent_tickets, :associated_assets, :associate_assets, :replace_asset, :agent_groups, :api_form_fields, :adjacent_tickets, :drop_notifications, :record_notifications, :notifications_status]
    resource :"ticket/ticket_filter", only: [:index, :create, :update, :show, :destroy, :star, :unstar]
    resource :'ticket/problem', only: [:index]
    resource :'ticket/change', only: [:index]
    resource :'ticket/purchase_order', only: [:index]

    resource :"ticket/task"

    resource :"search/v2/mobile/merge_ticket", :only => [:index]
    resource :"search/v2/ticket", :only => [:index]

    resource :"ticket/ticket_status", :only => [:index]
    #  Remove after ESM migration
    resource :"ticket/ticket_field_suggester", only: [:toggle_for_ticket]
    #  Remove after ESM migration

    resource :"ticket/search/ticket", only: [:index]
    resource :"ticket/search/tickets_global_search", only: [:index]

  end

  reply_ticket do
    resource :"helpdesk/ticket", :only => [:reply_to_conv, :clear_draft, :save_draft], owned_by: { :scoper => :tickets, find_by: :display_id }
    resource :"helpdesk/conversation", :only => [:reply, :send_and_set_as], owned_by: { :scoper => :tickets, find_by: :display_id, param_name: :ticket_id }
    # In bulk actions you can reply even if you do not have edit_ticket_properties
    resource :"helpdesk/ticket", :only => [:update_multiple_tickets]
    resource :"helpdesk/bulk_ticket_action"
    # Used for API
    resource :"helpdesk/note", :only => [:create]

    # Used for API V2

    # In bulk actions you can reply even if you do not have edit_ticket_properties
    resource :"ticket/note", :only => [:reply]
    resource :"ticket/conversation", :only => [:reply, :get_reply_draft, :save_reply_draft, :clear_reply_draft, :reply_template]

    resource :"ticket/bulk_ticket_action", only: [:update_multiple]
    resource :'ticket/ticket', only: [:list_reply_emails]
  end

  forward_ticket do
    resource :"helpdesk/ticket", :only => [:forward_conv], owned_by: { :scoper => :tickets, find_by: :display_id }
    resource :"helpdesk/conversation", :only => [:forward], owned_by: { :scoper => :tickets, find_by: :display_id, param_name: :ticket_id }

    # Used for API V2
    resource :"ticket/conversation", :only => [:forward, :note_forward_template, :forward_template]

    resource :'ticket/ticket', only: [:list_reply_emails]
  end

  merge_or_split_ticket do
    resource :"helpdesk/merge_ticket"
    resource :"helpdesk/ticket", :only => [:split_the_ticket]

    # Used for API V2
    resource :"ticket/ticket", only: [:split_ticket]

    resource :"ticket/merge_ticket", only: [:merge, :complete_merge]
  end

  edit_ticket_properties do
    resource :"helpdesk/ticket", :only => [:edit, :update, :update_ticket_properties, :assign_to_agent, :assign, :close,
                                           :change_due_by, :quick_assign, :quick_action,
                                           :execute_scenario],:owned_by => { :scoper => :tickets, find_by: :display_id }
    resource :"helpdesk/ticket", only: [:pick_tickets,:update_multiple_tickets,:close_multiple,:spam, :unspam]
    resource :"helpdesk/bulk_ticket_action"

    resource :"itil/related_ticket" # it is used for child ticket creation
    resource :"itil/ticket", only: [:load_detach, :link_problem, :unlink_problem, :list_problems, :list_changes, :link_change,
                                    :unlink_change, :list_projects, :link_project, :unlink_project], :owned_by => { :scoper => :tickets, find_by: :display_id }

    resource :"catalog/request_item", only: [:update_stage, :detach_requested_item, :update_requested_item]

    # Used for API V2
    resource :"ticket/conversation", only: [:create]
    resource :"ticket/ticket", :only => [:update, :assign, :quick_assign, :quick_action, :spam_multiple, :unspam_multiple, :close_multiple, :spam, :unspam, :close], :owned_by => { :scoper => :tickets, find_by: :display_id }

    resource :"ticket/ticket", only: [:execute_scenario, :detach_asset]
    resource :"ticket/related_ticket", only: [:remove_minor_ticket, :remove_major_ticket, :associate_child_tickets, :suggest_child_tickets]
    resource :"ticket/ticket", only: [:assign_multiple, :pick_up], :owned_by => { :scoper => :tickets, find_by: :display_id }
    resource :'ticket/problem', only: [:update]
    resource :'ticket/change', only: [:update]
    resource :"ticket/bulk_ticket_action", only: [:update_multiple]
    resource :'ticket/ticket', only: [:api_form_fields]
    resource :'ticket/requested_item', only: [:update, :update_stage, :create, :edit, :destroy]
  end

  manage_ticket_templates do
    resource :"itil/ticket_template"
  end

  edit_conversation do
    resource :"helpdesk/note", :only => [:destroy, :restore]

    # Used for API V2
    resource :"ticket/conversation", only: [:destroy]
  end

  edit_note do
    resource :"helpdesk/note", :only => [:edit, :update], :owned_by => { :scoper => :notes, check_owns_object: true }

    # Used for API V2
    resource :"ticket/conversation", only: [:update], :owned_by => { :scoper => :notes, check_owns_object: true }
  end

  view_time_entries do
    resource :"helpdesk/time_sheet", :only => [:index, :new, :create, :toggle_timer , :show]

    # Used for API V2
    resource :"ticket/time_entry", :only => [:index, :create, :time_entries, :show, :toggle_timer]
  end

  edit_time_entries do
    resource :"helpdesk/time_sheet", :only => [:edit, :update, :destroy], :owned_by =>
      { :scoper => :time_sheets, check_owns_object: true }

    # Used for API V2
    resource :"ticket/time_entry", :only => [:update, :destroy], :owned_by =>
      { :scoper => :time_sheets, check_owns_object: true }
  end

  # have added empty trash, empty spam under delete ticket.. so that it makes sense.
  delete_ticket do
    resource :"helpdesk/ticket", :only => [:destroy, :restore, :delete_forever, :empty_trash, :empty_spam]

    # Used for API V2
    resource :"ticket/ticket", :only => [:restore, :destroy, :delete_multiple, :restore_multiple], :owned_by => { :scoper => :tickets, find_by: :display_id }
    resource :'ticket/ticket', only: [:delete_forever, :empty_trash]
  end

  # ************** SOLUTIONS **************************

  view_solutions do
    resource :"helpdesk/ticket", :only => [:get_solution_detail]
  end

  # ************** ITIL PRIVILEGES **************************
  csat_response_view do
    resource :"ticket/ticket", only: [:csat_response], owned_by: { scoper: :tickets, find_by: :display_id }
  end


  manage_fields_and_tags do
    resource :ticket_field, visible_to: [:business_agent]
    resource :"ticket/ticket_field", :only => [:index, :sources], visible_to: [:business_agent]
  end
end

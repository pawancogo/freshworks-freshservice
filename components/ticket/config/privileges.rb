# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  # **************** super admin *******************
  # super_admin
  admin_tasks do
    resource :ticket_field # need to be removed after ESM migration
    resource :"ticket/ticket_field", only: [:index, :sources] # need to be removed after ESM migration
    resource :"ticket/ticket_field_suggester", only: [:toggle, :save, :fetch_fields, :change_field_status, :fetch_accuracy_for_all_confidence_thresholds, :update_confidence_for_field, :toggle_for_ticket]
  end

  # ************** ACCOUNT **************************
  manage_configuration_settings do
    resource :"ticket/ticket_task_field"
  end

  # *************** TICKETS **********************

  helpdesk_actions do
    # by default we should allow all agents  to create ticket.
    resource :"helpdesk/ticket", only: [:new, :create, :apply_workspace], visible_to: [:business_agent]
    resource :"catalog/request_item", only: [:index, :show, :purchase_order, :additional_items, :find_availability,
                                             :paginate_searched_items, :search_catalog_items, :fetch_paginated_items,
                                             :fetch_catalog_items], visible_to: [:business_agent]

    #used for api v2
    resource :"ticket/ticket", :only => [:create], visible_to: [:business_agent]
    resource :"ticket/request_item", only: [:create, :index, :show, :categories, :additional_items, :availability, :children, :applicable_workspaces], visible_to: [:business_agent]

    resource :"ticket/related_ticket", only: [:fetch_child_tickets, :fetch_parent_ticket], visible_to: [:business_agent]
    resource :"ticket/bulk_ticket_action", only: [:update_multiple], visible_to: [:business_agent]
  end

  manage_tickets do
    resource :"helpdesk/note", :only => [:index, :agents_autocomplete], visible_to: [:business_agent]
    resource :"helpdesk/reminder", visible_to: [:business_agent]
    resource :"helpdesk/ticket", only: [:index, :user_tickets, :recent_tickets, :old_tickets], visible_to: [:business_agent]
    resource :"helpdesk/ticket", :only => [:show,
                                           :user_ticket, :custom_search , :export_csv,
                                           :latest_ticket_count, :add_requester, :view_ticket,
                                           :get_ca_response_content,:merge_with_this_request,
                                           :print, :latest_note,  :prevnext, :show_scenarios, :custom_search, :configure_export,
                                           :canned_reponse,:full_paginate, :custom_view_save, :filter_options, :status, :get_top_view,
                                           :summary, :apply_template, :ticket_properties],:owned_by => { :scoper => :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :"helpdesk/ticket", :only => [:component], owned_by: { scoper: :tickets }, visible_to: [:business_agent]
    resource :"helpdesk/fd_ticket", only: [:fd_notes, :fd_ticket], visible_to: [:business_agent]
    resource :"catalog/request_item", only: [:ticket_request_items, :fetch_requested_item, :add_additional_items], visible_to: [:business_agent]
    resource :"helpdesk/subscription", visible_to: [:business_agent]
    resource :"mobile/ticket", visible_to: [:business_agent]
    resource :"helpdesk/conversation", :only => [:note, :full_text, :send_and_set_as], visible_to: [:business_agent]
    resource :"helpdesk/collab_ticket", visible_to: [:business_agent]
    resource :"helpdesk/ticket", :only => [:fetch_all_children], visible_to: [:business_agent]
    resource :"itil/ticket", only: [:attach_ci, :replace_ci, :view_tab, :render_activities, :record_notifications, :drop_notifications, :notifications_status, :rhs_menu, :load_freshrelease_modals], :owned_by => { :scoper => :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :"itil/ticket_template", :only => [:accessible_templates, :search_templates], visible_to: [:business_agent]
    resource :"search/ticket", only: [:index], visible_to: [:business_agent]

    # Used for API V2
    resource :"ticket/conversation", only: [:create, :create_collab_note, :index, :ticket_conversations, :fetch_conversations], visible_to: [:business_agent]
    resource :"ticket/ticket", only: [:index ,:filtered_index, :set_view_preference, :fetch_drop_down_values, :export, :filter, :latest_note, :board_view, :fetch_all_ws_status], visible_to: [:business_agent]
    resource :"ticket/ticket", only: [:show, :search, :requested_items, :export_activities, :activities, :mappings, :load_miniature_ticket_details, :tabs, :acknowledge, :child_tickets_count, :attachment_list, :eval_sr_business_rule], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :"ticket/sharer", only: [:index], visible_to: [:business_agent]
    resource :"ticket/outgoing_email_failure", only: [:index], visible_to: [:business_agent]
    resource :"ticket/note", only: [:create, :ticket_notes], visible_to: [:business_agent]
    resource :"ticket/communication", only: [:create_communication_note], visible_to: [:business_agent]
    resource :"ticket/personalised_columns_view", only: [:show, :save, :save_frozen_columns], visible_to: [:business_agent]
    resource :'ticket/requested_item', only: [:index, :show, :custom_attachment_fields], visible_to: [:business_agent]
    resource :'ticket/channel/migration/ticket', only: [:create, :update], visible_to: [:business_agent]
    resource :"ticket/ticket_subscription", visible_to: [:business_agent]
    resource :'ticket/ticket', only: [:list_problems, :associated_problem, :link_problem, :unlink_problem, :list_changes, :associated_change, :link_change, :unlink_change, :recent_tickets, :associated_assets, :replace_asset, :agent_groups, :api_form_fields, :adjacent_tickets, :drop_notifications, :record_notifications, :impacted_services, :api_association_fields, :score], visible_to: [:business_agent]
    resource :"ticket/ticket_filter", only: [:index, :create, :update, :show, :destroy, :star, :unstar], visible_to: [:business_agent]
    resource :'ticket/problem', only: [:index], visible_to: [:business_agent]
    resource :'ticket/change', only: [:index], visible_to: [:business_agent]
    resource :'ticket/purchase_order', only: [:index], visible_to: [:business_agent]
    resource :'ticket/journey_request', only: [:index], visible_to: [:business_agent]


    resource :"search/v2/mobile/merge_ticket", :only => [:index], visible_to: [:business_agent]
    resource :"search/v2/ticket", :only => [:index], visible_to: [:business_agent]

    resource :"ticket/ticket_status", :only => [:index], visible_to: [:business_agent]
    #  Remove after ESM migration
    resource :"ticket/ticket_field_suggester", only: [:toggle_for_ticket], visible_to: [:business_agent]
    #  Remove after ESM migration
    resource :"ticket/search/ticket", only: [:index], visible_to: [:business_agent]
    resource :"ticket/search/tickets_global_search", only: [:index], visible_to: [:business_agent]
    resource :'ticket/template', only: [:index, :show], visible_to: [:business_agent]
    resource :"ticket/freddy_ticket", only: [:solution_articles, :generate_article_summary, :generate_ticket_summary, :resolved_similar_tickets_summary, :generate_resolution_notes, :generate_copilot_report], visible_to: [:business_agent]

    resource :"ticket/post_incident_report", only: [:show, :export], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
    resource :"post_incident_report/personalised_columns_view", only: [:show, :save, :save_frozen_columns]
    resource :"ticket/post_incident_report", only: [:index, :set_view_preference]
    resource :"ticket/suggest/initiating_change", only: [:index, :preview]
    resource :"post_incident_report/template", only: [:all_templates]
    resource :"ticket/ticket_approval_chain", only: [:index], visible_to: [:business_agent]
    resource :"ticket/ticket_approval_group", only: [:index], visible_to: [:business_agent]
    resource :"ticket/suggest_agent", only: [:suggest], visible_to: [:business_agent]
    resource :"configs", only: [:show], visible_to: [:business_agent]
  end

  edit_ticket_approval_groups do
    resource :"ticket/ticket_approval_group", only: [:create, :update, :cancel], visible_to: [:business_agent]
    resource :"api_requester_group", only: [:index], visible_to: [:business_agent]
    resource :"ticket/pir_approval_group", only: [:create, :update, :cancel, :index], visible_to: [:business_agent]
  end

  edit_ticket_approval_chains do
    resource :"ticket/ticket_approval_chain", only: [:update, :cancel], visible_to: [:business_agent]
    resource :"ticket/pir_approval_chain", only: [:update, :index], visible_to: [:business_agent]
    resource :"ticket/pir_approvals", only: [ :update, :cancel, :index], visible_to: [:business_agent]
  end

  ticket_field_suggester do
    resource :'ticket/ticket', only: [:field_suggestion], visible_to: [:business_agent]
  end

  ticket_summary_generator do
    resource :"ticket/freddy_ticket", only: [:generate_ticket_summary], visible_to: [:business_agent]
  end

  reply_suggester do
    resource :"ticket/freddy_ticket", only: [:solution_articles], visible_to: [:business_agent]
  end

  reply_ticket do
    resource :"helpdesk/ticket", :only => [:reply_to_conv, :clear_draft, :save_draft], owned_by: { :scoper => :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :"helpdesk/conversation", :only => [:reply, :send_and_set_as], owned_by: { :scoper => :tickets, find_by: :display_id, param_name: :ticket_id }, visible_to: [:business_agent]
    # In bulk actions you can reply even if you do not have edit_ticket_properties
    resource :"helpdesk/ticket", :only => [:update_multiple_tickets], visible_to: [:business_agent]
    resource :"helpdesk/bulk_ticket_action", visible_to: [:business_agent]
    # Used for API
    resource :"helpdesk/note", :only => [:create], visible_to: [:business_agent]

    # Used for API V2

    # In bulk actions you can reply even if you do not have edit_ticket_properties
    resource :"ticket/note", :only => [:reply], visible_to: [:business_agent]
    resource :"ticket/conversation", only: [:reply, :get_reply_draft, :save_reply_draft, :clear_reply_draft, :reply_template, :reply_ai_options, :private_note_reply, :reply_document], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]

    resource :"ticket/bulk_ticket_action", only: [:update_multiple], visible_to: [:business_agent]
    resource :'ticket/ticket', only: [:list_reply_emails], visible_to: [:business_agent]
    resource :'ticket/requested_item', only: [:template_properties, :fetch_draft_document, :generate_document, :document_preview, :fetch_update_preview], visible_to: [:business_agent]
  end

  forward_ticket do
    resource :"helpdesk/ticket", :only => [:forward_conv], owned_by: { :scoper => :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :"helpdesk/conversation", :only => [:forward], owned_by: { :scoper => :tickets, find_by: :display_id, param_name: :ticket_id }, visible_to: [:business_agent]

    # Used for API V2
    resource :"ticket/conversation", only: [:forward, :note_forward_template, :forward_template, :private_note_forward], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]

    resource :'ticket/ticket', only: [:list_reply_emails], visible_to: [:business_agent]
  end

  merge_or_split_ticket do
    resource :"helpdesk/merge_ticket", visible_to: [:business_agent]
    resource :"helpdesk/ticket", :only => [:split_the_ticket], visible_to: [:business_agent]

    # Used for API V2
    resource :"ticket/ticket", only: [:split_ticket], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]

    resource :"ticket/merge_ticket", only: [:merge, :complete_merge], visible_to: [:business_agent]
  end

  edit_ticket_properties do
    resource :"helpdesk/ticket", :only => [:edit, :update, :update_ticket_properties, :assign_to_agent, :assign, :close,
                                           :change_due_by, :quick_assign, :quick_action,
                                           :execute_scenario], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :"helpdesk/ticket", only: [:pick_tickets,:update_multiple_tickets,:close_multiple,:spam, :unspam], visible_to: [:business_agent]
    resource :"helpdesk/bulk_ticket_action", visible_to: [:business_agent]

    resource :"itil/related_ticket", only: [:create, :show_child_overlay, :create_child_ticket, :child_service_request,
                                            :search_tickets, :remove_major_ticket, :remove_minor_ticket,
                                            :copy_parent_data, :create_child_tkt_attachments, :associate_ticket, :apply_workspace],
                                     owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :"itil/ticket", only: [:load_detach, :link_problem, :unlink_problem, :list_problems, :list_changes, :link_change,
                                    :unlink_change, :list_projects, :link_project, :unlink_project], :owned_by => { :scoper => :tickets, find_by: :display_id }, visible_to: [:business_agent]

    resource :"catalog/request_item", only: [:update_stage, :detach_requested_item, :update_requested_item], visible_to: [:business_agent]

    # Used for API V2
    resource :"ticket/conversation", only: [:create], visible_to: [:business_agent]
    resource :"ticket/ticket", only: [:update, :properties, :detected_language, :user_preferences, :associate_assets, :detach_asset, :associate_impacted_services, :assign, :quick_assign, :quick_action, :spam_multiple, :unspam_multiple, :close_multiple, :spam, :unspam, :close], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :"ticket/sharer", only: [:create, :destroy, :email_notification, :auto_suggest], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }, visible_to: [:business_agent]
    resource :"ticket/ticket", only: [:execute_scenario, :field_suggestion, :unarchive], visible_to: [:business_agent]
    resource :"ticket/related_ticket", only: [:remove_minor_ticket, :remove_major_ticket, :associate_child_tickets, :suggest_child_tickets, :associate_parent_ticket, :suggest_parent_tickets], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :"ticket/ticket", only: [:assign_multiple, :pick_up, :intelligent_assign_multiple], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :'ticket/problem', only: [:update], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }, visible_to: [:business_agent]
    resource :'ticket/change', only: [:update, :associate], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }, visible_to: [:business_agent]
    resource :"ticket/bulk_ticket_action", only: [:update_multiple], visible_to: [:business_agent]
    resource :'ticket/ticket', only: [:api_form_fields, :api_association_fields], visible_to: [:business_agent]
    resource :'ticket/requested_item', only: [:update, :update_stage, :create, :edit, :destroy, :template_properties, :fetch_draft_document, :generate_document, :document_preview, :fetch_update_preview, :active_requested_document,  :active_requested_documents, :document_fulfillment_settings], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }, visible_to: [:business_agent]
    resource :"e_signature/signature_request", only: [:create, :remind], visible_to: [:business_agent]
    resource :"document_generator/requested_document", only: [:show, :update, :signature_requests, :cancel], visible_to: [:business_agent]
    resource :closure_rule, only: [:index], visible_to: [:business_agent]
    resource :"ticket/outgoing_email_failure", only: [:dismiss], visible_to: [:business_agent]
  end

  move_tickets do
    resource :"helpdesk/ticket", only: [:move_workspace], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :"ticket/ticket", only: [:move_workspace, :move_ws], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]
  end

  generate_view_docs do
    resource :'ticket/requested_item', only: [:template_properties, :fetch_draft_document, :generate_document, :document_preview, :fetch_update_preview, :active_requested_document,  :active_requested_documents], visible_to: [:business_agent]
    resource :"e_signature/signature_request", only: [:create, :remind], visible_to: [:business_agent]
  end

  generate_view_restricted_docs do
    resource :'ticket/requested_item', only: [:template_properties, :fetch_draft_document, :generate_document, :document_preview, :fetch_update_preview, :active_requested_document,  :active_requested_documents], visible_to: [:business_agent]
    resource :"e_signature/signature_request", only: [:create, :remind], visible_to: [:business_agent]
  end

  manage_ticket_templates do
    resource :"itil/ticket_template", visible_to: [:business_agent]
  end

  edit_conversation do
    resource :"helpdesk/note", only: [:destroy, :restore], owned_by: { scoper: :notes, check_owns_object: true }, visible_to: [:business_agent]

    # Used for API V2
    resource :"ticket/conversation", only: [:destroy, :restore], owned_by: { scoper: :notes, check_owns_object: true }, visible_to: [:business_agent]
  end

  edit_note do
    resource :"helpdesk/note", :only => [:edit, :update], :owned_by => { :scoper => :notes, check_owns_object: true }, visible_to: [:business_agent]

    # Used for API V2
    resource :"ticket/conversation", only: [:update], :owned_by => { :scoper => :notes, check_owns_object: true }, visible_to: [:business_agent]
  end

  view_time_entries do
    resource :"helpdesk/time_sheet", only: [:index, :new, :create, :toggle_timer , :show, :edit, :update, :destroy], owned_by:
      { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }, visible_to: [:business_agent]

    # Used for API V2
    resource :"ticket/time_entry", only: [:index, :create, :time_entries, :show, :toggle_timer, :update, :destroy, :meta], owned_by:
      { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }, visible_to: [:business_agent]
  end

  # have added empty trash, empty spam under delete ticket.. so that it makes sense.
  delete_ticket do
    resource :"helpdesk/ticket", :only => [:destroy, :restore, :delete_forever, :empty_trash, :empty_spam], visible_to: [:business_agent]

    # Used for API V2
    resource :"ticket/ticket", :only => [:restore, :destroy, :delete_multiple, :restore_multiple], :owned_by => { :scoper => :tickets, find_by: :display_id }, visible_to: [:business_agent]
    resource :'ticket/ticket', only: [:delete_forever, :empty_trash], visible_to: [:business_agent]
  end

  notify_oncall_responders do
    resource :'ticket/oncall_responder', only: [:create], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
  end

  # *************** Major Incident **********************
  mi_promote do
    resource :"ticket/ticket", only: [:promote_to_mi], owned_by: { scoper: :tickets, find_by: :display_id }
  end

  mi_demote do
    resource :"ticket/ticket", only: [:demote_mi], owned_by: { scoper: :tickets, find_by: :display_id }
  end

  # *************** Post Incident Report **********************
  create_post_incident_report do
    resource :"ticket/post_incident_report", only: [:create, :update, :templates, :generate_summary, :freddy_report_state], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
    resource :"ticket/pir_sharer", only: [:index, :create, :destroy, :all], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
    resource :"post_incident_report/template", only: [:show, :index]
  end

  manage_post_incident_report do
    resource :"ticket/post_incident_report", only: [:destroy], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
    resource :"ticket/post_incident_report", only: [:reviewers], owned_by: { scoper: :tickets, find_by: :display_id, param_name: :ticket_id }
  end

  manage_pir_templates do
    resource :"post_incident_report/template", only: [:index, :create, :update, :show, :download_sample_file, :mark_as_primary, :export, :destroy, :fetch_transformed_content]
    resource :"configs", only: [:update]
  end

  # ************** SOLUTIONS **************************

  view_solutions do
    resource :"helpdesk/ticket", :only => [:get_solution_detail], visible_to: [:business_agent]
  end

  # ************** ITIL PRIVILEGES **************************
  csat_response_view do
    resource :"ticket/ticket", only: [:csat_response], owned_by: { scoper: :tickets, find_by: :display_id }, visible_to: [:business_agent]
  end

  manage_fields_and_tags do
    resource :ticket_field, visible_to: [:business_agent]
    resource :"ticket/ticket_field", only: [:index, :sources], visible_to: [:business_agent]
  end
end

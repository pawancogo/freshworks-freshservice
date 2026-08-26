Authority::Authorization::PrivilegeList.build do

  manage_account do
    resource :'trial_subscription', only: [:create, :cancel]
  end

  helpdesk_actions do
    resource :servicebot
    resource :"announcement", only: [:index, :show, :mark_as_read, :fetch_unread_announcements], visible_to: [:business_agent]
    resource :"employee_onboarding/request", only: [:index, :create, :show, :tickets, :form]
    resource :"api_integrations/application_widget", only: [:widget, :list_apps], visible_to: [:business_agent]
    resource :"api_integrations/api_freshbook", visible_to: [:business_agent]
    resource :"api_integrations/jira", visible_to: [:business_agent]
    resource :'helpdesk/api_activity', only: [:index], visible_to: [:business_agent]
    resource :'helpdesk/api_leaderboard', only: [:agents, :groups, :group_agents], visible_to: [:business_agent]
    resource :'helpdesk/api_quest', only: [:index], visible_to: [:business_agent]
    resource :'profile', only: [:api_key]
    resource :'ember/bootstrap', visible_to: [:business_agent]
    resource :'ember/rt', only: [:index], visible_to: [:business_agent] # its a ember/rts as rails converting resource to singular
    resource :'react/bootstrap', visible_to: [:business_agent]
    resource :'vue/bootstrap', visible_to: [:business_agent]
    resource :"api_contact_field", only: [:meta], visible_to: [:business_agent]
    resource :"api_agent", only: [:set_theme_preference, :toggle_holiday_theme, :update_availability_mode, :running_timer], visible_to: [:business_agent]
    resource :"mobile_todo", visible_to: [:business_agent]
    resource :"approval_delegation", visible_to: [:business_agent]
    resource :"user_delegation", visible_to: [:business_agent]
    resource :"user_pilot_analytic", only: [:attributes], visible_to: [:business_agent]
  end

  manage_tickets do
    resource :"announcement", only: [:index, :show, :mark_as_read, :fetch_unread_announcements], visible_to: [:business_agent]
    resource :"field_finder/ticket", only: [:fetch_choices]
    resource :'freddy_suggestion', only: [:fetch_freddy_suggestions, :suggestion_feedback]
    resource :'freddy_suggestion', only: [:fetch_similar_ticket_suggestions, :fetch_similar_ticket_details], visible_to: [:business_agent]
    resource :'board/board', only: [:index, :create, :update, :show, :destroy, :configure_column], visible_to: [:business_agent]
    resource :'canned_response', only: [:show], owned_by: { scoper: :canned_responses, find_by: :id }, visible_to: [:business_agent]
    resource :'canned_response', only: [:index, :search], visible_to: [:business_agent]
    resource :'ca_folder', only: [:index, :show, :canned_responses, :autocomplete], visible_to: [:business_agent]
    resource :"itil/approval", only: [:index, :query_approval], visible_to: [:business_agent]
    resource :"collaboration_config", only: [:index], visible_to: [:business_agent]
    resource :"api_agent", only: [:entity_per_page], visible_to: [:business_agent]
    resource :servicebot, only: [:channel_user, :filter_users], visible_to: [:business_agent]
    resource :"servicebot/slack", only: [:workspaces], visible_to: [:business_agent]
    resource :email_template, only: [:show], visible_to: [:business_agent]
  end

  edit_ticket_properties do
    resource :"scenario_automation", only: [:index], visible_to: [:business_agent]
    resource :'api_search/solution', only: [:index, :show], visible_to: [:business_agent]
    resource :"itil/approval", visible_to: [:business_agent]
  end

  view_changes do
    resource :email_template, only: [:show]
  end

  view_journeys do
    resource :email_template, only: [:show]
    resource :"admin/workspace", only: [:index]
  end

  view_solutions do
    resource :"admin/workspace", only: [:index]
  end

  admin_tasks do
    resource :portal, only: [:index, :show, :workspaces, :create, :update, :destroy, :clone]
    resource :freddy_config
    resource :"audit_log", only: [ :fetch, :export, :sub_level, :workflow_log ] # need to be removed after ESM migration
    resource :"employee_onboarding/actor", except: [:new, :edit, :show]
    resource :"employee_onboarding/base", only: [:about, :toggle, :initiator_groups, :catalog_items, :approvals, :catalog_item_fields]
    resource :"employee_onboarding/kit", except: [:new, :edit]
    resource :"field_finder/contact", only: [:fetch_choices]
    resource :"portal_version"
    resource :"language", only: [:index]
    resource :"admin/workspace", only: [:index, :create, :update, :show, :meta, :remove_section, :agents, :agent_groups, :convert_to_restricted, :convert_to_non_restricted, :organize_workspace, :adjacent_workspaces, :portal_template_preference, :approval_reminder, :approval_cancel]
    resource :"api_ola_policy", only: [:index, :show, :create, :update, :destroy, :reorder, :filter_component_source_data, :load_meta_data_for_ola]
    resource :"collaboration_config", only: [:update]
    resource :archive_admin, only: [:show, :update]
    resource :"business_calendar_policy", only: [:index, :show, :create, :update, :destroy, :reorder, :filter_component_source_data]
    resource :"business_calendar", only: [:index, :show, :create, :update, :destroy, :all_calendars]
    resource :"sharepoint_connector"
    resource :"workspace_import", only: [:import_status, :map_fields, :enqueue_job, :sample_csv]
    resource :"location_import", only: [:import_status, :map_fields, :enqueue_job, :sample_csv]
    resource :"contact_import", only: [:import_status, :map_fields, :enqueue_job, :sample_csv]
    resource :"admin/freddy_copilot_usage", only: [:index, :assign]
    resource :"admin/agent_search", only: [:index]
    resource :"admin/data_usage", only: [:show]
  end

  view_workspace do
    resource :"admin/workspace", only: [:index, :show, :adjacent_workspaces, :export, :configure_export]
    resource :workspace_form_field, only: [:index]
  end

  manage_workspace do
    resource :"admin/workspace", only: [:index, :create, :update, :show, :meta, :convert_to_restricted, :convert_to_non_restricted, :destroy, :approval_reminder, :approval_cancel], visible_to: [:business_agent]
    resource :"admin/workspace", only: [:remove_section, :organize_workspace, :update_notifications_preference]
    resource :"data_migration", only: [:trigger_migration, :migration_status, :index, :validate, :filter_condition, :fetch_filter_redis_key, :filter_module_fields], account_level_access: true
    resource :data_migration_mapping, only: [:index, :create, :update, :show, :destroy], account_level_access: true
    resource :workspace_form_field
    resource :workspace_view
    resource :"workspace_import", only: [:import_status, :map_fields, :enqueue_job, :sample_csv]
  end

  view_change_risk_level do
    resource :"admin/workspace", only: [:risk_threshold]
  end

  edit_change_risk_level do
    resource :"admin/workspace", only: [:update_risk_threshold]
  end

  manage_contacts do
    resource :"contact_import", only: [:import_status, :map_fields, :enqueue_job, :sample_csv]
  end

  view_change_risk_survey do
    resource :'change/risk_survey', only: [:index, :show]
  end

  view_department do
    resource :department_field, only: [:index]
  end

  manage_department do
    resource :"departments_import", only: [:import_status, :map_fields, :enqueue_job, :sample_csv]
  end

  manage_agents do
    resource :"api_agent", only: [:convert_to_requester], account_level_access: true, visible_to: [:business_agent]
    resource :"api_contact", only: [:convert_to_agent], account_level_access: true, visible_to: [:business_agent]
    resource :"itil/api_cab", only: [:index, :show, :destroy, :create, :update]
    resource :"custom_dashboard", only: [:create, :clone, :destroy], visible_to: [:business_agent]
    resource :"api_agents_bulk_action", only: [:bulk_update]
  end

  view_agents do
    resource :"admin/workspace", only: [:agents, :agent_groups], visible_to: [:business_agent]
    resource :"api_contact", only: [:es_search], visible_to: [:business_agent]
  end

  manage_locations do
    resource :"location_import", only: [:import_status, :map_fields, :enqueue_job, :sample_csv]
  end

  edit_service_catalog do
    resource :"language", only: [:index]
    resource :"catalog/api_item", only: [:index,:show], visible_to: [:business_agent]
    resource :"catalog/api_category", only: [:index], visible_to: [:business_agent]
    resource :"admin/document_template", only: [:index, :show, :create, :update, :destroy, :extract_placeholders, :download_sample_file, :e_sign_consumption, :fetch_usage_widget]
  end

  manage_email_settings do
    resource :"api_email_config", only: [:index], visible_to: [:business_agent]
    resource :'admin/dkim_config', only: [:index, :create, :show, :verify, :destroy], visible_to: [:business_agent]
  end

  helpdesk_actions do
    resource :"admin/workspace", only: [:meta, :agent_groups, :agents], visible_to: [:business_agent]
    resource :"custom_dashboard", only: [
      :show, :update, :index, :more_info,
      :widgets_data, :widget_data_preview, :fetch_filter_data], visible_to: [:business_agent]
  end
  freddy_co_pilot do
    resource :"language", only: [:detect, :translate], visible_to: [:business_agent]
  end
  freddy_insights do
    resource :analytic_report, only: [:platform_token], visible_to: [:business_agent]
  end
  ai_freddy_insights do
    resource :analytic_report, only: [:platform_token], visible_to: [:business_agent]
  end
  reply_ticket do
    resource :"api_email_config", only: [:index], visible_to: [:business_agent]
  end

  forward_ticket do
    resource :"api_email_config", only: [:index], visible_to: [:business_agent]
  end

  manage_ci do
    resource :"admin/workspace", only: [:agents, :agent_groups]
    resource :sample_data_loader, only: [:load_sample_data]
  end

  manage_audit_logs do
    resource :"audit_log", only: [ :fetch, :export, :sub_level, :workflow_log ]
  end

  manage_fields_and_tags do
    resource :"form_field", only: [:create]
  end

  manage_business_calendars_and_sla_policies do
    resource :"api_sla_policy", only: [:index], visible_to: [:business_agent]
    resource :"business_calendar", only: [:index, :show, :create, :update, :destroy, :all_calendars], visible_to: [:business_agent]
    resource :"business_calendar_policy", only: [:index, :show, :create, :update, :destroy, :reorder, :filter_component_source_data], visible_to: [:business_agent]
    resource :"api_ola_policy", only: [:index, :show, :create, :update, :destroy, :reorder, :filter_component_source_data, :load_meta_data_for_ola], visible_to: [:business_agent]
  end

  manage_status_page_configs do
    resource :"admin/freshid", only: [:authentications, :org_admins]
  end
end

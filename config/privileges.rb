require_relative "itil_privileges"
require_relative 'api_privileges' if $infra["API_LAYER"]

Authority::Authorization::PrivilegeList.build do

  # *************** TICKETS **********************

  helpdesk_actions do
    resource :"api_user", only: [:index, :profile_image_no_blank, :workspaces, :workspace_banner, :user_banner, :requested_documents, :nudges, :star_workspace, :unstar_workspace, :entities], visible_to: [:business_agent]
    resource :"banner", :only => [:index], visible_to: [:business_agent]
    resource :"helpdesk/dashboard", only: [:index, :activity_list, :custom_dashboard_activities, :latest_activities, :latest_summary], visible_to: [:business_agent]
    resource :"helpdesk/quest", visible_to: [:business_agent]
    resource :"helpdesk/leaderboard", visible_to: [:business_agent]
    resource :user, only: [:delete_avatar, :me, :my_info, :user_placeholders], visible_to: [:business_agent]
    resource :"helpdesk/authorization", visible_to: [:business_agent]
    resource :"search/autocomplete", :only => [:companies, :tags], visible_to: [:business_agent]
    resource :"search/v2/autocomplete", only: [:tags, :agents_and_requesters, :agents_and_agent_groups, :catalog_item_categories, :catalog_items], visible_to: [:business_agent]
    resource :"helpdesk/tag_use", visible_to: [:business_agent]
    resource :"helpdesk/autocomplete", visible_to: [:business_agent]
    resource :"mobile/notification", visible_to: [:business_agent]
    resource :"mobile/setting", visible_to: [:business_agent]
    resource :"api_group", only: [ :autocomplete, :all_groups, :agents_with_details, :notify_msteam_association, :workspace_groups ], visible_to: [:business_agent]
    resource :"api_requester_group", only: [ :autocomplete ], visible_to: [:business_agent]
    resource :"itil/department", :only => [:autocomplete, :user_departments], visible_to: [:business_agent]
    resource :"itil/requester", :only => [:add_requester, :create, :autocomplete, :agent_autocomplete], visible_to: [:business_agent]
    resource :"itil/announcement", :only => [:show, :index, :create_comment, :start_monitoring, :stop_monitoring,
                              :update_comment, :delete_comment], :owned_by => { :scoper => :itil_announcements, check_owns_object: true }, visible_to: [:business_agent]
    resource :"admin/home", only: [:settings], visible_to: [:business_agent]
    resource :"workspaces/admin/home", only: [:settings], visible_to: [:business_agent]
    resource :"mobile/todo", visible_to: [:business_agent]
    resource :"channel/phone/setting", :only => [:ticket_call_assoc], visible_to: [:business_agent] # this will be called as part of ticket create
    resource :"itil/calendar", visible_to: [:business_agent]
    resource :"attachment", only: [:show, :preview_attachment], visible_to: [:business_agent]
    resource :"attachments/itil_attachment", only: [:show], visible_to: [:business_agent]
    # is this being used?
    resource :"health_check", visible_to: [:business_agent]
    resource :"integrations/yammer", visible_to: [:business_agent]
    resource :"integrations/jira_issue", visible_to: [:business_agent]
    resource :"integrations/quickbook", visible_to: [:business_agent]
    resource :"integrations/slack_v2", :only => [:add_slack_agent], visible_to: [:business_agent]
    resource :"integrations/integrated_resource", visible_to: [:business_agent]
    resource :"integrations/oauth_util", visible_to: [:business_agent]
    resource :"integrations/salesforce", visible_to: [:business_agent]
    resource :"integrations/user_credential", visible_to: [:business_agent]
    resource :"integrations/cti/customer_detail", visible_to: [:business_agent]
    resource :"integrations/cti/screen_pop", visible_to: [:business_agent]
    resource :"integrations/data_pipe", visible_to: [:business_agent]
    resource :agent, only: [:toggle_availability, :list] , visible_to: [:business_agent]
    resource :"api_agent", only: [:preferences]
    resource :agent, only: [:toggle_shortcuts, :toggle_dew_migration_banner], owned_by: { scoper: :agents }, visible_to: [:business_agent]
    resource :"search/home", :only => [:index, :suggest], visible_to: [:business_agent]
    resource :"search/v2/mobile/suggest", :only => [:index], visible_to: [:business_agent]
    resource :"search/v2/suggest", visible_to: [:business_agent]
    resource :"admin/data_export" , :only => [:download], visible_to: [:business_agent]
    resource :"notification/product_notification", :only => [:index], visible_to: [:business_agent]
    resource :"helpdesk/common", :only => [:group_agents], visible_to: [:business_agent]
    resource :"marketplace_app", :only => [:index], visible_to: [:business_agent]
    resource :"integrations/sugarcrm", :only => [:renew_session_id, :check_session_id], visible_to: [:business_agent]
    # for dashboards rails views
    resource :"helpdesk/custom_dashboard", only: [:show, :edit, :announcement], visible_to: [:business_agent]
    # for multi_account_msp
    resource :msp_dashboard, only: [:index, :accounts, :summary], visible_to: [:business_agent]
    resource :"admin/getting_started", visible_to: [:business_agent]
    resource :"catalog/api_item", only: [:search], visible_to: [:business_agent]
    resource :user, only: [:business_rules_user_details, :evaluate_br_conditions], visible_to: [:business_agent]
    resource :"integrations/sugarcrm", :only => [:renew_session_id, :check_session_id], visible_to: [:business_agent]
    resource :"itil/api_approval", only: [:approval_list, :approval_content], visible_to: [:business_agent]
    # ember - index
    resource :"ember", visible_to: [:business_agent]
    # react - index
    resource :react, only: [:index], visible_to: [:business_agent]
    # vue - index
    resource :vue, only: [:index], visible_to: [:business_agent]
    resource :sample_data_loader, only: [:load_sample_data], visible_to: [:business_agent]
    resource :"api_contact", only: [:timeline], visible_to: [:business_agent]
    resource :metric, only: [:post_metrics], visible_to: [:business_agent]
    resource :time_tracking_config, only: [:index]
  end

  manage_tickets do
    resource :"approvals", visible_to: [:business_agent]
    resource :"itil/approval", :only => [:index], visible_to: [:business_agent]
    resource :"channel/phone/setting", :only => [:play_recording], visible_to: [:business_agent] #it will be used in ticket show page.,
    resource :"mobile/automation", visible_to: [:business_agent]
    resource :"integrations/pivotal_tracker", visible_to: [:business_agent]
    resource :"itil/link_module", only: [:search_problem, :search_change, :search_project], visible_to: [:business_agent]
    resource :"helpdesk/canned_response", visible_to: [:business_agent]
    resource :"helpdesk/ca_folder", visible_to: [:business_agent]
    resource :"search/v2/spotlight", only: [:tickets, :ticket_filters, :archived_tickets, :workspaces, :locations, :tasks], visible_to: [:business_agent]
    resource :"search/v2/autocomplete", only: [:requesters, :agents, :users_and_agent_groups, :workspaces], visible_to: [:business_agent]
    resource :"helpdesk/survey", visible_to: [:business_agent]
    resource :"helpdesk/canned_responses/folder", :only => [:index, :show], visible_to: [:business_agent]
    resource :"helpdesk/canned_responses/response", visible_to: [:business_agent]
    # Used for API V2,
    resource :"itil/api_approval", only: [:index], visible_to: [:business_agent]
    resource :"channel/collaboration", only: [:aggregated_list, :oauth, :create_collaboration, :get_group_parents, :get_groups, :create_group, :add_bot_to_group_parent, :view_conversations, :conversation_summary, :create_meeting, :get_meetings, :remove_meeting, :remove_thread], visible_to: [:business_agent]
    resource :sample_data_loader, only: [:load_sample_data], visible_to: [:business_agent]
  end

  view_workspace do
    resource :"search/v2/spotlight", only: [:workspaces]
    resource :"search/v2/autocomplete", only: [:workspaces]
    resource :"workspace_view", only: [:save, :show]
    resource :"workspace_filter", only: [:index, :create, :update, :show, :destroy, :star, :unstar]
  end

  view_locations do
    resource :"search/v2/spotlight", only: [:locations]
  end

  view_entities do
    resource :"search/v2/autocomplete", only: [:entities], visible_to: [:business_agent]
  end

  reply_ticket do
    # Used for API V2
    resource :"survey", :only => [:show_survey_checkbox], visible_to: [:business_agent]
    resource :"search/solution", :only => [:related_solutions, :search_solutions], visible_to: [:business_agent]
    resource :"search/v2/solution", :only => [:related_solutions, :search_solutions, :solution_article_modal, :related_solutions_list], visible_to: [:business_agent]
  end

  edit_ticket_properties do
    resource :"itil/approval", visible_to: [:business_agent]
    resource :"itil/api_approval", visible_to: [:business_agent]
    resource :"helpdesk/scenario_automation", visible_to: [:business_agent]
  end

  move_tickets do
    resource :"tickets/tickets/move_workspace", visible_to: [:business_agent]
  end

  manage_ticket_tasks do
    resource :"ticket/ticket_task_field", visible_to: [:business_agent]
    resource :"itil/it_task", visible_to: [:business_agent]
  end

  # ************** SOLUTIONS **************************

  view_solutions do
    resource :"solution/category", :only => [:index, :show], visible_to: [:business_agent]
    resource :"solution/folder", :only => [:show], visible_to: [:business_agent]
    resource :"solution/article", :only => [:show], visible_to: [:business_agent]
    resource :"search/home", :only => [:solutions], visible_to: [:business_agent]
    resource :"search/solution", :only => [:index], visible_to: [:business_agent]
    resource :"search/v2/spotlight", :only => [:solutions], visible_to: [:business_agent]
  end

  publish_solution do
    resource :"solution/article", :only => [:create, :update], visible_to: [:business_agent]
    resource :solutions_uploaded_image, :only => [:create, :create_file], visible_to: [:business_agent]
    resource :"search/v2/autocomplete", :only => [:requesters, :agents], visible_to: [:business_agent]
    resource :sample_data_loader, only: [:load_sample_data], visible_to: [:business_agent]
  end

  delete_solution do
    resource :"solution/article", :only => [:destroy], :owned_by =>
                                  { :scoper => :solution_articles, check_owns_object: true }, visible_to: [:business_agent]
  end

  manage_solutions do
    resource :"solution/category", :only => [:create, :update, :destroy], visible_to: [:business_agent]
    resource :"solution/folder", :only => [:create, :update, :destroy], visible_to: [:business_agent]
    resource :"search/v2/autocomplete", :only => [:requesters, :agents], visible_to: [:business_agent]
    resource :sample_data_loader, only: [:load_sample_data], visible_to: [:business_agent]
  end

  # ************** CONTACTS **************************

  view_contacts do
    resource :contact, :only => [:index, :show, :hover_card, :hover_card_in_new_tab, :configure_export, :export_csv], visible_to: [:business_agent]
    resource :user, :only => [:index, :show], visible_to: [:business_agent]
    resource :"api_user", only: [:reporting_manager, :show], visible_to: [:business_agent]
    resource :"ocs/user", only: [:export_requesters]
    # Used by V2 API
    resource :"api_contact", only: [:index, :show, :get_tab_count, :es_search, :configure_export, :export, :get_ids, :get_user_by_ids], visible_to: [:business_agent]
    # resource :"api_agent", :only => [:show]
    resource :"search/v2/spotlight", :only => [:requesters], visible_to: [:business_agent]
    resource :"search/v2/autocomplete", :only => [:requesters], visible_to: [:business_agent]
    resource :"api_contact_field", only: [:index]
  end

  # add_or_edit_contact
  manage_contacts do
    resource :contact, :only => [:new, :create, :autocomplete, :quick_contact_with_company,
               :create_contact, :update_contact, :update_description_and_tags, :contact_email, :edit, :update, :verify_email]
    resource :"search/autocomplete", :only => [:companies]
    resource :activation, only: [:send_invite], visible_to: [:business_agent], account_level_access: true
    resource :customers_import
    resource :contact_import
    resource :contact_merge
    resource :user_email
    # is this the correct place to put this ?
    resource :user, :only => [:new, :create, :edit, :update]
    # Used by V2 API
    resource :"api_contact", only: [:create, :update, :unblock_multiple, :invite_multiple, :restore_multiple, :move_workspace, :toggle_opt_out_of_analytics, :verify_email]
    resource :"api_contact", only: [:merge], visible_to: [:business_agent]
    resource :user, only: [:disable_banner], visible_to: [:business_agent]
    resource :"api_freshid", :only => [:user_info]
    resource :api_contact_field
  end

  delete_contact do
    resource :contact, :only => [:destroy, :restore, :unblock]
    # is this the correct place to put this ?
    resource :user, only: [:destroy, :block]
    # Used by V2 API
    resource :"api_contact", :only => [:destroy, :restore, :forget, :delete_multiple]
  end

  assume_contact_identity do
    resource :user, :only => [:assume_identity]
  end

  # ************** REPORTS **************************

	view_reports do
      resource :report
      resource :"reports/agent_glance_report"
      resource :"reports/agents_analysis"
      resource :"reports/agents_comparison"
      resource :"reports/gamification_report"
      resource :"reports/group_glance_report"
      resource :"reports/groups_analysis"
      resource :"reports/groups_comparison"
      resource :"reports/helpdesk_glance_report"
      resource :"reports/helpdesk_load_analysis"
      resource :"reports/helpdesk_performance_analysis"
      resource :"reports/helpdesk_report"
      resource :"reports/survey_report"
   	resource :"reports/timesheet_report"
    resource :"reports/report_filter"
  end

  # ************** JOURNEY REQUESTS **************************

  view_journey_requests do
    resource :"search/v2/spotlight", only: [:journey_requests]
    resource :"search/v2/autocomplete", only: [:requesters, :agents, :journey_configs, :journey_requests, :journey_request_activities], visible_to: [:business_agent]
  end

  edit_journey_requests do
    resource :"journey_requests", only: [:update], visible_to: [:business_agent]
  end

  cancel_journey_requests do
    resource :"journey_requests", only: [:cancel], visible_to: [:business_agent]
  end

  delete_journey_requests do
    resource :"journey_requests", only: [:destroy], visible_to: [:business_agent]
  end

  # ************** ADMIN **************************

  view_admin do
    resource :"admin/home", visible_to: [:business_agent]
    resource :"workspaces/admin/home", visible_to: [:business_agent]
    resource :'admin/getting_started'
  end

  # ************** Operational Admin ***************

  view_agents do
    resource :agent, only:  [:show, :index, :fields], visible_to: [:business_agent]
    resource :agent, only:  [:toggle_opt_out_of_analytics], account_level_access: true, visible_to: [:business_agent]
    resource :"admin/contact_field", visible_to: [:business_agent]
    resource :"api_agent", only: [:show, :analytics_reports], account_level_access: true, visible_to: [:business_agent]
    resource :"api_agent", only: [:index], visible_to: [:business_agent]
    resource :"api_freshid", only:  [:user_info], visible_to: [:business_agent]
    resource :"search/v2/autocomplete", only:  [:requesters, :agents], visible_to: [:business_agent]
    resource :group, only: [:index, :show, :edit, :fetch_groups], visible_to: [:business_agent]
    resource :"api_group", only:  [:index, :show, :agents], visible_to: [:business_agent]
    resource :"api_agent", only: [:get_user_roles_with_scope_of_workspace, :get_list_of_elevated_and_blocked_permission, :achievement_details], visible_to: [:business_agent]
    resource :"api_role", only: [:index, :agents], visible_to: [:business_agent]
    resource :"admin/role", only: [:get_users_list], visible_to: [:business_agent]
  end

  manage_agents do
    resource :agent, only: [:new, :create, :edit, :update, :clone, :delete_avatar,
                               :restore, :convert_to_user, :reset_password, :convert_to_contact,
                               :create_multiple_items, :export_csv, :reactivate, :update_scoreboard_level], visible_to: [:business_agent]
    resource :agent, only: [:toggle_accessibility], owned_by: { scoper: :agents }, visible_to: [:business_agent]
    resource :agents_import, visible_to: [:business_agent], account_level_access: true
    resource :"ocs/user", only: [:bulk_update, :export_agents]
    resource :activation, only: [:send_invite], visible_to: [:business_agent], account_level_access: true
    resource :contact, only: [:make_agent, :make_occasional_agent], visible_to: [:business_agent]

    # Used by V2 API
    resource :"api_agent", only: [:map_workspace_groups_and_roles, :map_workspace, :map_workspace_roles, :map_workspace_groups, :unmap_workspace, :update_agent_departments, :map_groups_and_roles_workspace_bulk_update, :create_bulk_agents_in_workspace], visible_to: [:business_agent]
    resource :"api_agent", only: [:create, :update, :reactivate], account_level_access: true, visible_to: [:business_agent]
    resource :group, only: [:new, :create, :update], visible_to: [:business_agent]
    resource :"api_group", only: [:create, :update, :restricted_group_approval_remainder, :restricted_group_approval_cancel], visible_to: [:business_agent]
    resource :freshworks_support, only: [:create, :update, :show, :destroy], visible_to: [:business_agent]
  end

  delete_agent do
    resource :agent, only: [:destroy, :forget],  account_level_access: true, visible_to: [:business_agent]
    resource :"api_agent", only: [:destroy, :forget], account_level_access: true, visible_to: [:business_agent]
    resource :group, only: [:destroy], visible_to: [:business_agent]
    resource :"api_group", only: [:destroy], visible_to: [:business_agent]
  end

  view_roles do
    resource :"api_role", only: [:index, :show], visible_to: [:business_agent]
    resource :"admin/role", only: [:index, :show, :get_users_list], visible_to: [:business_agent]
  end

  manage_roles do
    resource :"admin/role", account_level_access: true, only: %i(new create edit update clone), visible_to: [:business_agent]
    resource :"api_role", account_level_access: true, only: [:create, :update, :destroy, :clone], visible_to: [:business_agent]
  end

  export_agents do
    resource :agent, only: [:export_csv], visible_to: [:business_agent]
  end

  assume_agent_identity do
    resource :api_agent, only: [:assumable_agents], visible_to: [:business_agent]
    resource :user, only: [:assume_identity], visible_to: [:business_agent]
  end

  similar_incident_suggester do
    resource :freddy_suggestion, only: [:fetch_freddy_suggestions], visible_to: [:business_agent]
  end

  manage_canned_responses do
    resource :"helpdesk/canned_responses/folder", visible_to: [:business_agent]
    resource :"helpdesk/canned_responses/response", visible_to: [:business_agent]
  end

  manage_dispatch_rules do
    resource :"admin/va_rule", visible_to: [:business_agent]
    resource :"admin/observer_rule", visible_to: [:business_agent]
  end

  manage_supervisor_rules do
    resource :"admin/supervisor_rule", visible_to: [:business_agent]
    resource :"search/v2/autocomplete", :only => [:requesters, :agents], visible_to: [:business_agent]
  end

  manage_email_settings do
    resource :"admin/email_config", visible_to: [:business_agent]
    resource :"admin/email_commands_setting", visible_to: [:business_agent]
    resource :"admin/account_additional_setting", only: [:update, :assign_bcc_email,
                                                         :update_font, :demo_email,
                                                         :save_account_info], visible_to: [:business_agent]
    resource :"api_email_config", :only => [:index, :show], visible_to: [:business_agent]
  end

  manage_email_settings do
    resource :"admin/email_notification", visible_to: [:business_agent]
    resource :"admin/dynamic_notification_template", visible_to: [:business_agent]
    resource :"itil/email_notification", visible_to: [:business_agent]
  end

  # **************** super admin *******************
  # super_admin
  admin_tasks do
    # ************ need to be removed after ESM migration **************
    # ************ need to be removed after ESM migration **************
    resource :"admin/business_calendar"
    resource :"admin/survey"
    resource :group
    resource :"admin/gamification"
    resource :"admin/quest"
    resource :"admin/layout", :only => [:audit_logs, :ticket_field_suggester] # remove audit_logs alone after ESM
    resource :"helpdesk/tag"
    resource :"api_group", :only => [:create, :update, :destroy, :index, :show, :agents, :restricted_group_approval_remainder, :restricted_group_approval_cancel]
    resource :"api_requester_group" , :only => [:create, :update, :destroy, :index, :show, :requesters, :add_requesters , :remove_requesters]
    resource :sandbox, only: [:index, :create, :sync, :resync, :destroy, :resync, :resolve_conflict]
    # ************ need to be removed after ESM migration **************
    resource :"contact", :only => [:change_password, :update_password]
    resource :"admin/contact_field"
    resource :"user_field_group"
    resource :"agent", only: [:fields]
    resource :"admin/department_field"
    resource :"admin/portal"
    resource :"admin/helpdesk_rebranding"
    resource :"admin/security"
    resource :"admin/home"
    resource :"admin/catalog/item"
    resource :"admin/catalog/category"
    resource :"workspaces/admin/home"
    resource :"admin/widget_config"
    resource :"integrations/application"
    resource :"integrations/fresh_plug"
    resource :"integrations/installed_application"
    resource :"integrations/google_account"
    resource :"integrations/remote_configuration"
    resource :account, only: [:update, :edit, :delete_logo, :delete_favicon, :manage_languages, :module_name_customization, :update_languages, :change_url, :remove_banner, :portal_preference, :update_portal_preference, :restore_default, :change_sub_domain_url, :change_account_name]
    resource :"admin/template"
    resource :"admin/page"
    resource :"support/preview"
    resource :"api_webhook", :only => [:create, :destroy]
    resource :"helpdesk/dashboard",:only => [:agent_status]
    resource :"integrations/slack_v2", :only => [:oauth, :new, :install, :edit, :update]
    resource :"integrations/service_bot/slack", only: [:oauth, :edit, :update, :callback]
    resource :"integrations/zoom", only: [:oauth, :install, :uninstall]
    resource :"integrations/cti_admin"
    resource :"integrations/marketplace/quickbooks_sso", :only => [:landing]
    resource :"admin/integrations/freshplug"
    resource :"admin/marketplace/extension"
    resource :"admin/marketplace/installed_extension"
    resource :"integrations/marketplace_app"
    resource :"admin/layout", :only => [:ticket_field_suggester]
    resource :"helpdesk/tag"
    resource :activation
    # Used by API V2
    resource :"api_contact_field", :only => [:index]
    resource :"agent_field", only: [:index]
    resource :"settings/helpdesk", :only => [:index]
    resource :"api_role", :only => [:index, :show, :create, :update, :destroy, :clone, :agents]
    resource :"department_field", only: [:index]
    resource :"catalog/api_item", only: [:index, :show]
    resource :"catalog/api_category", only: [:index, :create, :update, :show, :destroy]
    resource :"admin/account_additional_setting", only: [:save_account_info]
    resource :custom_translation
    resource :"pom/purchase_order_field", only: [:update, :index]
    resource :"admin/adhoc_task", only: [:seed_back_to_work_data, :destroy_back_to_work_data]
    resource :"predictive_intelligence", only: [:fetch_freddy_config, :change_suggestion_status]
    resource :fcm, only: [:validate_domain, :create_cname, :validate_cname, :get_certificate_status]
    resource :"api_freshid", :only => [:save_agent_detail]
    resource :'admin/freshplug_deprecation_configuration', only: [:create]
    resource :'admin/aws_native_app_deprecation_configurations', only: [:create]
    resource :'workload/setting', only: [:show, :update]
    resource :agent, only: [:toggle_work_schedule_banner]
    resource :"asset/asset_type_field", only: [:index]
    resource :'api_integrations/marketplace_app_helper', only: [:seed_data, :notify_via_email, :account_info]
    resource :time_tracking_config
  end

  manage_account do
    resource :account, :only => [:show, :cancel, :cancel_popup, :remove_scheduled_subscription]
    resource :account_configuration
    resource :"admin/data_export"
    resource :subscription # plans and billing
    resource :"admin/zen_import"
    resource :"admin/account_additional_setting", only: [:toggle_analytics]
    # new item day passes && getting started
    resource :"admin/day_pass"
    resource :"agent", :only => [:api_key]
    resource :'getting_started/account_onboarding'
  end

  manage_all_projects do
    resource :"admin/project_management/collaboration"
  end

  manage_schedules do
    resource :"search/v2/autocomplete", :only => [:requesters, :agents]
  end

  client_manager do
  end

  # Used to fetch group members workload
  manage_group_members_workload do
    resource :'itil/requester', only: [:suggest_members, :filter_by_groups]
    resource :'api_group', only: [:index]
  end

  # Used to fetch project members workload
  manage_project_members_workload do
    resource :'itil/requester', only: [:suggest_members, :filter_by_projects]
  end

  manage_business_calendars_and_sla_policies do
    resource :"admin/business_calendar", visible_to: [:business_agent]
  end

  manage_audit_logs do
    resource :"admin/layout", :only => [:audit_logs]
  end

  manage_customer_satisfaction_surveys do
    resource :"admin/survey", visible_to: [:business_agent]
  end

  configure_gamification do
    resource :"admin/gamification", visible_to: [:business_agent]
    resource :"admin/quest", visible_to: [:business_agent]
  end

  manage_sandbox do
    resource :sandbox, only: [:index, :create, :sync, :resync, :destroy, :resync, :resolve_conflict]
  end

  manage_fields_and_tags do
    resource :"helpdesk/tag", visible_to: [:business_agent]
  end

  manage_scenario_automation_rules do
    resource :"helpdesk/scenario_automation", visible_to: [:business_agent]
  end

  ai_writing_assistant do
    resource :"gen_ai", only: [:rts_message, :expand_text, :rephrase_text, :tone_enhancer], visible_to: [:business_agent]
  end

  view_all_onboarding_requests do
    resource :"search/v2/autocomplete", only: [:requesters, :agents], visible_to: [:business_agent]
  end

  view_all_offboarding_requests do
    resource :"search/v2/autocomplete", only: [:requesters, :agents], visible_to: [:business_agent]
  end

  edit_service_catalog do
    resource :"ext_lookup_field", only: [:process_http_request], visible_to: [:business_agent]
  end

  # ************** STATUS PAGE **************************
  manage_status_page_configs do
    resource :"search/v2/autocomplete", only: [:requesters]
  end
end

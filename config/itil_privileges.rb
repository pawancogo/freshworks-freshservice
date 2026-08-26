Authority::Authorization::PrivilegeList.build do

  # ************** TICKET **************************

  manage_tickets do
    resource :"fullpage", visible_to: [:business_agent]

    resource :"integrations/office_calendar", :only => [:schedule_meeting, :meeting_timings, :fetch_meeting], visible_to: [:business_agent]

    resource :"freshrelease/setting", :only => [:quick_close, :project_memberships, :get_user_id, :fetch_project, :fetch_issue_priorities, :unlink_fr_project, :fetch_linked_fr_projects, :link_fr_project, :create_issue, :link_issue, :unlink_issue, :linked_issues, :fetch_issue_types, :suggest_assignees, :suggest_reporters, :process_models, :fetch_issue, :suggest_projects, :filter_projects, :suggest_all_issues, :list_project_templates, :filter_projects, :project_placeholders, :project_task_placeholders], visible_to: [:business_agent]
    resource :"freshrelease/ticket", only: [:link, :unlink, :associated_items], visible_to: [:business_agent]
    resource :"freshrelease/search", :only => [:tickets], visible_to: [:business_agent]
    resource :"project", only: [:get_project], visible_to: [:business_agent]
    resource :"itil/requester", only: [:members], visible_to: [:business_agent]
    resource :'workload/user', only: [:assignment_metrics]
    resource :'workload/workload', only: [:allocations]
    # FS-193329: ticket-details panel needs to fetch the requester's reporting manager
    # via GET /api/_/users/:id (Ember::UsersController#show); allow agents who can
    # work tickets to resolve that name without requiring the admin-only
    # view_contacts privilege. The same resource remains mapped under view_contacts
    # below; check_privilege's authentication and customer/non-agent guards still
    # apply, so requester/portal sessions continue to be denied.
    resource :"ember/user", only: [:show], visible_to: [:business_agent]
  end

  edit_ticket_properties do
    resource :"freshrelease/ticket", only: [:unlink, :bulk_link], visible_to: [:business_agent]
  end

  view_contacts do
    resource :"itil/requester", :only => [:index, :show, :hover_card, :configure_export, :export_csv, :contact_email], visible_to: [:business_agent]
    resource :"ember/user", :only => [:show], visible_to: [:business_agent]
    resource :"search/requester", :only => [:index], visible_to: [:business_agent]
    resource :"itil/requester_group", :only => [:index, :fetch_groups], visible_to: [:business_agent]
    resource :"api_requester_group" , :only => [:index], visible_to: [:business_agent]
    resource :"search/v2/autocomplete", only: [:requesters, :agents], visible_to: [:business_agent]
    resource :"api_contact_field", only: [:index]
  end

  export_contacts do
    resource :"itil/requester", only: [:configure_export, :export_csv], visible_to: [:business_agent]
  end

  manage_contacts do
    resource :"itil/requester", only: [:new, :create, :autocomplete, :edit, :update, :create_contact, :update_contact, :update_description_and_tags]
    resource :"itil/google_users_import"
    resource :"itil/requester_group", :only => [:new, :create, :edit, :update, :show_members]
    resource :"api_requester_group" , :only => [:create, :update, :requesters, :add_requesters , :remove_requesters]
    resource :"search/autocomplete", :only => [:requesters, :itil_requesters]
    resource :"search/v2/autocomplete", :only => [:requesters, :itil_requesters]
    resource :customers_import, visible_to: [:business_agent]
    resource :'itil/google_user_getting_started', visible_to: [:business_agent]
    resource :"itil/requester", only: [:verify_email, :contact_email], visible_to: [:business_agent]
  end

  delete_contact do
    resource :"itil/requester", only: [:destroy, :restore, :unblock, :forget]
    resource :"itil/requester_group", :only => [:destroy]
    resource :"api_requester_group" , :only => [:destroy]
  end

  # ************** ACCOUNT **************************

  manage_account do
    resource :"itil/subscription"
    resource :"itil/account_setting", only: [:enable_msp_plugin, :disable_msp_plugin, :show_msp_details, :mode_switch_details]
    resource :"freshrelease/setting", only: [:filter_issues, :quick_close, :project_memberships, :get_user_id, :link_account, :signup_account, :unlink_account, :add_projects, :remove_projects, :retrieve_projects, :add_agents, :remove_agents, :retrieve_agents, :fetch_project, :fetch_projects, :notifications, :suggest_projects, :suggest_all_issues, :filter_projects, :list_project_templates, :project_placeholders, :project_task_placeholders]
  end

  manage_configuration_settings do
    resource :"search/autocomplete", :only => [:itil_requesters]
    resource :"search/v2/autocomplete", :only => [:itil_requesters]
    resource :"itil/problem_task_field"
    resource :"itil/change_task_field"
    resource :"itil/release_task_field"
  end

  manage_agents do
    resource :"itil/requester", only: [:make_agent, :make_occasional_agent, :toggle_opt_out_of_analytics], visible_to: [:business_agent]
  end

  view_agents do
    resource :"search/autocomplete", only:  [:itil_requesters], visible_to: [:business_agent]
    resource :"search/v2/autocomplete", only:  [:itil_requesters, :requesters, :agents], visible_to: [:business_agent]
    resource :agent, only:  [:assigned_to_count, :unresolved_filter], visible_to: [:business_agent]
    resource :"search/v2/spotlight", only:  [:agents], visible_to: [:business_agent]
  end

 view_department do
    resource :"itil/department", only: [:show, :index, :department_users], visible_to: [:business_agent]
    resource :"department", only: [:index, :show, :search, :department_head, :es_search, :get_department_by_ids], visible_to: [:business_agent]
    resource :"search/v2/spotlight", :only => [:departments], visible_to: [:business_agent]
  end

  manage_department do
    resource :"itil/department", only: [:new, :create, :edit, :update, :add_department, :detach_user, :add_member, :export_csv]
    resource :"department", only: [:create, :update, :configure_export, :export]
    resource :"search/v2/autocomplete", only: [:requesters, :agents]
    resource :"itil/departments_import"
  end

  delete_department do
    resource :"itil/department", :only => [:destroy]
    resource :"department", :only => [:destroy]
  end

  manage_ticket_templates do
    resource :"admin/form_template", visible_to: [:business_agent]
  end

  manage_change_templates do
    resource :"admin/form_template"
    resource :"itil/change_template"
    resource :'itil/api_change_template', only: [:index, :search, :show]
  end

  manage_change_lifecycle do
    resource :"admin/change_management"
    resource :"api_change_management", :only => [:index, :show, :create_draft, :update_draft, :status_list, :toggle_state,
                                                 :publish_draft, :pending_changes, :used_status_list, :draft_and_publish, :get_fields_data,
                                                 :matching_lifecycle, :update_properties]
    resource :"search/v2/spotlight", :only => [:change_list_for_window]
    resource :"itil/change", only: [:cab_change_search]
    resource :"search/v2/autocomplete", only: [:users_and_groups]
  end

  schedule_tickets do
    resource :"itil/schedule", visible_to: [:business_agent]
    resource :"admin/schedule", visible_to: [:business_agent]
    resource :"search/v2/autocomplete", :only => [:requesters, :agents], visible_to: [:business_agent]
  end

  manage_closure_rules do
    resource :closure_rule, visible_to: [:business_agent]
    resource :"admin/layout", :only => [:closure_rules], visible_to: [:business_agent]
  end

  csat_response_view do
    resource :"helpdesk/csat_response", only: [:show], visible_to: [:business_agent]
    resource :"itil/csat_response", only: [:index, :show], visible_to: [:business_agent]
  end

  privilege_5 do
  end

  privilege_6 do
  end

  privilege_7 do
  end

 privilege_8 do
  end

  privilege_9 do
  end

 privilege_10 do
  end

  admin_tasks do
    # ************ need to be removed after ESM migration **************
    resource :"itil/field_template"
    resource :"itil/problem_field"
    resource :"itil/change_field"
    resource :"itil/release_field"
    resource :"itil/form_field"
    resource :"admin/priority_matrix"
    resource :"admin/sandbox"
    resource :"api_sandbox", only: [:index, :create, :diff, :system_diff, :sync, :resync, :regenerate_diff, :status, :destroy, :sync_logs, :sync_diff, :validate_sync, :resolve_conflict]
    resource :"survey"
    resource :"itil/credential", only:[:index, :create, :show, :update, :destroy, :authenticate_token, :oauth_callback, :check_oauth_response, :search, :list]
    # ************ need to be removed after ESM migration **************
    resource :"admin/team_huddle"
    resource :"admin/employee_onboarding"
    resource :"admin/employee_offboarding"
    resource :"admin/onboarding_template"
    resource :"admin/catalog/category"
    resource :"admin/catalog/item"
    resource :"catalog/category"
    resource :"catalog/item"
    resource :"lookup_field"
    resource :"itil/multiple_portal"
    resource :"itil/requester", :only => [:change_password, :update_password]
    resource :"itil/cab"
    resource :"integrations/pagerduty"
    resource :"integrations/freshbook"
    resource :"integrations/workflow_max", :only => [:new, :install, :edit, :update]
    resource :"integrations/office_calendar", :only => [:new, :install, :edit, :update]
    resource :"integrations/google_calendar", :only => [:edit, :update]
    resource :"channel/phone/setting", :only => [:link_account, :signup_account, :get_fc_account, :redirect_to_fc, :add_member, :remove_member]
    resource :"freshrelease/setting", only: [:filter_issues, :quick_close, :project_memberships, :get_user_id, :suggest_issues, :suggest_reporters, :suggest_assignees, :linked_issues, :fetch_issue_priorities, :unlink_fr_project, :fetch_linked_fr_projects, :link_fr_project, :create_fr_project, :slack_channels, :link_account, :signup_account, :fetch_projects, :add_users, :unlink_account, :add_or_remove_projects, :fetch_issue_types, :create_issue, :fetch_issues, :process_models, :suggest_users, :fetch_issue, :notifications, :suggest_projects, :filter_projects, :suggest_all_issues, :list_project_templates, :project_placeholders, :project_task_placeholders]
    resource :"freshrelease/ticket", :only => [:link, :unlink]
    resource :"freshrelease/problem", :only => [:link, :unlink]
    resource :"freshrelease/change", :only => [:link, :unlink]
    resource :"freshrelease/asset", :only => [:link, :unlink]
    resource :"freshrelease/user", :only => [:modules]
    resource :"freshrelease/search", :only => [:tickets, :problems, :changes, :config_items]
    resource :"channel/chat/setting", :only => [:create, :destroy, :config_data, :update, :signup, :signup_status]
    resource :"integrations/asset_label_designer", :only => [:create, :create_file]
    resource :"integrations/msteam", :only => [:new, :install, :edit, :update, :oauth, :callback]
    resource :"integrations/okta_account"
    resource :"integrations/azure_ad_account"
    resource :"integrations/gsuite_account"
    resource :"feature", only: [:filter]
    resource :"channel/freshdesk/setting", only: [:link_fd_account, :unlink_fd_account, :link_account, :field_mapping]
    resource :feature_recommendation, only: [:most_recommended, :recommended_features, :not_interested]
    resource :"search/v2/autocomplete", :only => [:requesters, :agents, :pm_requesters]
    resource :"itil/orchestration_server", only:[:create, :update, :destroy, :regenerate_token]
  end

  edit_service_catalog do
    resource :"catalog/category", only: [:new, :index, :update, :edit, :create, :items, :reorder, :move_categories, :parent_path, :move_category_status, :view_categories, :children, :child_categories_reorder, :view_child_categories], visible_to: [:business_agent]
    resource :"catalog/item", only: [:clone, :new, :index, :update, :create,
      :locations, :show, :edit, :fetch_catalog_items, :fetch_paginated_items,
      :search_additionals, :fetch_products, :fetch_asset_types, :fetch_product_types,
      :validate_catalog_item_name, :reorder_additional_items, :bulk_update, :catalog_item_fields], visible_to: [:business_agent]
    resource :"lookup_field", visible_to: [:business_agent]
    resource :"admin/catalog/item", only: [:index, :view_categories, :fetch_catalog_items]
    resource :"admin/catalog/category", only: [:edit, :update, :move_categories, :parent_path, :move_category_status, :index, :view_categories, :children, :child_categories_reorder, :view_child_categories]
  end

  delete_service_catalog do
    resource :"catalog/category", only: [:destroy], visible_to: [:business_agent]
    resource :"catalog/item", only: [:destroy, :bulk_delete, :catalog_item_fields], visible_to: [:business_agent]
    resource :"lookup_field", visible_to: [:business_agent]
    resource :"admin/catalog/item", only: [:index, :view_categories, :fetch_catalog_items]
    resource :"admin/catalog/category", only: [:edit, :destroy]
  end

  manage_email_settings do
    resource :"itil/email_notification"
  end

  # ************** TIMESHEET **************************

  view_time_entries do
    resource :"time_sheet_field", visible_to: [:business_agent]
  	resource :"itil/time_sheet", :only => [:new, :create, :index, :show]
    resource :"itil/time_entry", only: [:index, :show, :create]
  end

  edit_time_entries do
  	resource :"itil/time_sheet", :only => [:edit, :update, :toggle_timer, :destroy, :module_status_list], :owned_by =>
                                            { :scoper => :time_sheets, check_owns_object: true }
    resource :"itil/time_entry", only: [:update, :destroy], :owned_by => { :scoper => :time_sheets, check_owns_object: true }
  end

  # ************** PROBLEMS **************************

  view_problems do
    resource :"search/problem", :only => [:index]
    resource :"search/v2/spotlight", only: [:problems, :tasks]
    resource :"itil_export"
    resource :"search/v2/autocomplete", only: [:requesters, :agents]
    resource :"freshrelease/search", :only => [:problems]
    resource :"freshrelease/problem", only: [:link, :unlink, :associated_items]
    resource :"itil/requester", only: [:members]
    resource :'workload/user', only: [:assignment_metrics]
    resource :'workload/workload', only: [:allocations]
  end

  manage_problems do
    resource :"itil/requester", only: [:add_requester, :create, :autocomplete, :agent_autocomplete]
    resource :"search/autocomplete", only: [:itil_agents]
    resource :"search/v2/autocomplete", only: [:itil_agents]
    resource :sample_data_loader, only: [:load_sample_data]
  end

  create_problems do
    resource :"itil/requester", only: [:add_requester, :create, :autocomplete, :agent_autocomplete]
    resource :"search/autocomplete", only: [:itil_agents]
    resource :"search/v2/autocomplete", only: [:itil_agents]
    resource :sample_data_loader, only: [:load_sample_data]
    # resource :"itil/it_task"
    # resource :"cmdb/item", only: [:detach_item_from_module]
  end

  edit_problems do
    resource :"itil/requester", only: [:add_requester, :create, :autocomplete, :agent_autocomplete]
    resource :"search/autocomplete", only: [:itil_agents]
    resource :"search/v2/autocomplete", only: [:itil_agents]
    resource :"freshrelease/problem", only: [:unlink, :bulk_link]
  end

  # ************** CHANGES **************************

  view_changes do
    resource :"itil/approval", only: [:index, :get_group_members, :get_service_owners], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"search/change", :only => [:index]
    resource :"search/v2/spotlight", only: [:changes, :tasks]
    resource :"itil_export"
    resource :"search/v2/mobile/suggest", :only => [:changes]
    resource :"search/v2/autocomplete", only: [:requesters, :agents]
    resource :"freshrelease/search", :only => [:changes]
    resource :"freshrelease/change", only: [:link, :unlink, :associated_items]
    resource :"itil/requester", only: [:members]
    resource :'workload/user', only: [:assignment_metrics]
    resource :'workload/workload', only: [:allocations]
  end

  manage_changes do
    resource :"itil/approval", only: [:resend_approval, :cancel_approval]
    resource :"itil/approval", only: [:send_approval_email], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"itil/requester", only: [:add_requester, :create, :autocomplete, :agent_autocomplete]
    resource :"search/autocomplete", only: [:itil_agents]
    resource :"search/v2/autocomplete", only: [:itil_agents]
    resource :sample_data_loader, only: [:load_sample_data]
  end

  create_changes do
    resource :"itil/requester", only: [:add_requester, :create, :autocomplete, :agent_autocomplete]
    resource :"search/autocomplete", only: [:itil_agents]
    resource :"search/v2/autocomplete", only: [:itil_agents]
    resource :"itil/change_template", :only => [:accessible_templates, :search_templates]
    resource :'itil/api_change_template', only: [:index, :search, :show]
    resource :"api_change_management", only: [:matching_lifecycle]
    resource :sample_data_loader, only: [:load_sample_data]
    # resource :"itil/it_task"
    # resource :"cmdb/item", only: [:detach_item_from_module]
  end

  edit_changes do
    resource :"itil/approval", only: [:resend_approval, :cancel_approval]
    resource :"itil/approval", only: [:send_approval_email], owned_by: { scoper: :itil_changes, find_by: :display_id }
    resource :"itil/requester", only: [:add_requester, :create, :autocomplete, :agent_autocomplete]
    resource :"search/autocomplete", only: [:itil_agents]
    resource :"search/v2/autocomplete", only: [:itil_agents]
    resource :"api_change_management", only: [:matching_lifecycle, :show]
    resource :"freshrelease/change", only: [:bulk_link, :unlink]
  end

  approve_changes do
    # resource :"itil/approval"
  end

  # Change risk survey agent privileges (available only when change_risk_survey is enabled)
  cr_survey_ask_expert do
  end

  cr_survey_fill_for_others do
  end

  cr_survey_manage_settings do
  end

  cr_survey_cancel_requested do
  end

  cr_survey_retrigger do
  end

  # ************** RELEASES **************************

  view_releases do
    resource :"search/release", :only => [:index]
    resource :"search/v2/spotlight", only: [:releases, :tasks]
    resource :"search/v2/autocomplete", only: [:requesters, :agents]
    resource :"itil_export"
    resource :"itil/requester", only: [:members]
    resource :'workload/user', only: [:assignment_metrics]
    resource :'workload/workload', only: [:allocations]
  end

  create_releases do
    # resource :"itil/it_task"
    # resource :"cmdb/item", only: [:detach_item_from_module]
    resource :sample_data_loader, only: [:load_sample_data]
  end

  # ************** CMDB **************************

  view_ci do
    resource :"search/config_item", :only => [:index]
    resource :"search/v2/spotlight", only: [:config_items, :devices, :assets, :resources, :software_models, :business_services, :application_groups, :application_components, :device_filters, :asset_filters, :resource_filters, :software_component_filters, :business_service_filters, :application_group_filters, :application_component_filters]
    resource :"search/v2/autocomplete", only: [:requesters, :agents, :applications, :contracts]
    resource :"freshrelease/search", :only => [:config_items]
    resource :"freshrelease/asset", only: [:link, :unlink, :associated_items]
    resource :"department", only: [:index]
    resource :"channel/internal/requesters", only: [:index]
  end

  manage_ci do
    resource :"itil/domain", only: [:index]
    resource :"itil/link_module", only: [ :search_incident, :search_change ]
    resource :"search/v2/autocomplete", only: [:itil_agents]
    resource :"freshrelease/asset", only: [:unlink, :bulk_link]
    resource :sample_data_loader, only: [:load_sample_data]
    resource :"feature", only: [:advanced_itam]
  end

  # ************** ANNOUNCEMENTS **************************

  manage_announcements do
    resource :"itil/announcement", only: [:new_announcement, :new, :create, :edit, :update, :fetch_groups_and_depts, :fetch_groups_and_depts_autocomplete], owned_by: { :scoper => :itil_announcements, check_owns_object: true }, visible_to: [:business_agent]
  end

  create_announcements do
    resource :"itil/announcement", only: [:new_announcement, :new, :create, :fetch_groups_and_depts, :fetch_groups_and_depts_autocomplete], visible_to: [:business_agent]
    resource :"announcement", only: [:new, :create, :fetch_groups_and_depts, :fetch_groups_and_depts_autocomplete], visible_to: [:business_agent]
  end

  edit_announcements do
    resource :"itil/announcement", only: [:edit, :update, :fetch_groups_and_depts, :fetch_groups_and_depts_autocomplete], owned_by: { :scoper => :itil_announcements, check_owns_object: true }, visible_to: [:business_agent]
    resource :"announcement", only: [:edit, :update], owned_by: { :scoper => :itil_announcements, check_owns_object: true }, visible_to: [:business_agent]
  end

  delete_announcements do
    resource :"itil/announcement", only: [:destroy, :destroy_multiple], owned_by: { :scoper => :itil_announcements, check_owns_object: true }, visible_to: [:business_agent]
    resource :"announcement", only: [:destroy], owned_by: { :scoper => :itil_announcements }, visible_to: [:business_agent]
  end

  # *************** DEPARTMENTS *****************************

  department_head do
  end

  manage_dispatch_rules do
    resource :"itil/observer_rule", visible_to: [:business_agent]
    resource :"itil/ticket_observer", visible_to: [:business_agent]
    resource :"itil/problem_observer"
    resource :"itil/change_observer"
    resource :"itil/release_observer"
    resource :"itil/va_rule", visible_to: [:business_agent]
    resource :"itil/ticket_va", visible_to: [:business_agent]
    resource :"itil/change_va"
    resource :"admin/workflow", visible_to: [:business_agent]
    resource :"admin/ticket_workflow", visible_to: [:business_agent]
    resource :"admin/problem_workflow"
    resource :"admin/change_workflow"
    resource :"admin/release_workflow"
    resource :"admin/asset_workflow"
    resource :"admin/application_user_workflow"
    resource :"admin/task_workflow", visible_to: [:business_agent]
    resource :"itil/business_object", only: [:show, :asset_fields, :inventory_asset_fields, :inventory_resource_fields, :inventory_device_fields, :index, :meta, :active], visible_to: [:business_agent]
    resource :"itil/business_object", only: [:create, :update, :destroy,
      :show_records, :add_record, :update_record, :delete_records,
      :list_fields, :service_catalog_fields, :export_object_records, :filter_records], visible_to: [:business_agent]
    resource :"itil/business_object_import", only: [:show_import, :match_fields, :enqueue_job, :sample_csv], visible_to: [:business_agent]
    resource :"itil/workflow_log", only: [:filtered_index, :sort_data], visible_to: [:business_agent]
    resource :"itil/workflow_log_view", only: [:save, :save_frozen_columns, :save_sort], visible_to: [:business_agent]
    resource :"itil/business_rule", visible_to: [:business_agent]
    resource :"itil/change_business_rule", only: [:index, :create, :update, :show, :destroy, :update_state, :filter_component_source_data, :reorder, :filtered_index]
    resource :"itil/service_request_business_rule", only: [:index, :create, :update, :show, :destroy, :update_state, :filter_component_source_data, :reorder, :filtered_index], visible_to: [:business_agent]
    resource :"search/v2/autocomplete", only: [:users_and_groups, :agent_groups, :assets, :catalog_items, :itil_agents, :cabs, :custom_objects, :requesters, :agents], visible_to: [:business_agent]
    resource :"itil/orchestration_server", only:[:index, :show, :search], visible_to: [:business_agent]
    resource :"admin/priority_matrix", visible_to: [:business_agent]
  end

  manage_alert_workflows do
    resource :"admin/workflow", visible_to: [:business_agent]
    resource :"itil/workflow_log", only: [:filtered_index, :sort_data], visible_to: [:business_agent]
    resource :"workflow_log_view", only: [:save, :save_frozen_columns, :save_sort], visible_to: [:business_agent]
    resource :"itil/business_object", only: [:show], visible_to: [:business_agent]
    resource :"search/v2/autocomplete", only: [:users_and_groups, :agent_groups, :assets, :catalog_items, :itil_agents, :cabs, :custom_objects, :requesters, :agents], visible_to: [:business_agent]
    resource :"itil/orchestration_server", only:[:index, :show, :search], visible_to: [:business_agent]
    resource :"itil/credential", only: [:list, :search], visible_to: [:business_agent]
    resource :"asset/service", only: [:index]
  end

  view_contracts do
    resource :"search/contract", :only => [:index]
    resource :"search/v2/spotlight", :only => [:contracts]
  end

  manage_contracts do
    resource :"integrations/docusign"
    resource :sample_data_loader, only: [:load_sample_data]
  end

  view_projects do
    # todo - handle workload api's using workload privileges
    resource :"project", only: [:show, :index, :task_filters, :view_tab, :add_members, :get_projects, :export_time_entries, :get_timeline_tasks, :timeline_feedback], visible_to: [:business_agent]
    resource :"search/project", only: [:index], visible_to: [:business_agent]
    resource :"search/v2/spotlight", :only => [:projects, :project_issues], visible_to: [:business_agent]
    resource :"api_project", only: [:index, :show, :update_migration_data, :export], visible_to: [:business_agent]
    resource :"search/autocomplete", :only => [:project_users], visible_to: [:business_agent]
    resource :"search/v2/autocomplete", :only => [:project_users, :pm_requesters], visible_to: [:business_agent]
    resource :"project/time_sheet", visible_to: [:business_agent]
    resource :"itil/it_task", visible_to: [:business_agent]
    resource :"freshrelease/setting", :only => [:filter_issues, :quick_close, :project_memberships, :get_user_id, :fetch_project, :fetch_projects, :fetch_issue_priorities, :unlink_fr_project, :fetch_linked_fr_projects, :link_fr_project, :create_issue, :link_issue, :suggest_issues, :unlink_issue, :linked_issues, :fetch_issue_types, :suggest_assignees, :suggest_reporters, :process_models, :fetch_issue, :suggest_projects, :filter_projects, :suggest_all_issues, :list_project_templates, :project_placeholders, :project_task_placeholders, :suggest_priorities, :suggest_statuses, :suggest_my_projects], visible_to: [:business_agent]
    resource :"freshrelease/user", :only => [:modules], visible_to: [:business_agent]
    resource :"itil/requester", only: [:members], visible_to: [:business_agent]
    resource :'workload/user', only: [:assignment_metrics]
    resource :'workload/workload', only: [:allocations]
  end

  manage_own_projects do
    resource :"project", only: [:new , :create, :edit, :update, :attach_file, :remove_file, :attach_ci, :new_project, :remove_member, :load_detach, :list_incidents, :link_incident, :unlink_incident, :list_changes, :link_change, :unlink_change, :clone_project, :bulk_update_tasks], visible_to: [:business_agent]
    resource :"itil/link_module", only: [ :search_incident, :search_change ], visible_to: [:business_agent]
    resource :"api_project", only: [:create, :archive, :restore, :update], visible_to: [:business_agent]
    resource :fr_project, only: [:new], visible_to: [:business_agent]
    resource :"freshrelease/setting", :only => [:filter_issues, :quick_close, :project_memberships, :get_user_id, :fetch_project, :fetch_projects, :fetch_issue_priorities, :unlink_fr_project, :fetch_linked_fr_projects, :link_fr_project, :create_fr_project, :slack_channels, :create_issue, :link_issue, :suggest_issues, :unlink_issue, :linked_issues, :fetch_issue_types, :suggest_assignees, :suggest_reporters, :assign_multiple, :process_models, :fetch_issue, :suggest_projects, :filter_projects, :suggest_all_issues, :list_project_templates, :project_placeholders, :project_task_placeholders, :update_issue], visible_to: [:business_agent]
  end

  work_on_projects do
    resource :"freshrelease/setting", :only => [:update_issue], visible_to: [:business_agent]
  end

  manage_all_projects do
    resource :"project", only: [:new, :create, :edit, :update, :attach_file, :remove_file, :attach_ci, :new_project, :remove_member, :load_detach, :list_incidents, :link_incident, :unlink_incident, :list_changes, :link_change, :unlink_change, :clone_project, :export_time_entries, :load_project_timeline, :get_project_card_info]
    resource :"itil/link_module", only: [ :search_incident, :search_change ]
    resource :"api_project", only: [:create, :archive, :restore, :update]
    resource :fr_project, only: [:new]
    resource :"search/v2/spotlight", :only => [:projects, :project_issues]
    resource :"freshrelease/setting", :only => [:filter_issues, :quick_close, :project_memberships, :get_user_id, :fetch_project, :fetch_projects, :fetch_issue_priorities, :unlink_fr_project, :fetch_linked_fr_projects, :link_fr_project, :create_fr_project, :slack_channels, :create_issue, :link_issue, :suggest_issues, :unlink_issue, :linked_issues, :fetch_issue_types, :suggest_assignees, :suggest_reporters, :assign_multiple, :process_models, :fetch_issue, :suggest_projects, :filter_projects, :suggest_all_issues, :list_project_templates, :project_placeholders, :project_task_placeholders, :update_issue]
    resource :"search/v2/autocomplete", :only => [:requesters, :agents, :pm_requesters]
  end

  delete_own_projects do
    resource :"project", only: [:destroy, :restore, :delete_forever]
    resource :"api_project", only: [:destroy]
  end

  delete_all_projects do
    resource :"project", only: [:destroy, :restore, :delete_forever]
    resource :"api_project", only: [:destroy]
  end

  view_manage_project_task_reports do
    resource :fr_project, only: [:index], visible_to: [:business_agent]
    resource :"freshrelease/setting", :only => [:reports_session, :filter_issues, :quick_close, :project_memberships, :get_user_id, :fetch_project, :fetch_projects, :fetch_issue_priorities, :unlink_fr_project, :fetch_linked_fr_projects, :link_fr_project, :create_issue, :link_issue, :suggest_issues, :unlink_issue, :linked_issues, :fetch_issue_types, :suggest_assignees, :suggest_reporters, :process_models, :fetch_issue, :suggest_projects, :filter_projects, :suggest_all_issues, :list_project_templates, :project_placeholders, :project_task_placeholders], visible_to: [:business_agent]
    resource :"analytic_report", only: [:export_fr], visible_to: [:business_agent]
  end

  view_default_ticket_reports do
    resource :"itil/report", :only => [:index, :fetch_reports_list]
    resource :"reports/departments_analysis"
    resource :"reports/department_glance_report"
    resource :account, only: [:yir_upgrade_request]
  end

  view_reports do
    resource :"itil/report", :only => [:index, :fetch_reports_list]
    resource :"reports/departments_analysis"
    resource :"reports/department_glance_report"
  end

  view_default_ticket_reports do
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

  # ******************* ITIL CUSTOM REPORTS ************************

  view_itil_change_custom_reports do
    resource :"itil/report", :only => [:index, :fetch_reports_list]
    resource :"itil/custom_reports/change", :only => [:index, :show, :fetch_report_component, :prefetch_report, :send_report_email,
      :export_csv, :export_pdf, :export_xls, :paginate_report, :get_send_export_email_form, :validate_report_name, :schedule]
  end

  manage_itil_change_custom_reports do
    resource :"itil/custom_reports/change", :only => [:new, :create, :edit, :save_as_dialog, :save_as, :update_and_run_report, :show]
    resource :"search/v2/autocomplete", :only => [:requesters, :agents]
  end

  delete_itil_change_custom_reports do
    resource :"itil/custom_reports/change", :only => [:destroy]
  end

  view_cmdb_custom_reports do
    resource :"itil/report", :only => [:index, :fetch_reports_list]
    resource :"itil/custom_reports/cmdb", :only => [:index, :show, :fetch_report_component, :prefetch_report, :send_report_email,
      :export_csv, :export_pdf, :export_xls, :paginate_report, :get_send_export_email_form, :validate_report_name, :schedule]
    resource :"itil/custom_reports/contract", :only => [:index, :show, :fetch_report_component, :prefetch_report, :send_report_email,
      :export_csv, :export_pdf, :export_xls, :paginate_report, :get_send_export_email_form, :validate_report_name, :schedule, :get_dashboard_count]
  end

  manage_cmdb_custom_reports do
    resource :"itil/custom_reports/cmdb", :only => [:new, :create, :edit, :save_as_dialog, :save_as, :update_and_run_report, :show, :fetch_cmdb_ci_type_property_set, :fetch_option_list]
    resource :"itil/custom_reports/contract", :only => [:create, :edit, :save_as_dialog, :save_as, :update_and_run_report, :show, :fetch_option_list]
    resource :"search/v2/autocomplete", :only => [:requesters, :agents]
  end

  delete_cmdb_custom_reports do
    resource :"itil/custom_reports/cmdb", :only => [:destroy]
    resource :"itil/custom_reports/contract", :only => [:destroy]
  end

  view_ticket_custom_reports do
    resource :"itil/report", :only => [:index, :fetch_reports_list]
    resource :"itil/custom_reports/ticket", :only => [:index, :show, :fetch_report_component, :prefetch_report, :send_report_email,
      :export_csv, :export_pdf, :export_xls, :paginate_report, :get_send_export_email_form, :validate_report_name, :schedule]
  end

  manage_ticket_custom_reports do
    resource :"itil/custom_reports/ticket", :only => [:new, :create, :edit, :save_as_dialog, :save_as, :update_and_run_report, :show, :fetch_option_list, :fetch_ticket_type_properties, :fetch_service_item_filters, :fetch_service_item_report_properties]
    resource :"search/v2/autocomplete", :only => [:requesters, :agents]
  end

  delete_ticket_custom_reports do
    resource :"itil/custom_reports/ticket", :only => [:destroy]
  end

  # For Freshvisuals
  view_itil_advanced_reports do
    resource :"itil/analytic_report", only: [:index, :get_migration_progress, :analytics], visible_to: [:business_agent]
    resource :"analytic_report", only: [:export], visible_to: [:business_agent]
  end

  manage_sandbox do
    resource :"admin/sandbox"
    resource :"api_sandbox", only: [:index, :create, :diff, :system_diff, :sync, :resync, :regenerate_diff, :status, :destroy, :sync_logs, :sync_diff, :validate_sync, :resolve_conflict]
  end

  manage_credentials do
    resource :"itil/credential", only:[:index, :create, :show, :update, :destroy, :authenticate_token, :oauth_callback, :check_oauth_response, :search, :list], visible_to: [:business_agent]
  end

  manage_customer_satisfaction_surveys do
    resource :"survey", visible_to: [:business_agent]
  end

  manage_fields_and_tags do
    resource :"itil/field_template", visible_to: [:business_agent]
    resource :"itil/form_field", visible_to: [:business_agent]
    resource :"time_sheet_field", visible_to: [:business_agent]
    resource :"itil/problem_field"
    resource :"itil/change_field"
    resource :"itil/release_field"
    resource :workspace_form_field
  end
end

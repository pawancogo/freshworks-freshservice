Helpkit::Application.routes.draw do
  put '/google_login/create_account_google' => 'google_login#create_account_google'
  get 'itil/integration/google' => 'itil/google_user_getting_started#index'
  get '/a/login' => 'google_login#marketplace_login'
  get '/marketplace/login' => 'google_login#marketplace_login'
  get '/import/google' => 'itil/google_users_import#index'
  post '/yammer/import_yammer_users' => 'integrations/yammer#import_yammer_users'
  get '/yammer/install' => 'integrations/yammer#install'
  get '/yammer/import' => 'integrations/yammer#import_users'
  get '/yammer/session' => 'integrations/yammer#set_session_and_by_pass_request'
  get 'pagerduty/callback' => 'integrations/pagerduty#connect_to_pagerduty'
  get '/integrations/pagerduty/edit' => 'integrations/pagerduty#edit_configuration'
  get '/itil_export/configure_export/:id' => 'itil_export#configure_export', constraints: { id: /problem|change|release|ci/ }
  post '/itil_export/export_csv' => 'itil_export#export_csv'
  post '/itil_export/export_ics' => 'itil_export#export_ics'
  delete '/wf/itil_filter/delete_filter/:id' => 'wf/itil_filter#delete_filter'
  post '/wf/itil_filter/save_filter' => 'wf/itil_filter#save_filter'
  put '/wf/itil_filter/update_filter' => 'wf/itil_filter#update_filter'


  get '/download_report_file/:source/:token' => 'admin/data_export#download_report', as: :download_report_file
  get "/get_url/:id" => "s3_private_url#get_url", as: :s3_private_url
  get "/itil/probes" => "itil/probes_ui#index"
  get "/users" => "users#me"
  get 'profiles/authorize/:app' => 'profiles#authorize'
  get 'profiles/user_credential_install/:app' => 'profiles#user_credential_install'
  delete 'profiles/revoke/:id'  => 'profiles#revoke'
  put 'ticket_fields/update_category_values' => 'ticket_fields#update_category_values', as: :update_category_values_ticket_fields
  put 'ticket_fields/workspace_reorder' => 'ticket_fields#workspace_reorder', as: :reorder_workspace_ticket_fields
  post 'freshapps/accounts/check_domain' => 'fdadmin/accounts#check_domain'
  get 'freshapps/accounts' => 'fdadmin/accounts#check_domain'
  get 'freshapps/account/:account_id/user/:user_id' => 'fdadmin/accounts#user_info'
  # plural version of accounts API endpoint for marketplace 2.0
  get 'freshapps/accounts/:account_id/users/:user_id' => 'fdadmin/accounts#user_info'
  get 'freshapps/accounts/:fid_account_id/meta' => 'fdadmin/accounts#mkp_meta_info'
  get 'freshapps/accounts/:account_id/users' => 'fdadmin/accounts#check_user'
  get 'freshapps/accounts/:account_id' => 'fdadmin/accounts#account_info'
  post '/feedback' => 'application#get_feedback'
  get 'freshapps/plans' => 'fdadmin/plans#plans'
  # marketplace API for task usage
  get 'freshapps/connector_apps/accounts/:account_id/task_usage' => 'fdadmin/accounts#task_usage'

  namespace :search do
    resources :problems, only: :index
    resources :changes, only: :index
    resources :releases, only: :index
    resources :config_items, only: :index
    resources :requesters, only: :index
    resources :contracts, only: :index
    resources :projects, only: :index
  end

  form_field_routes = proc do
    get '/form_fields/:module_name' => 'itil/form_fields#index', as: :form_fields
    resources :field_templates, path: :templates, controller: 'itil/field_templates' do
      collection do
        put :hide_ticket_type
        get :form_fields
        get :time_fields
      end
    end
    resources :problem_fields, controller: 'itil/problem_fields', only: :index do
      collection do
        put :update
      end
    end
    resources :change_fields, controller: 'itil/change_fields', only: :index do
      collection do
        put :update
      end
    end
    resources :release_fields, controller: 'itil/release_fields', only: :index do
      collection do
        put :update
      end
    end
  end

  form_template_routes = proc do
    resources :change_templates, controller: 'itil/change_templates' do
      member do
        get :clone_template
      end
      collection do
        get :search_templates
        get :accessible_templates
      end
    end
  end

  scheduler_routes = proc do
    resources :schedules, controller: 'itil/schedules' do
      member do
        get :clone_rule
        post :update_status
      end
    end
  end

  requester_groups_routes = proc do
    resources :requester_groups, controller: 'itil/requester_groups', except: :show do
      collection do
        get :fetch_groups
      end
      member do
        get :show_members
      end
    end
  end

  esm_common_routes = proc do
    scope :admin do
      form_field_routes.call()
      form_template_routes.call()
      scheduler_routes.call()
      requester_groups_routes.call
    end
    scope :itil, as: :itil do
      requester_groups_routes.call
    end
  end

  scope :itil do
    form_field_routes.call()
    form_template_routes.call()
    scheduler_routes.call()
  end
  get '/itil/announcements/:id', to: redirect('/a/dashboard/announcements/%{id}'), constraints: { :id => /[0-9]+/ }
  namespace :itil do
    # although we redirect to /a/dashboard/announcements/%{id} path for /itil/announcements/:id,
    # the show action is required to generate `itil_announcement_path` that is used in code everywhere
    resources :announcements, only: [:show], constraints: { id: /[0-9]+/ } do
      collection do
        get :fetch_groups_and_depts
        get :fetch_groups_and_depts_autocomplete
      end
    end
    resources :calendar, only: :index do
      collection do
        post :generate_pdf
        # GET endpoint is additionally exposed for work calendar changes, where the complete legacy calendar has been migrated to ember. As part of this ember migration we are making a GET call to fetch the PDF data instead of using POST call, post Workload Management ERM POST call will be completely deprecated.
        get :generate_pdf
      end
    end

    # routes without routing constraint, works for both ITSM & MSP
    resources :departments, only: [] do
      collection do
        get :user_departments
      end
      member do
        get :department_users
      end
    end

    # routes with routing constraint
    resources :departments, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm) do
      collection do
        get :autocomplete
        get :add_department
        post :export_csv
      end
      member do
        post :add_member
        post :detach_user
      end
    end

    #departments import
    scope 'import_fields/department', module: :departments_import, as: :departments_import do
      get :csv_import_progress, path: ''
      post :map_fields, path: ''
      post :import_data
    end

    resources :google_user_getting_started, only: :index do
      collection do
        post :import_users
        get :get_authentication
      end
    end
    resources :google_users_import, only: :index do
      collection do
        post :import_users
        get :get_authentication
      end
    end
    resources :cabs do
      member do
        delete :detach_user
      end
      collection do
        get :configure_export
        post :export
      end
    end
    resources :approvals do
      collection do
        get :send_approval_email
        post :send_approval_email
        post :service_request_approval
        get :update_approvals_on_close
      end
      member do
        put :resend_approval
        put :cancel_approval
        get :approval_content
      end
    end
    get 'get_group_members/:id' => 'approvals#get_group_members', as: :get_group_members
    get 'get_service_owners/:id' => 'approvals#get_service_owners', as: :get_service_owners
    resources :observer_rules do
      collection do
        put :reorder
      end
      member do
        patch :activate_deactivate
        get :clone_rule
      end
    end
    resources :ticket_observer do
      collection do
        put :reorder
      end
      member do
        patch :activate_deactivate
        get :clone_rule
      end
    end
    resources :problem_observer do
      collection do
        put :reorder
      end
      member do
        patch :activate_deactivate
        get :clone_rule
      end
    end
    resources :change_observer do
      collection do
        put :reorder
      end
      member do
        patch :activate_deactivate
        get :clone_rule
      end
    end
    resources :release_observer do
      collection do
        put :reorder
      end
      member do
        patch :activate_deactivate
        get :clone_rule
      end
    end
    resources :va_rules do
      collection do
        post :toggle_cascade
      end
    end
    resources :ticket_va do
      collection do
        put :reorder
        get :fetch_mod_custom_fields
      end
      member do
        patch :activate_deactivate
        get :clone_rule
      end
    end
    resources :change_va do
      collection do
        put :reorder
      end
      member do
        patch :activate_deactivate
        get :clone_rule
      end
    end
    resources :requester_import do
      collection do
        get :csv
      end
    end

    resources :requesters, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm) do
      collection do
        get :autocomplete
        get :configure_export
        post :export_csv
        post :add_requester
        get :agent_autocomplete
        post :create_contact
        get :contact_email
        post :restore
        post :unblock
      end
      member do
        get :hover_card
        put :restore
        put :update_contact
        get :change_password
        put :update_password
        put :make_agent
        put :make_occasional_agent
        put :verify_email
        put :unblock
        put :update_description_and_tags
        post :forget
        post :toggle_opt_out_of_analytics
      end
    end
    get '/members/suggest' => 'requesters#suggest_members'
    get '/members/filter-by-groups' => 'requesters#filter_by_groups'
    get '/members/filter-by-projects' => 'requesters#filter_by_projects'
    get '/members' => 'requesters#members'
    get '/requesters/filter/:state(/:letter)' => 'requesters#index', constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm)

    resources :attachments
    resources :multiple_portals, path: :portals do
      member do
        delete :delete_logo
        delete :delete_favicon
        post 'va/launch', action: :launch_to_everyone
      end
      collection do
        get :settings
        put :update_settings
        get :portal_info_for_msp_sso_account
      end
    end
    resources :account_settings, only: :none do
      collection do
        post :enable_msp_plugin
        post :disable_msp_plugin
        get :show_msp_details
        get :mode_switch_details
      end
    end

    resources :reports, only: :index do
      collection do
        get :fetch_reports_list
      end
    end
    namespace :custom_reports do
      resources :change do
        collection do
          post :prefetch_report
        end
        member do
          put :update_and_run_report
          get :paginate_report
          get :save_as_dialog
          post :validate_report_name
          get :fetch_report_component
          post :export_csv
          post :export_pdf
          post :export_xls
          get :get_send_export_email_form
          post :send_report_email
          post :schedule
        end
      end
      resources :cmdb do
        collection do
          post :prefetch_report
          get :fetch_option_list
          post :fetch_cmdb_ci_type_property_set
        end
        member do
          put :update_and_run_report
          get :paginate_report
          get :save_as_dialog
          post :validate_report_name
          get :fetch_report_component
          post :export_csv
          post :export_pdf
          post :export_xls
          get :get_send_export_email_form
          post :send_report_email
          post :schedule
        end
      end
      resources :ticket do
        collection do
          post :prefetch_report
          get :fetch_option_list
          post :fetch_ticket_type_properties
          post :fetch_service_item_filters
          post :fetch_service_item_report_properties
        end
        member do
          put :update_and_run_report
          get :paginate_report
          get :save_as_dialog
          post :validate_report_name
          get :fetch_report_component
          post :export_csv
          post :export_pdf
          post :export_xls
          get :get_send_export_email_form
          post :send_report_email
          post :schedule
        end
      end
      resources :contract do
        collection do
          post :prefetch_report
          get :fetch_option_list
          get :get_dashboard_count
        end
        member do
          put :update_and_run_report
          get :paginate_report
          get :save_as_dialog
          post :validate_report_name
          get :fetch_report_component
          post :export_csv
          post :export_pdf
          post :export_xls
          get :get_send_export_email_form
          post :send_report_email
          post :schedule
        end
      end
    end

    get "/custom_report_download/:date/:random_hash/:format/:file_name" => "custom_reports#download_file", as: :custom_report_download
  end
  namespace :integrations do
    resources :bomgar do
      collection do
        post :session_end
      end
    end
    resources :pagerduty do
      collection do
        post :configure
      end
    end
    resources :adapter do
      collection do
        post :pagerduty
        post :docusign
        post :jamf
        post :msteam
      end
    end
    resources :docusign do
      collection do
        post :init_esign
      end
    end

    resources :salesforce do
      collection do
        post :install
        get :edit
      end
    end

    namespace :office_calendar do
      post :install
      get :edit
      post :schedule_meeting
      get :meeting_timings
      get :fetch_meeting
      put :update
      get :new
    end

    namespace :google_calendar do
      get :edit
      put :update
    end

    resources :asset_label_designer, :only => :create do
      collection do
        post :create_file
      end
    end

    namespace :msteams do
      post :install
      get :edit
      put :update
      get :new
      get :oauth
      get :callback
    end

    namespace :freshbooks do
      get :oauth
      get :new
      post :install
      get :edit
      put :update
    end

    namespace :workflow_max do
      get :new
      post :install
      get :edit
      put :update
    end

    resources :okta_accounts do
      member do
        put :update_status
      end
    end
    resources :azure_ad_accounts do
      member do
        put :update_status
      end
    end
    resources :gsuite_accounts do
      member do
        put :update_status
      end
    end

  end
  #For Freshvisuals integration
  get 'itil/analytic_reports' => 'itil/analytic_reports#index',
    as: :itil_analytic_reports_index
  get 'analytics/(*path)' => 'itil/analytic_reports#analytics',
    as: :analytics
  get 'itil/analytic_reports/get_migration_progress' => 'itil/analytic_reports#get_migration_progress',
    as: :itil_analytic_reports_get_migration_progress

  get ':controller/:action/:type/:id', action: 'index', constraints: { type: /change(_cause)?s/ }
  get ':controller/detach/:type/:id', action: 'load_detach', constraints: { type: /(problem)|(change(_cause)?)/ }
  get ':controller/:id/detach/:type/:module_id', action: 'load_detach', constraints: { type: /(incident)|(problem)|(change(_cause)?)|(release)|(project)|(cmdb_request)/ }

  get ':module_name/:controller_name/(:id)', controller: 'api_v2_routes', action: 'route', defaults: { routing_html: true }, constraints: { module_name: /(cmdb)|(admin)|(itil)/, controller_name: /(applications)|(surveys)|(support_channels)|(phone)|(maintenance_windows)|(blackout_windows)|(cab_meetings)|(freshrelease)|(business_rules)|(change_business_rules)|(vendor_fields)|(purchase_order_fields)|(application_fields)|(chat)|(workflow_execution_logs)|(orchestration_center)|(csat_response)|(saas_management)|(time_sheet_fields)|(client_fields)|(freshdesk)|(credentials)|(problem_business_rules)|(ticket_task_business_rules)|(change_task_business_rules)|(problem_task_business_rules)/}

  get ':module_name/:controller_name/:id/(:action_name)', controller: 'api_v2_routes', action: 'route', defaults: { routing_html: true }, constraints: { module_name: /(cmdb)|(admin)|(itil)/, controller_name: /(applications)|(surveys)|(maintenance_windows)|(blackout_windows)|(cab_meetings)|(business_rules)|(change_business_rules)|(service_request_business_rules)|(vendor_fields)|(purchase_order_fields)|(application_fields)|(problem_business_rules)|(ticket_task_business_rules)|(change_task_business_rules)|(problem_task_business_rules)/}

  get 'ws/:workspace_id/:module_name/:controller_name/(:id)', controller: 'api_v2_routes', action: 'route', defaults: { routing_html: true }, constraints: { module_name: :admin, controller_name: /(business_rules)|(change_business_rules)|(surveys)|(credentials)|(support_channels)|(workflow_execution_logs)|(problem_business_rules)|(ticket_task_business_rules)|(change_task_business_rules)|(problem_task_business_rules)/}

  get 'ws/:workspace_id/:module_name/:controller_name/(:id)/(:action_name)', controller: 'api_v2_routes', action: 'route', defaults: { routing_html: true }, constraints: { module_name: :admin, controller_name: /(business_rules)|(change_business_rules)|(service_request_business_rules)|(surveys)|(credentials)|(problem_business_rules)|(ticket_task_business_rules)|(change_task_business_rules)|(problem_task_business_rules)/}

  esm_routes_for(esm_common_routes)

end

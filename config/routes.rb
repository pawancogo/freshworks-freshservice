Helpkit::Application.routes.draw do

  resources :fullpage, only: :show, path: :apps, as: :apps

  # redirect converted Ember page URL to React page URL without loading the Ember app.
  # TODO: Remove the entries when the redirection is no longer needed.
  get '/a/admin/journey-configs', to: redirect('/b/admin/journey-configs')

  mount_ember_app :frontend, to: "/a/", controller: "ember", action: "index"
  mount_ember_app :frontend, to: "/ws/:workspace_id/a/", controller: "ember", action: "index", constraints: Workspace::Path::WebPath.new

  get 'b/ws/:workspace_id(/*all)', to: 'react#index', constraints: Workspace::Path::WebPath.new
  get 'b(/*all)', to: 'react#index', constraints: ->(req) { req.format.html? }
  get 'itam(/*all)', to: 'vue#index', constraints: ->(req) { req.format.html? }
  get '/f(/:path)', to: 'flutter#index'

  mount Timemachine::Restore::Engine => "/api/channel"

  constraints(subdomain: AppConfig[:admin_subdomain], domain: AppConfig['base_domain'][Rails.env]) do

    require 'sidekiq/pro/web'
    namespace :sk do
      mount Sidekiq::Web => '/sidekiq(/:pod_key)', constraints: SidekiqConstraint.new
    end

    mount Sidekiq::Web => '/sidekiq', constraints: SidekiqConstraint.new

    get '/' => 'subscription_admin/subscriptions#index'

    # [GENERAL] - as: :plans needed?
    get '/plans' => 'subscription_admin/subscription_plans#index'
    get '/customers' => 'subscription_admin/subscriptions#customers', as: :customers
    get '/resque' => 'subscription_admin/resque/home#index', as: :home
    get '/resque/scheduled_jobs' => 'subscription_admin/resque/home#scheduled_jobs', as: :scheduled_jobs
    get '/resque/failed/:queue_name/show' => 'subscription_admin/resque/failed#show', as: :failed_show
    delete '/resque/failed/destroy_all' => 'subscription_admin/resque/failed#destroy_all', as: :failed_destroy_all
    put '/resque/failed/requeue_all' => 'subscription_admin/resque/failed#requeue_all', as: :failed_requeue_all
    get '/resque/failed/:id' => 'subscription_admin/resque/failed#destroy', as: :failed_destroy

    namespace :subscription_admin, :as => :admin, path: "" do
      resources :subscriptions do
        collection do
          get :deleted_customers
          get :customers_csv
        end
      end

      namespace :resque do
        resources :failed do
          member do
            put :requeue
          end
        end
      end

      resources :accounts do
        member do
          post :add_day_passes
          post :add_feature
          post :remove_feature
          post :change_account_name
          post :change_url
          post :block_account
          post :unblock_account
          post :whitelist
          post :disable_dispatchr
          post :enable_outgoing_email
          post :block_outgoing_email
          post :add_flag
          post :remove_flag
          post :change_api_limit
          post :schema_less_notes_count
          post :switch_currency
          post :restrict_account
          post :toggle_banner
          post :blacklist_bg
          post :temporary_whitelist
          post :win_back_account
          get :multi_acc_msp_summary
        end
        collection do
          get :agents
          get :tickets
          get :renewal_csv
        end
      end

      resources :subscription_payments, only: :index, path: :payments, as: :payments
      resources :subscription_announcements,   path: :announcements, as: :announcements
      resources :conversion_metrics, only: :index, path: :metrics, as: :metrics

      resources :account_tools, path: :tools, as: :tools do
        collection do
          post :whitelist_contact_import
          post :whitelist_domain
          post :remove_whitelist_domain
          post :regenerate_reports_data
          put :update_global_blacklist_ips
          post :whitelist_ip
          post :remove_whitelisted_ip
          post :check_whitelisted_ip
          post :remove_data_import
          post :add_reserved_domain
          post :reset_failed_login
          post :whitelist_signup_ip
          post :unblock_domain_for_signup
          post :reset_domain_cache
          get :check_import_limit
        end
      end

      resources :manage_users, as: :manage_users do
        collection do
          post :add_whitelisted_user_id
          post :remove_whitelisted_user_id
        end
      end

      namespace :imports do
        resources :validate_csv do
          collection do
            post :validate_csv
            post :validate_url
          end
        end
        resources :csv do
          collection do
            post :import_data
            post :start_import
          end
        end
        resources :servicenow do
          collection do
            post :import_data
            post :start_import
          end
        end
      end
      get 'imports/fields_mapping/get_zen_ticket_fields', to: 'imports/fields_mapping#get_zen_ticket_fields'
      get 'imports/fields_mapping/get_fd_ticket_fields', to: 'imports/fields_mapping#get_fd_ticket_fields'
      get 'imports/fields_mapping/get_fs_ticket_fields', to: 'imports/fields_mapping#get_fs_ticket_fields'
      get 'imports/fields_mapping/validate_alternate_user', to: 'imports/fields_mapping#validate_alternate_user'
      get 'imports/fields_mapping/get_workspaces', to: 'imports/fields_mapping#get_workspaces'
      get 'imports/fields_mapping/check_primary_workspace', to: 'imports/fields_mapping#check_primary_workspace'

      get '/imports/(:source)' => 'imports#index', as: :imports
      post '/imports/(:source)' => 'imports#import_data', as: :create_imports

      get ':shard_name/spam_watch/:user_id/:type' => 'spam_watch#spam_details', as: :spam_watch

      get ':shard_name/spam_user/:user_id' => 'spam_watch#spam_user', as: :spam_user

      get ':shard_name/block_user/:user_id' => 'spam_watch#block_user', as: :block_user
      get ':shard_name/un_spam_user/:user_id' => 'spam_watch#un_spam_user', as: :un_spam_user
      get ':shard_name/un_block_user/:user_id' => 'spam_watch#un_block_user', as: :un_block_user
      get ':shard_name/hard_block/:user_id' => 'spam_watch#hard_block', as: :hard_block_user
      get ':shard_name/internal_whitelist/:user_id' => 'spam_watch#internal_whitelist', as: :internal_whitelist


      resources :subscription_events, path: :events, as: :events do
        collection do
          get :export_to_csv
        end
      end

      resources :currencies, only: [:index, :update], :as => :currency, path: :currency

      resources :admin_sessions, :only => [:create, :destroy]

      get 'admin_sessions/logout' => 'admin_sessions#destroy', as: :subscription_logout

      get 'admin_sessions/login' => 'admin_sessions#new', as: :subscription_login

      resources :subscription_users do
        member do
          patch :reset_password
          patch :reset_password_by_root_user
        end
      end

      resources :ssocreate, controller: :sso, only: :index do
        collection do
          post :get_sso
        end
      end

      resources :sns, only: :none do
        collection do
          post :listen_alarm
        end
      end
    end
  end

  constraints(subdomain: AppConfig[:partner_import_subdomain], domain: AppConfig['base_domain'][Rails.env]) do
    get '/' => 'subscription_admin/subscriptions#index'

    namespace :subscription_admin, :as => :partner_import, path: "" do
      namespace :imports do
        resources :validate_csv do
          collection do
            post :validate_csv
            post :validate_url
          end
        end
        resources :csv do
          collection do
            post :import_data
            post :start_import
          end
        end
        resources :servicenow do
          collection do
            post :import_data
            post :start_import
          end
        end
      end
      get 'imports/fields_mapping/get_zen_ticket_fields', to: 'imports/fields_mapping#get_zen_ticket_fields'
      get 'imports/fields_mapping/get_fd_ticket_fields', to: 'imports/fields_mapping#get_fd_ticket_fields'
      get 'imports/fields_mapping/get_fs_ticket_fields', to: 'imports/fields_mapping#get_fs_ticket_fields'
      get 'imports/fields_mapping/validate_alternate_user', to: 'imports/fields_mapping#validate_alternate_user'
      get 'imports/fields_mapping/get_workspaces', to: 'imports/fields_mapping#get_workspaces'
      get 'imports/fields_mapping/check_primary_workspace', to: 'imports/fields_mapping#check_primary_workspace'

      resources :subscription_users do
        member do
          patch :reset_password
        end
      end

      resources :account_tools, path: :tools, as: :tools do
        collection do
         get :check_import_limit
        end
      end

      resources :admin_sessions, :only => [:create, :destroy]

      get 'admin_sessions/logout' => 'admin_sessions#destroy', as: :partner_logout

      get 'admin_sessions/login' => 'admin_sessions#new', as: :partner_login

      get '/imports/(:source)' => 'imports#index', as: :imports
      post '/imports/(:source)' => 'imports#import_data', as: :create_imports

    end
  end

  # Constraint based routing to V2 paths

  constraints Search::V1Path::MobilePath.new do
    match '/search/autocomplete/requesters',                          to: 'search/v2/autocomplete#requesters',       via: :get
    match '/search/autocomplete/all_users',                           to: 'search/v2/autocomplete#all_users',         via: :get
    match '/search/autocomplete/workspaces',                          to: 'search/v2/autocomplete#workspaces',        via: :get
    match '/search/autocomplete/entities',                        to: 'search/v2/autocomplete#entities',      via: :get
    match '/search/autocomplete/departments',                         to: 'search/v2/autocomplete#departments',       via: :get
    match '/search/home',                                             to: 'search/v2/mobile/suggest#index',                 via: :get
    match '/search/changes',                                          to: 'search/v2/mobile/suggest#changes',               via: :get
    match '/search/tickets/filter/:search_field',                     to: 'search/v2/mobile/merge_tickets#index',           via: :post
    match '/helpdesk/authorizations/autocomplete',                    to: 'search/v2/autocomplete#requesters',       via: :get
    match '/mobile/tickets/get_suggested_solutions/:ticket.:format',  to: 'search/v2/solutions#related_solutions',          via: :get
    match '/support/search/tickets',                                  to: 'support/search_v2/spotlight#tickets',            via: :get
    match '/support/search/alerts',                                   to: 'support/search_v2/spotlight#alerts',             via: :get
    match '/support/search/solutions',                                to: 'support/search_v2/spotlight#solutions',          via: :get
    match '/search/autocomplete/agents',                              to: 'search/v2/autocomplete#agents',                  via: :get
    match '/search/autocomplete/agents_and_requesters',               to: 'search/v2/autocomplete#agents_and_requesters',   via: :get
  end

  constraints Support::MobileV2Requests.new do
    match '/support/search/tickets',       to: 'support/search_v2/spotlight#tickets',       via: :get
    match '/support/search/solutions',     to: 'support/search_v2/spotlight#solutions',     via: :get
    match '/support/search/catalog_items', to: 'support/search_v2/spotlight#catalog_items', via: :get
  end

  constraints Search::V1Path::WebPath.new do
    # Web paths
    match '/search/home/suggest',               to: 'search/v2/suggest#top_hits',                  via: :get
    match '/search/all',                        to: 'search/v2/suggest#index',                     via: :get
    match '/search/tickets',                    to: 'search/v2/spotlight#tickets',                 via: [:get, :post]
    match '/search/archived_tickets',           to: 'search/v2/spotlight#archived_tickets',        via: [:get, :post]
    match '/search/requesters',                 to: 'search/v2/spotlight#requesters',              via: :get
    match '/search/changes',                    to: 'search/v2/spotlight#changes',                 via: :get
    match '/search/change_list_for_window',     to: 'search/v2/spotlight#change_list_for_window',  via: :get
    match '/search/problems',                   to: 'search/v2/spotlight#problems',                via: :get
    match '/search/workspaces',                 to: 'search/v2/spotlight#workspaces',              via: :get
    match '/search/locations',                  to: 'search/v2/spotlight#locations',               via: :get
    match '/search/config_items',               to: 'search/v2/spotlight#config_items',            via: :get
    match '/search/devices',                    to: 'search/v2/spotlight#devices',                 via: :get
    match '/search/assets',                     to: 'search/v2/spotlight#assets',                  via: :get
    match '/search/resources',                  to: 'search/v2/spotlight#resources',               via: :get
    match '/search/software_models',            to: 'search/v2/spotlight#software_models',          via: :get, as: :search_software_models
    match '/search/business_services',          to: 'search/v2/spotlight#business_services',       via: :get
    match '/search/application_groups',         to: 'search/v2/spotlight#application_groups',      via: :get
    match '/search/application_components',     to: 'search/v2/spotlight#application_components',  via: :get
    match '/search/projects',                   to: 'search/v2/spotlight#projects',                via: :get
    match '/search/project_issues',             to: 'search/v2/spotlight#project_issues',          via: :get
    match '/search/releases',                   to: 'search/v2/spotlight#releases',                via: :get
    match '/search/tasks',                      to: 'search/v2/spotlight#tasks',                   via: [:get, :post]
    match '/search/solutions',                  to: 'search/v2/spotlight#solutions',               via: :get
    match '/search/agents',                     to: 'search/v2/spotlight#agents',                  via: :get
    match '/search/departments',                to: 'search/v2/spotlight#departments',             via: :get
    match '/search/autocomplete/requesters',    to: 'search/v2/autocomplete#requesters',           via: :get
    match '/search/autocomplete/workspaces',    to: 'search/v2/autocomplete#workspaces',           via: :get
    match '/search/autocomplete/entities',  to: 'search/v2/autocomplete#entities',         via: :get
    match '/search/autocomplete/departments',    to: 'search/v2/autocomplete#departments',         via: :get
    match '/search/autocomplete/locations',      to: 'search/v2/autocomplete#locations',           via: :get
    match '/search/autocomplete/itil_requesters',    to: 'search/v2/autocomplete#itil_requesters', via: :get
    match '/search/autocomplete/agents',        to: 'search/v2/autocomplete#agents',               via: :get
    match '/search/autocomplete/itil_agents',   to: 'search/v2/autocomplete#itil_agents',          via: :get
    match '/search/autocomplete/agents_and_requesters',        to: 'search/v2/autocomplete#agents_and_requesters',               via: :get
    match '/search/autocomplete/project_users', to: 'search/v2/autocomplete#project_users',        via: :get
    match '/search/autocomplete/users_and_agent_groups', to: 'search/v2/autocomplete#users_and_agent_groups', via: :get
    match '/search/autocomplete/all_users',     to: 'search/v2/autocomplete#all_users',            via: :get
    match '/search/autocomplete/tags',          to: 'search/v2/autocomplete#tags',                 via: :get
    match '/search/autocomplete/applications',  to: 'search/v2/autocomplete#applications',         via: :get
    match '/search/autocomplete/contracts',     to: 'search/v2/autocomplete#contracts',            via: :get
    match '/search/autocomplete/journey_configs', to: 'search/v2/autocomplete#journey_configs', via: :get
    match '/search/autocomplete/journey_requests', to: 'search/v2/autocomplete#journey_requests', via: :get
    match '/search/autocomplete/journey_request_activities', to: 'search/v2/autocomplete#journey_request_activities', via: :get
    match '/ws/:workspace_id/search/autocomplete/tags', to: 'search/v2/autocomplete#tags',          via: :get
    match '/search/contracts',                  to: 'search/v2/spotlight#contracts',               via: :get
    match '/search/alerts',                     to: 'search/v2/spotlight#alerts',                  via: :get
    match '/search/journeys/requests',                     to: 'search/v2/spotlight#journey_requests',                  via: :get, as: :search_journey_requests

    match '/search/related_solutions/partial/:ticket/solutions_list', to: 'search/v2/solutions#related_solutions_list',  via: :get, constraints: { format: /(html|js)/ }
    match '/search/related_solutions/partial/article_modal', to: 'search/v2/solutions#solution_article_modal',  via: :get, constraints: { format: /(html|js)/ }
    match '/search/related_solutions/ticket/:ticket', to: 'search/v2/solutions#related_solutions',  via: :get, constraints: { format: /(html|js|json)/ }
    match '/search/search_solutions/ticket/:ticket',  to: 'search/v2/solutions#search_solutions',   via: :get, constraints: { format: /(html|js|json)/ }
    match '/search/tickets/filter/:search_field',     to: 'search/v2/tickets#index',                via: :post

    match '/support/search',                                       to: 'support/search_v2/suggest#all',                 via: :get
    match '/support/search/tickets',                               to: 'support/search_v2/spotlight#tickets',           via: :get
    match '/support/search/archived_tickets',                      to: 'support/search_v2/spotlight#archived_tickets',  via: :get
    match '/support/search/changes',                               to: 'support/search_v2/spotlight#changes',           via: :get
    match '/support/search/solutions',                             to: 'support/search_v2/spotlight#solutions',         via: :get
    match '/support/search/catalog_items',                         to: 'support/search_v2/spotlight#catalog_items',     via: :get
    # match '/support/search/articles/:article_id/related_articles', to: 'support/search_v2/solutions#related_articles',  via: :get
    match '/support/search/journeys/requests',                         to: 'support/search_v2/spotlight#journey_requests',     via: :get, as: :support_search_journey_requests
    match '/search/autocomplete/users_and_groups', to: 'search/v2/autocomplete#users_and_groups', via: :get
    match '/search/autocomplete/agents_and_agent_groups',   to: 'search/v2/autocomplete#agents_and_agent_groups',          via: :get
    match '/search/autocomplete/agent_groups', to: 'search/v2/autocomplete#agent_groups', via: :get
    match '/search/autocomplete/cabs', to: 'search/v2/autocomplete#cabs', via: :get
    match '/search/autocomplete/custom_objects', to: 'search/v2/autocomplete#custom_objects', via: :get
    match '/search/autocomplete/catalog_items', to: 'search/v2/autocomplete#catalog_items', via: :get
    match '/search/autocomplete/catalog_item_categories', to: 'search/v2/autocomplete#catalog_item_categories', via: :get
    match '/search/purchase_orders',                                to: 'search/v2/spotlight#purchase_orders',          via: :get
    match '/search/requested_documents',                            to: 'search/v2/spotlight#requested_documents',      via: :get
  end

  root :to => 'home#index'

  match '/images/helpdesk/attachments/:id(/:style(.:format))' => 'helpdesk/attachments#show', :via => :get, as: :attachment_image
  match '/inline/attachment' => "helpdesk/inline_attachments#get_url", via: :get
  match '/javascripts/:action.:format' => 'javascripts#index', via: :get
  resources :authorizations
  match '/google_sync' => 'authorizations#sync', as: :google_sync, via: :get
  match '/auth/yammer/callback' => 'integrations/yammer#callback_yammer', via: :get
  match '/auth/google_login/callback' => 'google_login#create_account_from_google', via: :get
  match '/auth/google_gadget_oauth2/callback' => 'google_login#create_account_from_google', as: :gadget_callback, via: :get
  match '/auth/quickbooks_oauth2/callback' => 'omniauth_callbacks#complete', provider: 'quickbooks', via: :get
  match '/auth/onedrive/callback' => 'omniauth_callbacks#attachment_callback', provider: 'onedrive', via: :get

  get '/auth/:provider/callback', controller: 'omniauth_callbacks', action: 'complete', constraints: { provider: /(workflow_max)|(freshbooks)|(gmail)|(outlook)|(chrome-connector)|(msteams)|(office365)|(salesforce)|(slack)/ }
  get '/install-app' => 'mobile/settings#install_app'
  get '/get_qr_code' => 'mobile/settings#get_qr_code'

  get 'api/v2/email_configs', controller: 'api_email_configs', action: 'index'


  match '/auth/:provider/callback' => 'authorizations#create', via: :get
  match '/oauth2callback' => 'authorizations#create', as: :calender, provider: 'google_oauth2', via: :get
  match '/auth/failure' => 'authorizations#failure', as: :failure, via: :get

  match '/scheduled_task/loaner_reminder', via: :post
  match '/scheduled_task/approval_reminder', via: :post

  # To be removed after changes are done in chat bot side.
  match '/chat_bot/catalog_items', to: 'chat_bot/catalog/items#search_items', via: :get
  match '/chat_bot/solution_articles', to: 'chat_bot/solutions#search_articles', via: :get
  match '/chat_bot/create_ticket', to: 'chat_bot/tickets#create', via: :post

  namespace :chat_bot do
    resources :tickets, only: [:show, :create] do
      collection do
        get :filter
      end
    end
    resources :solutions, only: [] do
      collection do
        get :search_articles
      end
    end
    namespace :catalog do
      resources :items, only: [] do
        collection do
          get :search_items
          get :popular_services
        end
      end
    end
  end

  scope '/alert_management' do
    resources :tickets, controller: 'ams/tickets', only: [:create, :update]
  end

  # used for email notifications redactor
  resources :solutions_uploaded_images, :only => [:index, :create]  do
    collection do
      post :create_file
    end
  end

  resources :tickets_uploaded_images, :only => :create do
    collection do
      post :create_file
    end
  end

  resources :ticket_templates_uploaded_images, :only => :create do
    collection do
      post :create_file
    end
  end

  # agents import
  scope 'imports/agent', module: :agents_import, as: :agents_import do
    get :csv, path: ''
    post :map_fields
    post :import_data
  end

  # contacts and companies import
  resources :customers_import do
    collection do
      post :create
    end
  end
  get '/imports/:type' => 'customers_import#csv'
  post '/imports/:type/map_fields' => 'customers_import#map_fields'

  resources :contact_import do
    collection do
      get :csv
      get :google
    end
  end

  resources :health_check

  # resources :customers do
  #   member do
  #     post :quick
  #     get :sla_policies
  #   end
  #   collection do
  #     delete :destroy
  #     post :quick
  #   end
  #   resources :time_sheets, :controller=>'helpdesk/time_sheets'
  # end

  # resources :companies do
  #   member do
  #     post :quick
  #     get :sla_policies
  #     post :create_company
  #     put :update_company
  #     put :update_notes
  #   end
  #   collection do
  #     delete :destroy
  #     post :quick
  #     post :create_company
  #     get :configure_export
  #     post :export_csv
  #   end
  #   resources :time_sheets, :controller=>'helpdesk/time_sheets'
  # end

  # match '/customers/filter/:state/*letter' => 'customers#index'
  # match '/companies/filter/:state/*letter', :controller => 'companies', :action => 'index'

  # contact routes can be deprecated once we stop receiving genuine customer requests
  # get '/contacts' => 'contacts#index'

  # deprecate once mobile has moved to /itil/requesters
  resources :contacts, only: [:show, :create, :destroy] do
    # collection do
    #   get :contact_email
    #   get :autocomplete
    #   post :configure_export
    #   get :show
    #   post :export_csv
    #   get :verify_email
    #   put :make_agent
    #   post :unblock
    #   post :restore
    #   post :create_contact
    #   get :configure_export
    #   post :export_csv
    # end

    member do
      # get :hover_card
      # get :hover_card_in_new_tab
      put :restore
      # post :quick_customer
      # post :quick_contact_with_company
      # put :make_agent
      # put :make_occasional_agent
      # put :verify_email
      # get :unblock
      # post :create_contact
      # get :change_password
      # put :update_password
      # put :update_contact
      # put :update_description_and_tags
    end
    # resources :contact_merge do
    #   collection do
    #     get :search
    #   end
    # end
  end
  get '/contacts/filter/:state(/*letter)' => 'contacts#index'

  resources :contact_merge do
    collection do
      get :search
      post :new
      post :confirm
      post :complete
      post :merge
    end
  end

  resources :groups do
    collection do
      get :fetch_groups
    end
  end

  group_routes = proc do
    scope :admin do
      resources :agent_groups, controller: 'groups' do
        collection do
          get :fetch_groups
        end
      end
    end
  end

  group_routes.call()

  resources :user_emails do
    member do
      get :make_primary
    end
    collection do
      put :send_verification
    end
  end

  resources :profiles do
    collection do
      post :reset_api_key
      put :notification_read
      post :create_delegate
      put :update_delegate
      delete :destroy_delegate
      get :apps
    end
    member do
      post :change_password
    end
    resources :user_emails do

      member do
        get :make_primary
        put :send_verification
      end
    end
  end

  resources :agents do
    collection do
      put  :create_multiple_items
      get  :info_for_node
      post :export_csv
      get :fields
      post :save_freshchat_restore_id
    end
    member do
      put :toggle_shortcuts
      put :toggle_accessibility
      put 'toggle-work-schedule-banner'
      put :toggle_dew_migration_banner
      get :convert_to_user
      get :clone
      put :reset_password
      put :convert_to_contact
      post :toggle_availability
      get :api_key
      get :assigned_to_count
      post :unresolved_filter
      post :forget
      post :toggle_opt_out_of_analytics
      put :reactivate
      put :update_scoreboard_level
    end
    resources :time_sheets
  end

  get '/agents/filter/:state(/*letter)' => 'agents#index'
  get '/logout' => 'user_sessions#destroy', as: :logout
  get '/oauth/googlegadget' => 'user_sessions#oauth_google_gadget'
  get '/opensocial/google' => 'user_sessions#opensocial_google'
  get '/authdone/google' => 'user_sessions#google_auth_completed'
  get '/login' => 'user_sessions#new', as: :login
  get '/login/sso' => 'user_sessions#sso_login', as: :sso_login
  post '/login/saml' => 'user_sessions#saml_login', as: :saml_login
  get '/login/normal' => 'user_sessions#new', as: :login_normal, constraints: lambda {|req| req.format == :html }
  get '/signup_complete/:token' => 'user_sessions#signup_complete', as: :signup_complete
  get '/download_file/:source/:token' => 'admin/data_export#download', as: :download_file

  resources :msp_dashboard, :only => [:index] do
    collection do
      get :accounts
      get :summary
    end
  end

  resources :users do
    collection do
      get :revert_identity
      get :business_rules_user_details
      post :evaluate_br_conditions
    end
    member do
      delete :delete_avatar
      put :block
      get :assume_identity
      get :profile_image
      get :profile_image_no_blank
      post :disable_banner
      put :portal_preference
    end
  end

  resource :user_session

  get '/register/:activation_code' => 'activations#new', as: :register
  get 'register_new_email/:activation_code' => 'activations#new_email', as: :register_new_email
  patch '/activate/:perishable_token' => 'activations#create', as: :activate


  resources :home, :only => :index

  resources :email_service, :only =>[:new, :create]
  post '/email/validate_domain' => 'email_service#validate_domain', as: :validate_domain
  match '/email/account_details' => 'email_service#account_details', as: :account_details, via: :post


  resources :sso do
    collection do
      get :login
      get :google_login
      get :oauth_yammer
      post :mobile_sso_login
      get :existing_freshid_session
    end
  end

  resource :account_configuration

  get '/integrations/applications/oauth_install/pagerduty' => 'integrations/pagerduty#edit_configuration'

  namespace :integrations do
    resources :installed_applications do
      member do
        patch :install
        delete :uninstall
      end
    end

    resources :applications, :only => [:index, :show] do
      collection do
        post :oauth_install
        post :feature_request
      end
    end

    resources :fresh_plugs, :only => [:index] do
      collection do
        post :oauth_install
        post :feature_request
      end
    end

    resources :integrated_resources do
      collection do
        delete :delete
        get :fetch_remote_integration_id
      end
      member do
        post :create
      end
    end

    resources :google_accounts do
      member do
        get :edit
        delete :delete
        put :update
        put :import_contacts
      end
      collection do
        post :update
        get :edit
      end
    end



    resources :gmail_gadgets do
      collection do
        get :spec
      end
    end

    post '/jira_issue/unlink' => 'jira_issue#unlink'
    post 'jira_issue/destroy' => 'jira_issue#destroy'
    post 'jira_issue/update' => 'jira_issue#update'

    resources :jira_issue do
      collection do
        get :get_issue_types
        post :notify
        get :register
        post :get_status
        post :fetch_jira_projects_issues #todo : check this route action
      end
      member do
        post :create

      end

    end

    resources :pivotal_tracker do
      collection do
        get :tickets
        post :pivotal_updates
        post :update_config
      end
    end

    resources :user_credentials do
      collection do
        post :oauth_install
      end
    end

    resources :logmein do
      collection do
        post :rescue_session
        put :update_pincode
        get :refresh_session
        get :tech_console
        get :authcode
      end
    end

    namespace :cti_admin do
      get :edit
      put :install_or_update
    end

    namespace :cti do
      resources :customer_details do
        collection do
          get :fetch
          post :create_note
          post :create_ticket
          post :verify_session
          get :ameyo_session
        end
      end
      namespace :screen_pop do
        post :click_to_dial
      end
    end

    resources :box do
      collection do
        get :choose
      end
    end

    namespace :quickbooks do
      get :render_success
    end

    namespace :slack_v2 do
      get :oauth
      get :new
      post :install
      get :edit
      put :update
      post :create_ticket
      get :add_slack_agent
    end

    namespace :zoom do
      get :oauth
      get :install # called via redirect_url, hence defined as GET
      delete :uninstall
    end

    namespace :sugarcrm do
      post :renew_session_id
      post :check_session_id
    end

    resources :marketplace_apps, :only => [:edit] do
      member do
        post :install
        delete :uninstall
      end
    end

    get '/refresh_access_token/:app_name' => 'oauth_util#get_access_token', as: :oauth_action
    get '/applications/oauth_install/:id' => 'applications#oauth_install', as: :app_oauth_install
    get '/user_credentials/oauth_install/:id' => 'user_credentials#oauth_install', as: :custom_install_user
    get 'install/:app' => 'oauth#authenticate', as: :oauth

  end

  post '/http_request_proxy/fetch', controller: 'http_request_proxy', action: 'fetch', as: :http_proxy
  post '/mkp/data-pipe.:format', controller: 'integrations/data_pipe', action: 'router', as: :data_pipe

  esm_common_routes = proc do
    namespace :admin do
      namespace :layout, path: '' do
        get :audit_logs
      end
      resources :home, only: :index do
        collection do
          get :settings
        end
      end

      namespace :catalog do
        resources :items, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm) do
          collection do
            get :fetch_catalog_items
            get :view_categories
          end
        end
        resources :categories do
          collection do
            put :categories_reorder
            put :reorder
            put :update
            delete :destroy
            get :view_categories
          end
          member do
            get :children
            put :child_categories_reorder
            get :view_child_categories
          end
          member do
            get :children
          end
        end
      end

      resources :sandbox, :controller => 'sandbox', :only => :index do
        collection do
          get :diff
          post :create
          post :sync
          delete :destroy
          post :resync
          post :resolve_conflict
        end
        member do
          get :sync_diff
        end
      end

      resources :gamification do
        collection do
          post :toggle
          get :quests
          put :update_game
        end
      end

      resources :quests do
        member do
          put :toggle
        end
      end

      workflow_routes = proc do |item|
        resources "#{item}_automators".to_sym, :controller => "#{item}_workflows".to_sym, :except => [:new] do
          collection do
            get :reorder
            put :reorder_list
            get :check_name
            get :fetch_mod_custom_fields if :ticket == item || :application_user == item
            get :nodes_data
            post '/create-workload-workflow', action: 'create_workload_workflow' if %i[ticket problem change release task].include?(item)
          end
          member do
            get :node_info
            get :store_data
            get :journey_metadata
            post :clone_workflow
            post :create_version
            patch :activate_deactivate
            put :publish
            put :node
            put :event
            put :subflow_def
            put :delete_node
            put :delete_event
            put :toggle_condition
            put :create_special_node
            put :delete_special_node
            post :create_slack_v2_workflow if :ticket == item
            post :create_pagerduty_workflow if :ticket == item
            post :app_action_response
            post :test_app_action
            post :test_expr_action
            post :reader_preview
          end
        end
      end

      workflow_routes.call(:ticket)
      workflow_routes.call(:problem)
      workflow_routes.call(:change)
      workflow_routes.call(:release)
      workflow_routes.call(:asset)
      workflow_routes.call(:task)
      workflow_routes.call(:application_user)

      resources :automators, :controller => :workflows, :only => [:index] do
        collection do
          get :reorder
          post :collect_placeholders
        end
      end

      resources :email_configs do
        collection do
          get :existing_email
          put :personalized_email_enable
          put :personalized_email_disable
          put :reply_to_email_enable
          put :reply_to_email_disable
          put :toggle_disable_agent_forward
          put :toggle_email_spam_enabled
          post :validate_mailbox_details
        end
        member do
          put :make_primary
          put :deliver_verification
          put :test_email
        end
      end

      resources :account_additional_settings do
        collection do
          put :update
          get :assign_bcc_email
        end
      end

      resources :form_templates, only: :index

      resources :business_calendars do
        collection do
          post :create
          post :holidays_list
          post :holidays
          get :filter_component_source_data
          put :reorder
        end
      end

      namespace :layout, path: '' do
        get :closure_rules
      end

      resources :supervisor_rules do
        collection do
          put :reorder
        end
        member do
          patch :activate_deactivate
          get :clone_rule
        end
      end
      resources :change_management, only: [:index, :show, :edit]
      resources :priority_matrices do
        collection do
          post :toggle_feature
          post :toggle_auto_ticket_impact_feature
        end
      end
    end
  end

  namespace :admin do
    resources :account_additional_settings do
      collection do
        get :assign_bcc_email
        put :update
        put :update_font
        put :toggle_analytics
        put :save_account_info
        post :demo_email
      end
      member do
        put :update
        get :assign_bcc_email
      end
    end
  end

  esm_common_routes.call()

  sa_common_routes = proc do
    resources :scenario_automations, controller: 'helpdesk/scenario_automations' do
      member do
        get :clone
      end
      collection do
        get :search
        get :recent
      end
    end
  end


  email_notification_routes = proc do
    resources :email_notifications, controller: 'itil/email_notifications' do
      collection do
        post :module_notification
      end
      member do
        put :toggle
        put :update_agents
      end
    end
    get '/email_notifications/:id/edit/:type' => 'itil/email_notifications#edit', as: :edit_notification
  end

  scope :itil do
    email_notification_routes.call()
  end

  tag_common_routes = proc do
    resources :tag_uses, controller: 'helpdesk/tag_uses'
    resources :tags, controller: 'helpdesk/tags' do
      collection do
        get :autocomplete
        delete :remove_tag
        put :rename_tags
        put :merge_tags
      end
    end
  end

  canned_common_routes = proc do
    scope :canned_responses do
      resources :folders, controller: 'helpdesk/canned_responses/folders' do
        collection do
          get :edit
        end
        resources :responses, controller: 'helpdesk/canned_responses/responses' do
          collection do
            delete :delete_multiple
            put :update_folder
          end
          member do
            get :delete_shared_attachments
            post :delete_shared_attachments
          end
        end
      end
    end
  end

  admin_day_pass_routes = proc do
    resources :day_passes, controller: 'admin/day_passes', path: 'admin/day-passes', only: [:index, :update] do
      collection do
        post :update
        put 'buy-now', action: :buy_now
        put 'toggle-auto-recharge', action: :toggle_auto_recharge
        get :activities
        get 'export-activities', action: :export_activities
      end
    end
  end

  scope :helpdesk do
    sa_common_routes.call()
    canned_common_routes.call()
    tag_common_routes.call()
  end

  new_admin_namespace_common_routes = proc do
    scope :admin do
      tag_common_routes.call()
      email_notification_routes.call()
      sa_common_routes.call()
      canned_common_routes.call()
    end
  end

  namespace :admin do

          resources :helpdesk_rebranding, path: 'helpdesk-rebranding', only: :index, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm)

    namespace :layout, path: '' do
      get :audit_logs
    end

    namespace :adhoc_tasks do
      post :seed_back_to_work_data
      post :destroy_back_to_work_data
    end

    resources :employee_onboarding, :only => [:index] do
      collection do
        get :fetch_catalog
      end
    end

    resources :employee_offboarding, :only => [:index] do
      collection do
        get :generic_form_builder
      end
    end

    resources :onboarding_templates, except: :show

    resources :team_huddle do
      collection do
        post :toggle
      end
    end

    resources :user_fields,as: :contact_fields,controller: :contact_fields, :only => :index do
      collection do
        put :update
      end
    end

    resources :department_fields, :only => :index do
      collection do
        put :update
      end
    end

    resources :day_passes, :only => [:index, :update] do
      member do
        put :buy_now
        put :toggle_auto_recharge
      end
      collection do
        post :update
        put :buy_now
        put :toggle_auto_recharge
      end
    end

          resources :widget_config, only: :index, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm) do
      collection do
        put :settings
      end
    end

    resources :email_configs do
      collection do
        get :existing_email
        put :personalized_email_enable
        put :personalized_email_disable
        put :reply_to_email_enable
        put :reply_to_email_disable
        put :toggle_disable_agent_forward
        put :toggle_email_spam_enabled
        post :validate_mailbox_details
      end
      member do
        put :make_primary
        put :deliver_verification
        put :test_email
      end
    end
    get '/register_email/:activation_code' => 'email_configs#register_email', as: :register_email
    resources :getting_started do
      collection do
        get :onboarding_template
        get :onboarding_progress
        get :get_started_progress
        get :load_ws_onboarding_modal
        post :progress, to: 'getting_started#save_progress'
        get :progress
      end
    end

    resources :security do
      member do
        put :update
      end
    end

    # admin service desk settings New UI custom route
    get 'servicedesk-settings', to: 'security#index', as: :servicedesk_settings

    resources :data_export do
      collection do
        post :export
      end
    end

    resources :portal, :only => [:index, :update] do
      resource :template do
        collection do
          get :show
          put :update
          put :soft_reset
          put :restore_default
          get :publish
          get :clear_preview
          post 'try-it-out', action: :try_it_out
        end

        resources :pages do
          member do
            get :edit_by_page_type
            put :soft_reset
          end
        end
      end
    end

    resources :gamification do
      collection do
        post :toggle
        get :quests
        put :update_game
      end
    end

    resources :quests do
      member do
        put :toggle
      end
    end

    resources :email_commands_setting do
      member do
        put :update
      end
    end

    resources :roles do
      collection do
         get :get_users_list
      end
      member do
        get :clone
      end
    end

    resources :mailboxes

    resources :dynamic_notification_templates do
      collection do
        put :update
      end
    end

          resources :email_commands_settings, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm) do
      collection do
        get :index
        put :update
      end
    end

    #to be removed during GA
    post 'automator/feedback' => 'workflows#gwe_feedback'

    post 'automator/orch_center_feedback' => 'workflows#orch_center_feedback'
    post 'workflows/validate_v1_url' => 'workflows#validate_v1_url'
    # Marketplace
    namespace :marketplace do
      resources :extensions, :only => [:index] do
        collection do
          get :custom_apps
          get :search
          get :auto_suggest
          get '/:extension_id', :action => :show, :as => 'show'
          scope '/:extension_id' do
            get :payment_info
          end
        end
      end

      namespace :installed_extensions do
        scope ':extension_id/:version_id' do
          get :new_configs
          get :edit_configs
          get :oauth_callback
          get :edit_oauth_configs
          get :iframe_configs
          get :oauth_install
          get :new_oauth_iparams
          get :edit_oauth_iparams
        end
        scope ':extension_id' do
          post :install
          put :reinstall
          delete :uninstall
          put :enable
          put :disable
          put :update_config
        end
        scope ':installed_extension_id' do
          get :app_status
        end
      end
    end

    namespace :integrations do
      resources :freshplugs, :except => [:index, :show] do
        member do
          put :enable
          put :disable
        end
        collection do
          post :custom_widget_preview
        end
      end
    end

    resources :change_management, only: [:index, :show, :edit]

    namespace :project_management do
      resources :collaboration, only: :index do
        collection do
          get :setup
        end
      end
    end

  end

  namespace :search do

  # Search v2 agent controller routes
    namespace :v2 do
      resources :spotlight, only: [:all, :tickets, :requesters, :problems, :changes, :releases, :alerts] do
        collection do
          get :all
          get :tickets
          get :requesters
          get :solutions
          get :problems
          get :changes
          get :releases
          get :ticket_filters
          get :alert_filters
          get :device_filters
          get :asset_filters
          get :resource_filters
          get :software_component_filters
          get :business_service_filters
          get :application_group_filters
          get :application_component_filters
          get :alerts
        end
      end
      resources :solutions, :only => [:related_solutions, :search_solutions]
    end

    resources :home, only: :index

    resources :autocomplete do
      collection do
        get :tags
        get :itil_agents
        get :itil_requesters
        get :project_users
        get :all_users
        get :applications
        get :contracts
      end
    end
  end

  get '/search/all' => 'search/home#index'

  namespace :reports do
    resources :helpdesk_glance_reports, controller: :helpdesk_glance_reports do
      collection do
        post :generate
        post :generate_pdf
        post :send_report_email
        post :fetch_activity_ajax
        post :fetch_metrics
      end
    end

    resources :contact_import do
      collection do
        post :create
      end
    end

    resources :analysis_reports, controller: :helpdesk_load_analysis do
      collection do
        post :generate
        post :generate_pdf
        post :send_report_email
      end
    end

    resources :performance_analysis_reports, controller: :helpdesk_performance_analysis do
      collection do
        post :generate
        post :generate_pdf
        post :send_report_email
      end
    end

    resources :agent_glance_reports, controller: :agent_glance_reports do
      collection do
        post :generate
        post :generate_pdf
        post :send_report_email
        post :fetch_activity_ajax
        post :fetch_metrics
      end
    end

    resources :group_glance_reports, controller: :group_glance_reports do
      collection do
        post :generate
        post :generate_pdf
        post :send_report_email
        post :fetch_activity_ajax
        post :fetch_metrics
      end
    end

    resources :department_glance_reports, controller:  :department_glance_reports do
      collection do
        post :generate
        post :generate_pdf
        post :fetch_activity_ajax
        post :fetch_metrics
      end
    end

    resources :authorizations do
      collection do
        get :autocomplete
        get :agent_autocomplete
      end
    end

    resources :agents_comparison_reports, controller: :agents_comparison do
      collection do
        post :generate
        post :generate_pdf
        post :send_report_email
      end
    end

    resources :groups_comparison_reports, controller: :groups_comparison do
      collection do
        post :generate
        post :generate_pdf
        post :send_report_email
      end
    end

    resources :report_filters do
      member do
        post :create
      end
    end
  end

  resources :reports
  post 'reports/report_filters/destroy/:id(.:format)' => "reports/report_filters#destroy"


  resources :timesheet_reports , :controller => 'reports/timesheet_reports' do
    collection do
      post :report_filter
      post :export_csv
      post :generate_pdf
      get :module_status_list
    end
  end
  get 'ws/:workspace_id/search/autocomplete/tags' => 'search/v2/autocomplete#tags'

  get '/activity_reports/helpdesk' => 'reports/helpdesk_reports#index', as: :helpdesk_activity
  get '/activity_reports/helpdesk/generate' => 'reports/helpdesk_reports#generate', as: :helpdesk_activity_generate
  get '/activity_reports/helpdesk/export_to_excel' => 'reports/helpdesk_reports#export_to_excel', as: :helpdesk_activity_export
  get '/gamification/reports' => 'reports/gamification_reports#index', as: :scoreboard_activity
  get '/survey/reports' => 'reports/survey_reports#index', as: :survey_activity
  match '/survey/reports/:category/:view' => 'reports/survey_reports#index', as: :survey_back_to_list, via: [:get, :post]
  get '/survey/reports_list' => 'reports/survey_reports#list', as: :survey_list
  match '/survey/report_details/:entity_id/:category' => 'reports/survey_reports#report_details', as: :survey_detail_report, via: [:get, :post]
  match '/survey/overall_report/:category' => 'reports/survey_reports#report_details', as: :survey_overall_report, via: [:get, :post]
  get '/reports/survey_reports/feedbacks' => 'reports/survey_reports#feedbacks', as: :survey_feedbacks
  post '/reports/survey_reports/refresh_details' => 'reports/survey_reports#refresh_details', as: :survey_refresh_details


  # [GENERAL] - as: :plans needed?
  get '/signup' => 'accounts#plans'
  get '/signup/d/:discount' => 'accounts#plans'
  get '/signup/thanks' => 'accounts#thanks', as: :thanks
  get '/signup/create/:discount' => 'accounts#create', as: :create, discount: nil
  get '/account/portal-preference', to: 'accounts#portal_preference', as: :portal_preference

  resource :account do
    collection do
      put :rebrand
      get :dashboard
      get :thanks
      get :cancel
      get :cancel_popup
      delete :remove_scheduled_subscription
      delete :remove_banner
      post :cancel
      get :canceled
      patch :update_portal_preference
      delete :restore_default
      post :signup_google
      delete :delete_logo
      delete :delete_favicon
      patch :update_languages
      patch :change_url
      patch :change_sub_domain_url
      patch :change_account_name
    end
    member do
      post :yir_upgrade_request
    end
  end

  get '/admin/manage_languages' => 'accounts#manage_languages', as: :manage_languages
  get '/admin/module_name_customization' => 'accounts#module_name_customization', as: :module_name_customization

  resource :accounts do
    collection do
      post :new_signup_free
      post :email_only_signup
    end
  end

  get '/signup/:plan/:discount' => 'accounts#new', plan: nil, discount: nil
  get '/account/forgot' => 'user_sessions#forgot', as: :forgot_password
  get '/account/reset/:token' => 'user_sessions#reset', as: :reset_password
  # [TECH_DEBT] - change to get after IOS updates to get
  match '/search_user_domain(.:format)' => 'domain_search#locate_domain', as: :search_domain, via: [:get, :post]

  namespace :channel do
    namespace :phone do
      resources :search, only: [] do
        collection do
          get :tickets
          get :requesters
        end
      end
    end
  end


  namespace :helpdesk do

    resources :authorizations do
      collection do
        get :autocomplete
        get :company_autocomplete
        get :agent_autocomplete
        get :requester_autocomplete
        get :department_autocomplete
      end
    end

    resources :tickets, only: [] do
      resources :surveys do
        collection do
          get :results
          post :rate
        end
      end

      resources :leaderboard, :only => [ :mini_list, :agents, :groups ] do
        collection do
          get :mini_list
          get :agents
          get :groups
        end
      end

      resources :quests, :only => [ :active, :index, :unachieved ] do
        collection do
          get :active
          get :unachieved
        end
      end
    end

    get 'leaderboard/group_agents/:id', controller: 'leaderboard', action: 'group_agents', as: 'leaderboard_group_users'

    resources :leaderboard, :only => [:mini_list, :agents, :groups] do
      collection do
        get :mini_list
        get :agents
        get :groups
      end
    end

    resources :quests, :only => [:active, :index, :unachieved] do
      collection do
        get :active
        get :unachieved
      end
    end

    resources :notes

    resources :ca_folders

    resources :canned_responses do
      collection do
        get :search
        get :folders
      end
    end

    get 'canned_responses/partial/responses_list' => 'canned_responses#canned_responses_list'
    get 'canned_responses/partial/details_modal' => 'canned_responses#canned_details_modal'
    get 'canned_responses/show/:id(.:format)' => 'canned_responses#show'
    # this can't be get because it overrides canned_responses resources definition
    post 'canned_responses/show' => 'canned_responses#show'
    get 'canned_responses/index/:id(.:format)' => 'canned_responses#index'


    namespace :dashboard do
      get :activity_list
      get :custom_dashboard_activities
      get :latest_activities
      get :latest_summary
    end

    get '/tags/:id/*filters' => 'tags#show', as: :filter_tag_tickets
    get '/tickets/filter/tags' => 'tags#index', as: :filter_tickets
    get '/dashboard', controller: 'custom_dashboards', action: 'show', as: :formatted_dashboard
    get '', to: redirect('/helpdesk/dashboard'), as: :dashboard


    get '/agent-status' => 'dashboard#agent_status'

    resources :articles do
      collection do
        get :autocomplete
      end
    end

    resources :attachments do
      member do
        delete :unlink_shared
        get :text_content
      end
    end

    resources :cloud_files


    resources :autocomplete do
      collection do
        get :requester
      end
    end

    resources :commons, only: [] do
      collection do
        get 'group_agents/(:id)', action: 'group_agents'
        get 'workspace_groups/(:id)', action: 'workspace_groups'
      end
    end


  end
  get '/helpdesk/scenario_automations/tab/:current_tab', controller: 'helpdesk/scenario_automations', action: 'index'
  get '/ws/:workspace_id/admin/scenario_automations/tab/:current_tab', constraints: { workspace_id: /\d+/ }, controller: 'helpdesk/scenario_automations', action: 'index'
  get '/helpdesk/csat_response/:id', controller: 'helpdesk/csat_response', action: 'show'

  get '/helpdesk/custom_dashboard', to: redirect('/helpdesk/dashboard')
  get '/helpdesk/custom_dashboard/announcement/:id', controller: 'helpdesk/custom_dashboards', action: 'announcement'

  resources :api_webhooks, :path => 'webhooks/subscription'

  namespace :solution do
    resources :categories,  except: [:new, :edit] do

      resources :folders, only: [:show, :create, :update, :destroy] do

        resources :articles, only: [:show, :update, :create] do
          member do
            delete :destroy
          end
        end
      end
    end

    resources :articles, only: [:show, :create, :destroy]
  end

  match 'accounts/create_account_google' => 'accounts#create_account_google', :via => :put
  resources :aloha_signup, controller: 'aloha_signup', only: [:create]
  resources :google_signup, :controller => 'google_signup' do
    collection do
      put :associate_local_to_google
      put :associate_google_account
    end
  end

  get '/support/theme.:format' => 'theme/support#index'
  get '/support_v2/theme.:format' => 'theme/support_v2#index'
  get '/support/theme_rtl.:format' => 'theme/support_rtl#index'
  get '/support_v2/theme_rtl.:format' => 'theme/support_v2_rtl#index'
  get '/mobile/theme.:format' => 'theme/mobile#index'
  get '/mobile/theme_rtl.:format' => 'theme/mobile_rtl#index'
  get '/helpdesk/theme.:format' => 'theme/helpdesk#index'


  post 'fd_integration/catalog/items/:id/find_availability', controller: 'fd_integration', action: 'find_availability'
  get '/fd_integration/location_hierarchy', controller: 'fd_integration', action: 'location_hierarchy'
  get '/fd_integration/business_rules_user_details', controller: 'fd_integration', action: 'business_rules_user_details'
  get '/fd_integration/lookup_choices', controller: 'fd_integration', action: 'lookup_choices'

  # what's this for?
  namespace :anonymous do
    resources :requests
  end

  namespace :public do
    resources :approvals do
      member do
        put :process_approval
        put :remove_approval
        get :load_remark
        put :remove_remark
      end
      collection do
        put :bulk_update
      end
    end
    resources :onboarding, only: [] do
      collection do
        put :submit_response
        get :get_details
        get :fetch_catalog_item_fields
      end
    end
    resources :fid_migration, only: [] do
      collection do
        get :config_success
      end
    end
  end

  namespace :mobile do

    resources :automations, :only => :index
    namespace :settings do
      get :mobile_login
      get :mobile_pre_loader
      get :deliver_activation_instructions
      get :mobile_configurations
      get :mobile_configurations_v2
      get :email_template
      get :mobile_filter_count
      post :mobile_login
      post :consume_daypass
      get :daypass
    end
    resources :todo , :only => {} do
      collection do
        get :todo_list
        get :todo_count
        get :overdue_list
        get :overdue_count
      end
    end
  end

  namespace :notification do
    resources :product_notification, :only => :index
  end

  get '/google/login' => 'google_login#portal_login'
  get '/gadget/login' => 'google_login#google_gadget_login'
  get '/all_agents' => 'agents#list'
  get '/download_file/:source/:token', controller: 'admin/data_export', action: 'download'

# NON-LIVE

  constraints(subdomain: AppConfig[:non_live_supreme_endpoint][PodConfig['CURRENT_POD']])  do
    namespace :supreme do
      resources :code_console, :only => :none do
        collection do
          post :execute_code
        end
      end
    end

    namespace :fdadmin, name_prefix: "fdadmin_", path_prefix: nil do
      namespace :colour_move do
        post :move_jobs
        post :move_jobs_multiple
      end
      post 'update_cache_migration', to: 'app_cache_update_migration#update_cache_migration'
    end
  end

# LIVE

  namespace :supreme do
    resources :sql_console, only: :none do
      collection do
        get :execute_query
      end
    end
    resources :code_console, :only => :none do
      collection do
        post :execute_code
        get :get_shards
      end
    end
  end

  constraints(lambda {|req| FreshopsSubdomains.include?(req.subdomains.first) }) do
    namespace :fdadmin, :name_prefix => "fdadmin_", :path_prefix => nil do
      namespace :fsbot do
        post :automate
        post :global_endpoint
      end
      namespace :colour_move do
        post :move_jobs
        post :move_jobs_multiple
      end
      resources :subscriptions, :only => [:none] do
        collection do
          get :display_subscribers
          get :account_subscription_info
          get :customer_summary
          get :customers
        end
      end

      resources :subscription_announcements, only: [:index, :create] do
        collection do
          get :get_announcement_obj
          patch :update
          delete :destroy
        end
      end

      resources :subscription_events do
        collection do
          get :custom_month
          get :export_to_csv
          get :current_month_summary
        end
      end

      namespace :spam_watch do
        get :spam_details
        put :internal_whitelist
        put :block_user
        put :unblock_user
        put :hard_block
        put :spam_user
        put :unspam_user
      end

      resources :accounts, only: :show do
        collection do
          put :add_day_passes
          post :change_api_limit
          post :change_api_v2_limit
          post :change_currency
          post :add_flag
          post :toggle_banner
          post :blacklist_bg
          post :update_sidekiq_slow
          put :disable_dispatchr
          post :remove_flag
          put :enable_outgoing_email
          put :block_outgoing_email
          put :unblock_account_outgoing
          post :temporary_whitelist
          put  :add_feature
          post :toggle_banner
          put :change_domain_url
          get :single_sign_on
          get :addons_list
          put :change_account_name
          put :unblock_account
          put :remove_feature
          put :whitelist
          put :block_account
          get :multi_acc_msp_summary
          get :fetch_agents_and_invoice_emails
          put 'toggle-premium-support'
          post :auto_recharge
          get :show_domain
          post :update_account_shoryuken_queues
          get :show_account_shoryuken_queues
        end
      end

      resources :account_tools, :only => :index do
        collection do
          put :update_global_blacklist_ips
          put :remove_blacklisted_ip
          get :check_whitelisted_ip
          get :get_whitelisted_ips
          put :whitelist_ip
          get :check_blacklist_ip
          put :remove_whitelist_ip
          get :get_reserved_domains
          put :add_reserved_domain
          put :add_domain_reset_cache
          put :add_whitelist_contact_import
          put :add_whitelist_rate_limiting
          put :unblock_domain_for_signup
          put :reset_failed_login
          get :get_import_types
          put :remove_data_import_for_user
          post :update_sidekiq_slow_queue
          post :update_sidekiq_block_queue
          get :freshid_v2_migration_summary
          post :mail_freshid_v2_migration_data
          post :org_v2_unmigrated_accounts_count
          get :fluffy_api_rules
          post :update_fluffy_api_rules
          post :update_account_whitelist_domains
          post :update_spam_domain
          post :whitelist_account
          post :whitelist_user
          get :adhoc_sidekiq_queues
          get :validate_queue
          post :update_adhoc_sidekiq_config
          post :delete_adhoc_sidekiq_config
          post :enable_erm_flags_all_accounts
          get :fetch_flags_enabled_on_signups
          post :run_migrations
          get :list_migration_jid
          post :kill_migrations
          get :get_lhm_migration_stats
          post :initiate_populator
          post :remove_job_busy_set
          get :get_certificate
          post :generate_cname
          post :create_certificate
          post :delete_certificate
          post :update_shoryuken_queues
          get :show_shoryuken_queues
          post :test_bed_exporter
          post :test_bed_importer
          get :test_bed_importer_account_status
        end
      end

      unless Rails.env.production?
        resources :internal_staging_bots, only: [:none] do
          collection do
            post :fs_db_migrate
          end
        end
      end

      resources :manage_users do
        collection do
         post :add_whitelisted_user_id
         get :get_whitelisted_users
         delete :remove_whitelisted_user_id
         post :sync_admin_user
        end
      end

      resources :scheduled_jobs,:only => :index do
        collection do
          post :destroy_feature_data
          post :task_remainders
          post :journey_task_unassigned
          post :journey_task_reminder
          post :multi_account_msp_digest
          post :clear_central_backup_queue
          post :purge_spam_and_deleted_tickets
          post :archive_tickets
          post :purge_deleted_pcr
          post :purge_records
          post :clock_works
          post :article_review_date_reminder
          post :disable_freshworks_support_mode
          post :freddy_copilot_license_usage_email
          post :va_activation_reminder
          post :ai_agent_activation_reminder
          post :purchase_order_overdue_notification
          post :probe_reports
          post :delegate_deletion
          post :post_to_yammer
          post :clear_portal_cache
          post :send_announcement_email
          post :delete_pir
          post :itil_scheduler
          post :requested_items_es_update
          post :clear_account_data
          post :check_freshrelease_notifications
          post :saas_sqs_poller
          post :saas_users_cleanup
          post :ssl_status_poller
          post :delete_workspace
          post :clear_saas_addon_trial
          post :managed_assets_count_sync
          post :purge_old_helpdesk_activities
          post :cloud_discovery_sqs_poller
          post :cloud_sync_sqs_poller
          post :cab_reminder
          post :account_cancel
          post :rotate_d42_certificates
          post :slack_reminder
          post :sandbox_destroy
          post :destroy_cloned_instance
          post :sandbox_destroy_notify
          post :poll_sqs_dead_set_queue
          post :webhook_jobs_trigger
          post :forget_user
          post :scheduled_workflow_trigger
          post :execute_timer_workflow
          post :initiate_explore_plan_sync
          post :cmdb_applications_sync
          post :update_app_users_and_installations_usage
          post :rollback_upgraded_trial_subscription
          post :trial_subscription_expiry_reminder
          post :msteams_oauth_v2_authorize_notification
          post :inactive_probe_report
          post :api_v1_deprecation_admin_notification
          post :rollback_subscription_trials
          post :subscription_trials_notification
          post :api_v1_blocking_notification
          post :remove_forget_user_slow_queue
          post :check_forger_user_load
          post :purge_deleted_workflows
          post :toggle_agent_availability
          post :schedule_sandbox_timeout
          post :start_time_off_availability_update
          post :end_time_off_availability_update
          post :delete_cloudflare_record
          post :execute_loop_workflow_callback
          post :dst_transition_timescore_update
          post :dst_schedule_seed
        end
      end

      resources :central_webhook, only: [] do
        collection do
          post :event_callback
        end
      end

    end
  end

  constraints(lambda {|req| FreshopsSubdomains.include?(req.subdomains.first) }) do
    namespace :fdadmin, :name_prefix => "fdadmin_", :path_prefix => nil do

      resources :freshops_pod, :only => :none do
        collection do
          get :fetch_pod_info
          post :pod_endpoint
          post :update_version_info
          get :fetch_freshid_org_info
        end
      end

    end
  end

  resources :lookup_fields, path:'', :only => {} do
    collection do
      get 'lookup_choices' => 'lookup_fields#choices'
      get 'lookup/admin' => 'lookup_fields#admin'
      get 'lookup/filters/:datasource_id' => 'lookup_fields#filters'
      post 'requested_for_test_request' => 'ext_lookup_fields#requested_for_test_request'
      post 'fetch_paths' => 'ext_lookup_fields#fetch_paths'
      post 'process_http_request' => 'ext_lookup_fields#process_http_request'
      get 'requested_for_choices' => 'ext_lookup_fields#requested_for_choices'
    end
  end

  get 'auth/approvals/:id', controller: 'public/approvals', action: 'show', as: :auth_approval

  get '/freshid/authorize_callback', controller: 'freshid', action: 'authorize_callback'
  post '/freshid/event_callback', controller: 'freshid', action: 'event_callback'
  get '/freshid/logout', controller: 'user_sessions', action: 'freshid_destroy'
  post '/freshid/migrate_sso_account', controller: 'freshid', action: 'migrate_sso_account'
  post '/mobile/user_auth_token', controller: 'freshid', action: 'mobile_auth_token'

  post '/api/_/calendar/event-callback', controller: 'calendar_integration', action: 'event_callback'
  get '/api/_/admin/getting-started/progress', controller: 'admin/getting_started', action: 'progress'
  get 'get-started', controller: 'admin/getting_started', action: 'load_get_started_page'
  get 'get-started/user-activation', controller: 'admin/getting_started', action: 'load_user_activation_page'
  post '/api/_/admin/getting-started/progress', controller: 'admin/getting_started', action: 'save_progress'
  post 'capture-feedback', to: 'helpdesk/commons#capture_feedback'
  get '/api/_/admin/ws/:ws_id/move_category_status', to: 'admin/catalog/categories#move_category_status', as: :move_category_status

  resources :fr_projects , only: [:index]
  get '/project_management/analytics/(*path)', controller: 'fr_projects', action: 'index', as: :project_management_analytics
  get '/ws/:workspace_id/admin/requester_groups', controller: 'itil/requester_groups', action: 'index', as: :workspaces_admin_requester_groups
  esm_routes_for(esm_common_routes)
  esm_routes_for(group_routes)
  esm_routes_for(new_admin_namespace_common_routes)
  private_routes_for(admin_day_pass_routes)

  expression_evaluation_routes = proc do
    resources :expression_evaluation, only: [], path: 'expression-evaluation' do
      collection do
        post :validate
        post :evaluate
        post :bulk_evaluate
      end
    end
  end
  private_routes_for(expression_evaluation_routes, scope: '/ws/:workspace_id')

  risk_survey_routes = proc do
    resources :risk_surveys, path: 'risk/surveys', controller: 'change/risk_survey', only: [:index, :show]
  end
  private_routes_for(risk_survey_routes)
end

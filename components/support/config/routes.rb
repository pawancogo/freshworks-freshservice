# frozen_string_literal: true
Helpkit::Application.routes.draw do
  # For Native Mobile, this is how api is used in Native Mobile, can be removed once most users moved to new versions
  put 'support/tickets/update/:id(.:format)'  => 'support/tickets#update'  # For mobile apps backward compatibility

  # Support Portal V2 with accessibility
  constraints Support::V2Path::WebPath.new do

    get '/support/home', to: 'support/v2/home#index', as: :support_v2_home
    get '/support/profile/edit', to: 'support/v2/profiles#edit'
    get '/support/agent_portal/view', to: 'support/v2/home#day_pass'

    get '/support/announcements', to: 'support/v2/announcements#index'
    get '/support/announcements/:id(.:format)', to: 'support/v2/announcements#show'

    get '/support/tickets', to: 'support/v2/tickets#index'
    get '/support/tickets/:id', to: 'support/v2/tickets#show', constraints: { :id => /[0-9]+/ }
    get '/support/tickets/new', to: 'support/v2/tickets#new'

    get '/support/post-incident-reports', to: 'support/v2/post_incident_reports#index'
    get '/support/post-incident-reports/:id', to: 'support/v2/post_incident_reports#show', constraints: { id: /[0-9]+/ }

    get 'support/approvals/pending', to: 'support/v2/approvals#pending'

    get '/support/solutions/folders/:id', to: 'support/v2/solutions/folders#show', constraints: { id: /[0-9]+/ }
    get '/support/solutions', to: 'support/v2/solutions#index'
    get '/support/solutions/:category_id', to: 'support/v2/solutions#show', constraints: { category_id: /[0-9]+/ }
    get '/support/solutions/articles/:id', to: 'support/v2/solutions/articles#show'

    get '/support/catalog/items', to: 'support/v2/catalog/items#index'
    get 'support/catalog/categories/:id/children', to: 'support/v2/catalog/categories#children'
    get '/support/catalog/items/:id', to: 'support/v2/catalog/items#show', constraints: { :id => /[0-9]+/ }
    get '/support/journeys', to: 'support/v2/home#index'
    get '/support/journeys/requests/:journey_id/tasks/:id/:type', to: 'support/v2/home#index', as: :support_journey_task_web_path
    get '/support/journeys/requests/:journey_id/activities/:activity_id/tasks/:id/:type', to: 'support/v2/home#index', as: :support_journey_activity_task_web_path
    get '/support/journeys/:id', to: 'support/v2/home#index'
    get '/support/journey_requests', to: 'support/v2/home#index'
    get '/support/journey_requests/:id', to: 'support/v2/home#index'
    get '/support/action_items', to: 'support/v2/home#index'
    get '/support/guests', to: 'support/v2/guest#index'
    get '/support/guests/journeys/requests/:journey_id/tasks/:id/:type', to: 'support/v2/guest#index', as: :support_guest_journey_task_web_path
    get '/support/journeys/requests/:journey_id/activities/:activity_id/tasks/:id/:type', to: 'support/v2/home#index', as: :support_journey_task_activity_web_path
    get '/support/guests/journeys/requests/:journey_id/activities/:activity_id/tasks/:id/:type', to: 'support/v2/guest#index', as: :support_guest_journey_task_activity_web_path

    get 'support/freddy', to: 'support/v2/va_on_portal#index'
  end

  namespace :support do
    namespace :v2 do
      constraints Support::V2Path::JsonRequests.new do
        namespace :journey, path: 'employee_journeys' do
          get 'tasks/:task_id/catalog_items/:id', to: 'task_catalog_items#show',
                                                  constraints: { task_id: /[0-9]+/, id: /[0-9]+/ },
                                                  defaults: { format: :json }
          resources :tasks, only: [:show, :update, :index], defaults: { format: :json } do
            member do
              get :form
            end
          end
        end
        resources :rts, only: [:index]
        resources :post_incident_reports, only: [:index, :show], path: 'post-incident-reports', constraints: { id: /[0-9]+/ }
        resources :announcements, only: [:index, :show]
        resources :users, only: [:index]
        resources :profiles, only: [:edit, :update]
        resources :solutions, param: :category_id, only: [:index, :show]
        namespace :solutions do
          resources :folders, only: :show do
            member do
              get :parent_path, path: 'parent-path'
            end
          end
          resources :articles, only: [:show] do
            collection do
              get :popular
            end
          end
        end
        resources :tickets, only: [:show, :create, :new, :index, :update] do
          member do
            get :notes
            post :notes, to: 'tickets#add_note'
            post :close
            put :add_people
            put :rating, to: 'surveys#rating'
            get :parent
            get :children
            get 'get_approver_details/:child_id', action: :get_approver_details
            delete 'sharers/:sharer_id', action: :remove_sharer
            get 'csat_response/:result_id', action: :csat_response
            post 'csat_response/:result_id', action: :add_csat_response
          end
          collection do
            get :filter
            get :user_assets
            get :business_rules
          end
          resources :requested_items, controller: "requested_items", only: [:edit, :update]
        end
        resources :post_incident_reports, only: [:index, :show]
        resources :action_items, only: [:index] do
          collection do
            get :count
          end
        end
        resources :approvals do
          collection do
            get :pending
          end
        end
        namespace :catalog do
          resources :items, only: [:index, :show] do
            member do
              post :service_request
              get :additional_items
            end
  
            collection do
              get :business_rules
            end
          end
        end
        resources :surveys do
          collection do
            put :rating
          end
        end
        resources :bootstrap do
          collection do
            get :account
            get :me
            get :requester_fields
          end
        end
      end
      resource :profile, only: [] do
        resource :approval_delegation, only: [:show, :create, :update, :destroy],  controller: :approval_delegation
      end
      resources :user_assets, only: [:index], path: 'user-assets' do
        collection do
          get :softwares
          get :documents
        end
      end
    end
    namespace :catalog do
      resources :categories
      resources :items, constraints: { id: /[0-9]+/ } do
        collection do
          get :fetch_catalog_items
          get :fetch_paginated_items
          get :search_catalog_items
          get :paginate_searched_items
        end
        member do
          post :find_availability
          post :purchase_order
          get :additional_items
        end
      end
      resources :requested_items, :only => [:edit, :update]
    end
    get 'home' => 'home#index', as: :home
    get 'view_agent_portal' => 'home#day_pass', as: :view_portal
    get 'preview' => 'preview#index', as: :preview
    resource :login, controller: "login", only: [:new, :create]
    get '/login' => 'login#new'
    resource :signup, only: [:new, :create]
    get '/signup' => 'signups#new'

    resource :profile, :only => [:edit, :update]
    resource :search, controller: 'search' do
      member do
        get :topics
        get :changes
      end
      get '/articles/:article_id/related_articles', action: 'related_articles'
    end

    resources :announcements
    get '/announcements/page/:page' => 'announcements#index'

    resources :employee_onboarding, only: [:index, :new, :create, :show] do
      collection do
        get :fetch_catalog_item_fields
        get :fetch_requests
        post :fetch_items
        put :bulk_import
        get :show_import
        get :status_message
        post :process_file
        get :download_csv
      end
      member do
        put :cancel
        put :send_reminder
      end
    end

    resources :changes, :only => [:index, :show, :new, :create, :update] do
      collection do
        get :get_requester_cis
        get :get_all_cis
        get :filter
        patch :apply_workspace
      end
      member do
        post 'notes' => 'changes#build_and_save_note'
        put :add_people
      end
    end

    resources :solutions, :only => [:index, :show]

    namespace :solutions do
      get '/folders/:id/page/:page' => 'folders#show'
      resources :folders, :only => :show

      resources :articles, :only => [:show, :destroy, :index] do
        member do
          put :thumbs_up
          put :thumbs_down
          get :feedback, to: 'articles#feedback_form'
          post :create_ticket
          get :hit
        end
      end
    end

    namespace :mobile do
      namespace :settings do
        get :mobile_pre_loader
        get :mobile_configurations
        get :mobile_configurations_v2
        get :mobile_filter_count
        post :consume_daypass
        get :daypass
      end
    end

    get '/articles/:id/' => 'solutions/articles#show'

    resources :tickets do
      collection do
        get :check_email
        get :configure_export
        get :filter
        post :export_csv
        get :autocomplete_for_requesters
        get :get_requester_cis
        get :get_all_cis
        get :search_assets_mobile
        get :search_cc_emails
        get :portal_user_search
        patch :apply_workspace
      end
      member do
        post :close
        put :add_people
        get :view_tab
        get 'get_approver_details/:child_id', action: :get_approver_details
      end
      resources :notes
    end

    resources :approvals, only: [] do
      collection do
        get :pending
      end
    end
    put '/surveys/:ticket_id' => 'surveys#create_for_portal', as: :portal_survey
    get '/surveys/:survey_code/:rating/new' => 'surveys#new', as: :customer_survey, constraints: { survey_code: /.*/ }
    get '/surveys/:survey_code/fill_survey' => 'surveys#fill_survey', as: :fill_customer_survey, constraints: { survey_code: /.*/ }
    post '/surveys/:survey_code/:rating' => 'surveys#create', as: :survey_feedback, constraints: { survey_code: /.*/ }
    post '/surveys' => 'surveys#create', as: :customer_feedback

    post '/http_request_proxy/fetch', controller: 'integrations/http_request_proxy', action: 'fetch', as: :http_proxy
    get '/user_credentials/refresh_access_token/:app_name',
      controller: 'integrations/user_credentials', action: 'refresh_access_token', as: :refresh_token
    get '/integrations/user_credentials/oauth_install/:app_name',
      controller: 'integrations/user_credentials', action: 'oauth_install', as: :user_oauth_install
  end

  namespace :widgets do
    resource :feedback_widget do
      member do
        get :loading
      end
      collection do
        get :thanks
      end
    end
  end

  resources :password_resets, :except => [:index, :show, :destroy]

  resources :activations do
    member do
      put :send_invite
      put :mark_user_as_verified
    end
  end
end

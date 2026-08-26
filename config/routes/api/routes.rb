Helpkit::Application.routes.draw do

  post 'api/v2/audit_log/export' => "audit_logs#export"

  api_routes = proc do

    resources :tickets, only: [] do
      # collection do
      #   post :outbound_email, to: 'tickets#create', defaults: { _action: 'compose_email' }
      # end
    end

    resources :banner ,only: [:index]

    resources :change_management, controller: :api_change_management, only: :index do
      collection do
        post :create_draft
        get :status_list
        get :used_status_list
        get :get_fields_data
        post :draft_and_publish
        post :matching_lifecycle
      end
      member do
        get :show
        get :pending_changes
        put :update_draft
        put :toggle_state
        put :publish_draft
        put :update_properties
      end

    end

    #Analytics Schedule data export
    get '/analytics/export' => "analytic_reports#export"
    get '/user_pilot_analytics/attributes', controller: 'user_pilot_analytics', action: 'attributes'

    resources :groups, as: 'api_groups', controller: 'api_groups', except: [:new, :edit] do
      member do
        get :agents
        put :notify_msteam_association
        get :agents_with_details
      end

      collection do
        get :autocomplete
        get :all_groups
      end
    end

    resources :requester_groups , as: 'api_requester_groups' , controller: 'api_requester_groups', except: [:new, :edit] do
      member do
        get :members , action: :requesters
        post "members/:member_id", action: :add_requesters
        delete "members/:member_id", action: :remove_requesters
      end
      collection do
        get :autocomplete
      end
    end
    resources :requesters, as: 'api_contacts', controller: 'api_contacts', except: [:new, :edit] do
      member do
        put :convert_to_agent
        put :reactivate , action: :restore
        put :merge
        delete :forget
        put :move_workspace, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :msp)
        put :verify_email
      end
      collection do
        get :get_ids
        delete :delete_multiple
        get :get_user_by_ids
      end
    end

    resources :freshid, controller: 'api_freshid', only: [] do
      collection do
        get :user_info
      end
    end

    post 'users' => 'api_freshid#create_user'
    delete 'users/:id' => 'api_freshid#delete_user'

    scope 'agents' do
      put 'bulk-update', to: 'api_agents_bulk_actions#bulk_update'
    end

    resources :agents, as: 'api_agents', controller: 'api_agents', only: [:index,:create, :show, :update, :destroy] do
      collection do
        get :me
        put :map_groups_and_roles_workspace_bulk_update
      end
      member do
        put :convert_to_requester
        put :reactivate
        delete :forget
        # adding it temporarily, need to remove when code goes to prod
        put :map_workspace_groups_and_roles
        put :map_workspace
        put :map_workspace_roles
        put :map_workspace_groups
        put :unmap_workspace
        get :get_list_of_elevated_and_blocked_permission
        get :achievement_details
        put :preferences
        get :running_timer, path: 'running-timer'
      end
    end

    resources :roles, controller: 'api_roles', only: [:index, :show]

    resources :departments, controller: 'departments', except: [:new, :edit] do
      collection do
        get :search, to: "search/v2/autocomplete#departments"
        get :es_search
        post :export
        get :configure_export
        get :get_department_by_ids
      end
    end

    resources :business_hours, controller: 'business_calendars', only: [:index, :show]

    resources :department_fields, controller: 'department_fields', only: :index

    resources :currencies, controller: 'api_currencies', only: [:index] do
      collection do
        get :currency_formats
      end
    end

    resources :"approvals", controller: 'public/api_approvals', only: [:update]

    resources :projects, controller: 'api_projects', only: [:create, :index, :show, :destroy,  :update] do
      resources :tasks, id: :task_id, controller: 'project/api_tasks', only: [:create, :index, :show, :update, :destroy]
      member do
          post :archive
          post :restore
      end
    end

    resources :time_sheet_fields, controller: 'time_sheet_fields', :only => :index

    resources :problem_task_fields, controller: 'itil/problem_task_fields', only: :index
    resources :change_task_fields, controller: 'itil/change_task_fields', only: :index
    resources :release_task_fields, controller: 'itil/release_task_fields', only: :index

    resources :requester_fields, controller: 'api_contact_fields', only: [:index]

    resources :agent_fields, controller: 'agent_fields', only: [:index]



    resources :canned_responses, controller: 'canned_responses', only: [:index, :show] do
      collection do
        get :search
      end
    end
    resources :canned_response_folders, controller: 'ca_folders', only: [:index, :show] do
      member do
        get :canned_responses
      end
      collection do
        get :autocomplete
      end
    end

    resources :announcements, controller: 'announcements', except: [:edit] do
      collection do
        get "/filter/:state", to: "announcements#index"
        get :fetch_unread_announcements
      end
      member do
        post :mark_as_read, to: 'announcements#mark_as_read'
      end
    end

    resources :closure_rules, only: [] do
      collection do
        put :update_ticket_rules
        put :update_problem_rules
      end
    end
    resources :domains, only: [:index], controller: 'itil/domains'
    resources :features, only: [] do
      collection do
        get :filter
        get 'advanced-itam'
      end
    end
  end
  analytics_private_routes = proc do
    resources :analytics, controller: 'analytic_reports', only: [] do
      collection do
        get :platform_token, path: '/platform-token'
      end
    end
  end
  private_routes_for(analytics_private_routes)

  sandbox_private_routes = proc do
    resources :sandbox, controller: :api_sandbox do
      collection do
        get :diff
        get :system_diff
        get :regenerate_diff
        get :status
        post :sync
        post :resync
        post :validate_sync
        delete :destroy
        get :sync_logs
        post :resolve_conflict
      end
      member do
        get :sync_diff
      end
    end
  end

  orchestrator_routes = proc do
    get 'features', to: 'features#index'
  end

  ticket_approvals = proc do
    resources :tickets, only: [] do
      resources :approvals, controller: 'itil/api_approvals', only: [:index, :create, :update], type: 'helpdesk_tickets' do
        member do
          put :cancel
          put :resend
          get :approval_content, path: '/approval-content'
        end
        collection do
          get :query_approval, path: '/query-approval'
        end
      end
      resources :groups, only: [] do
        get :members, to: 'itil/api_approvals#group_members'
      end
      resources :requester_groups, only: [], path: 'requester-groups' do
        get 'members', to: 'itil/api_approvals#requester_group_members'
      end
    end
  end

  approval_public_routes = proc do
    resources :tickets, only: [] do
     resources :approvals, controller: 'itil/api_approvals', only: [:create, :index, :show, :update] do
       member do
         put :resend, path: '/remind'
       end
     end
    end
    get 'approvals', to: 'itil/api_approvals#filter_approval'
  end


  collaboration_config_private_routes = proc do
    resources :configs, controller: :collaboration_config, path: 'collaboration-config', only: [:index, :update] do
      collection do
        get :index
        put :update
      end
    end
  end

  post_incident_reports_admin_config_routes = proc do
    resources :configs, controller: :post_incident_reports_config, path: 'post-incident-reports/config', only: [], constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm) do
      collection do
        put :update
      end
    end
  end

  post_incident_reports_config_view_routes = proc do
    resources :configs, controller: :post_incident_reports_config, path: 'post-incident-reports/config', only: [], constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm) do
      collection do
        get :show
      end
    end
  end

  archival_config_routes = proc do
    resources :archival_config, controller: 'archive_admin', only: [], constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm) do
      collection do
        get :show
        put :update
      end
    end
  end

  approvals = proc do
    resources :approvals, controller: 'itil/api_approvals', only: [:index] do
      collection do
        get :approval_template
        get :approval_list
      end
      member do
        get :approval_content
      end
    end
  end

  channel_approvals = proc do
    scope 'approvals-service' do
      resources :associations, controller: 'channel/approvals/associations', only: [] do
        collection do
          get :tickets
          get 'itil-changes'
          get :users
          get :'post-incident-reports'
        end
      end
      resources :features, controller: 'channel/approvals/features', only: [:index]
      resources :queries, controller: 'channel/approvals/queries', only: [] do
        collection do
          get 'acl-query'
        end
      end
      get 'approvable-permission', controller: 'channel/approvals/approvable_permissions'
      put 'sync-status', controller: 'channel/approvals/approvable_sync'
    end
  end

  channel_time_tracking_routes = proc do
    scope 'time-tracking-service' do
      resources :associations, controller: 'channel/time_tracking/associations', only: [] do
        collection do
          get :workable
          get :agent
          get :tickets
        end
      end
    end
  end

  scenario_automations_private_routes = proc do
    resources :scenario_automations, only: [:index]
  end

  react_routes = proc do
    scope :react do
      resources :bootstrap, controller: 'react/bootstrap', only: :index do
        collection do
          get :account
          get :me
          get :version
        end
      end
    end
  end

  vue_routes = proc do
    scope :vue do
      resources :bootstrap, controller: 'vue/bootstrap', only: :index do
        collection do
          get :account
          get :me
          get :version
        end
      end
    end
  end

  ember_routes = proc do
    resources :bootstrap, controller: 'ember/bootstrap', only: :index do
      collection do
        get :account
        get :me
        get :agents_groups
        get :version
        get :business_objects
      end
    end

    resources :users, controller: 'ember/users', only: [:show]

    resources :users, controller: 'users', only: [] do
      member do
        get :my_info
        get :user_placeholders
      end
    end

    scope :search do
      resources :autocomplete, controller: 'search/v2/autocomplete' do
        collection do
          get :requesters
          get :agents
          get :departments
          get :agent_groups
          get :assets
          get :catalog_items
          get :itil_agents
          get :cabs
          get :custom_objects
          get 'pm-requesters'
          get :locations
        end
      end
      get :solutions, to: 'search/v2/spotlight#solutions'
      get :catalog_items, to: 'catalog/items#fetch_catalog_items'
    end

    resources :rts, controller: 'ember/rts', only: [:index]

    resources :requester_fields, controller: 'api_contact_fields', only: [], path: '/requester-fields' do
      collection do
        get :meta
      end
    end

    resources :requesters, as: 'api_contacts', controller: 'api_contacts', only: [] do
      member do
        post 'toggle-opt-out-of-analytics'
      end
      collection do
        delete :delete_multiple
        post :unblock_multiple
        post :invite_multiple
        post :restore_multiple
        get :configure_export
        post :export
      end
    end
  end

  eob_private_routes = proc do
      namespace :employee_onboarding do
          resources :actors, :controller => 'actors', except: [ :new, :edit, :show] do
            member do
              get :form, to: 'actors#show_form'
              put :form, to: 'actors#update_form'
            end
          end
        resources :kits, except: [ :new, :edit]
        resources :base, :controller => 'base', path: '', as: '', only:[] do
          collection do
            get :about
            post :toggle
            put :initiator_groups
            get :catalog_items
            get :catalog_item_fields
            get :approvals
            put :approvals
          end
        end
      end
  end

  eob_public_routes = proc do
    scope :onboarding_requests do
      resources :requests, only: [:index, :create, :show] , path: '', controller: 'employee_onboarding/requests'do
        collection do
          get :form
        end
        member do
          get :tickets
        end
      end
    end
  end

  field_finder_routes = proc do
    resources :ticket_field_finder,controller: 'field_finder/tickets', only: [] do
       collection do
        get :fetch_choices
       end
    end
    resources :contact_field_finder,controller: 'field_finder/contacts', only: [] do
      collection do
       get :fetch_choices
      end
   end
  end

  audit_logs = proc do
    resources :audit_logs, only: [] do
      collection do
        get :fetch
        get :sub_level
        post :export
        get :workflow_log
      end
    end
  end

  change_template_private_routes = proc do
    get 'change-templates', controller: 'itil/api_change_templates', action: :index
    get 'change-templates/search', controller: 'itil/api_change_templates', action: :search
    get 'change-templates/:id', controller: 'itil/api_change_templates', action: :show
  end

  custom_translation = proc do
    resources :custom_translation, only: [] do
      collection do
        post :primary_language
        get :translated_languages
        get :download_default
        get '/download/:lang', action: :download
        get '/manage/:lang', action: :manage
        put '/reset/:lang', action: :reset
        post '/upload/:lang', action: :upload
      end
    end
  end

  board_routes = proc do
    namespace :board, path: '' do
      resources :boards, except: [:new, :edit] do
        member do
          post 'configure-column'
        end
      end
    end
  end

  recent_activity_routes = proc do
    namespace :helpdesk do
      resources :activities, controller: :api_activities, only: [:index]
    end
  end

  leaderboard_routes = proc do
    namespace :helpdesk do
      resources :leaderboard, controller: :api_leaderboard, only: [] do
        collection do
          get :agents
          get :groups
          get '/groups/:id/agents', action: :group_agents
        end
      end
    end
  end

  phone_routes = proc do
    resources :settings, controller: 'channel/phone/settings', only: [] do
      collection do
        post :link_account
        post :signup_account
        get :get_fc_account
        get :redirect_to_fc
        post :add_member
        delete :remove_member
        post :ticket_call_assoc
        get :play_recording
      end
    end
    post '/webhooks/call_events', to: 'channel/phone/webhooks#call_events'
    delete '/webhooks/delete_account', to: 'channel/phone/webhooks#delete_account'
  end

  chat_routes = proc do
    resources :settings, controller: 'channel/chat/settings', only: [] do
      collection do
        post :create
        put :update
        delete :destroy
        get :config_data
        get :signup
        get "signup-status", action: :signup_status
      end
    end
  end

  freshdesk_routes = proc do
    resources :settings, controller: 'channel/freshdesk/settings', only: [] do
      collection do
        post :link_account
        post :link_fd_account
        delete :unlink_fd_account
        put :unlink_account
        put :update_config
        get :field_mapping
      end
    end
  end

  freshrelease_routes = proc do
    resources :settings, controller: 'freshrelease/settings', only: [] do
      collection do
        post :link_account
        post :signup_account
        get :fetch_project
        get :fetch_projects
        post :unlink_account
        post :add_projects
        post :add_agents
        post :remove_projects
        post :remove_agents
        get :retrieve_projects
        get :retrieve_agents
        post :create_issue
        get :suggest_issues
        post :unlink_issue
        post :link_issue
        get :linked_issues
        post :process_models
        get :fetch_issue_types
        get :suggest_reporters
        put :assign_multiple
        get :suggest_assignees
        get :fetch_issue
        post :notifications
        post :create_fr_project
        post :link_fr_project
        get :fetch_linked_fr_projects
        post :unlink_fr_project
        get :fetch_issue_priorities
        get :get_user_id
        get :filter_issues
        get :list_project_templates
        get :suggest_projects
        get :filter_projects
        get :suggest_all_issues
        get :project_placeholders
        get :project_task_placeholders
        get :reports_session
        get :quick_close
        get :project_memberships
        get 'suggest-my-projects'
        get :slack_status
        get :rts
        get :'suggest-priorities'
        get :'suggest-statuses'
        put 'update-issue'
        get 'slack-channels'
      end
    end

    resources :tickets, controller: 'freshrelease/tickets', only: [] do
      member do
        post :issues, action: :link, fr_type: 'issue'
        post :projects, action: :link, fr_type: 'project'
        delete 'issues/:fr_entity_id', action: :unlink, fr_type: 'issue'
        delete 'projects/:fr_entity_id', action: :unlink, fr_type: 'project'
        get :associated_items, action: :associated_items, fs_type: 'Helpdesk::Ticket'
      end
      collection do
        post 'bulk_projects', action: :bulk_link, fr_type: 'project'
        post 'bulk_issues', action: :bulk_link, fr_type: 'issue'
      end
    end

    resources :changes, controller: 'freshrelease/changes', only: [] do
      member do
        post :issues, action: :link, fr_type: 'issue'
        post :projects, action: :link, fr_type: 'project'
        delete 'issues/:fr_entity_id', action: :unlink, fr_type: 'issue'
        delete 'projects/:fr_entity_id', action: :unlink, fr_type: 'project'
        get :associated_items, action: :associated_items, fs_type: 'Itil::Change'
      end
      collection do
        post 'bulk_projects', action: :bulk_link, fr_type: 'project'
        post 'bulk_issues', action: :bulk_link, fr_type: 'issue'
      end
    end

    resources :problems, controller: 'freshrelease/problems', only: [] do
      member do
        post :issues, action: :link, fr_type: 'issue'
        post :projects, action: :link, fr_type: 'project'
        delete 'issues/:fr_entity_id', action: :unlink, fr_type: 'issue'
        delete 'projects/:fr_entity_id', action: :unlink, fr_type: 'project'
        get :associated_items, action: :associated_items, fs_type: 'Itil::Problem'
      end
      collection do
        post 'bulk_projects', action: :bulk_link, fr_type: 'project'
        post 'bulk_issues', action: :bulk_link, fr_type: 'issue'
      end
    end

    resources :assets, controller: 'freshrelease/assets', only: [] do
      member do
        post :issues, action: :link, fr_type: 'issue'
        post :projects, action: :link, fr_type: 'project'
        delete 'issues/:fr_entity_id', action: :unlink, fr_type: 'issue'
        delete 'projects/:fr_entity_id', action: :unlink, fr_type: 'project'
        get :associated_items, action: :associated_items, fs_type: 'Asset'
      end
      collection do
        post 'bulk_projects', action: :bulk_link, fr_type: 'project'
        post 'bulk_issues', action: :bulk_link, fr_type: 'issue'
      end
    end

    get 'users/:id/modules' => 'freshrelease/users#modules'

    get '/search/tickets' => 'freshrelease/search#tickets'
    get '/search/changes' => 'freshrelease/search#changes'
    get '/search/problems' => 'freshrelease/search#problems'
    get '/search/assets' => 'freshrelease/search#config_items'
  end

  freshrelease_public_routes = proc do
    get '/project_management/analytics/export' => "analytic_reports#export_fr"
  end

  freshchannel_routes = proc do
    resources :search, controller: 'search/v2/channel_autocomplete', only: [] do
      collection do
        get :departments
        get :agent_groups
        get :locations
        get :workspaces
        get :requesters
      end
    end
  end

  internal_channel_routes = proc do
    resources :groups, controller: 'channel/internal/groups', only: [:index, :show, :update] do
      collection do
        get :fetch_groups
        get :all_groups
      end
      member do
        get :members
      end
    end
    get 'rts' => 'channel/internal/rts#rts', as: :channel_rts
    resources :requester_groups, controller: 'channel/internal/requester_groups', only: [:index, :show] do
      collection do
        get :fetch_requesters
      end
      member do
        get :members
      end
    end
    resources :service_items, controller: 'channel/internal/service_items', only: [] do
      collection do
        get :fetch_catalog_items
      end
    end
    resources :assets, controller: 'channel/internal/assets', only: [:index, :show] do
      collection do
        get :fetch_services
      end
    end
    resources :asset_types, controller: 'channel/internal/asset_types', only: [:index, :show]
    resources :departments, controller: 'channel/internal/departments', only: [:index, :show]
    resources :vendors, controller: 'channel/internal/vendors', only: [:index, :show]
    resources :workspaces, controller: 'channel/internal/workspaces', only: [:index, :show] do
      collection do
        get :fetch_workspaces
      end
      member do
        get :agent_groups, path: 'agent-groups'
        get :agents
      end
    end
    resources :requesters, controller: 'channel/internal/requesters', only: [:index, :show] do
      collection do
        get :fetch_requesters
      end
    end
    resources :business_objects, controller: 'channel/internal/business_objects', only: [:index, :show] do
      collection do
        get "/:id/records", action: :filter_records
      end
    end
    resources :attachments, controller: 'channel/internal/attachments', only: [:index, :show] do
      collection do
        put :associate
        delete :destroy
        post :clone
        put :update_and_delete_associations
      end
    end
    resources :users, controller: 'channel/internal/users', only: [:index, :show] do
      member do
        put :filter_preferences
      end
      collection do
        post :query
      end
    end

    namespace :v2 do
      resources :users, controller: '/channel/internal/users', only: [] do
        collection do
          get '/' => :v2_index
        end
      end
    end

    resources :account, controller: 'channel/internal/accounts', only: [] do
      collection do
        get :details
      end
    end
    # the above route can be removed once all other microservices start using the below route
    resources :accounts, controller: 'channel/internal/accounts', only: [:show]
    resources :email, controller: 'channel/internal/email', only: [] do
      collection do
        post :send, action: 'outbound'
        post 'templates/:id/send', action: 'templated_outbound', constraints: { id: /[0-9]+/ }
        post 'ws/:workspace_id/templates/:id/send', action: 'templated_outbound', constraints: { id: /[0-9]+/, workspace_id: /[0-9]+/ }
        post 'file-templates/send', action: 'outbound_email_by_user_id'
      end
    end
    resources :service_items, controller: 'channel/internal/request_items', only: [] do
      collection do
        post :place_request, action: 'create'
        post :validate, action: 'validate'
        get 'tickets/:ticket_id', action: 'show', constraints: { ticket_id: /[0-9]+/ }
        put 'tickets/:ticket_id', action: 'update', constraints: { ticket_id: /[0-9]+/ }
      end
    end
    resources :tickets, only: [] do
      resources :requested_items, controller: 'channel/internal/requested_items', only: [:show] do
        member do
          patch :update_checklist
        end
      end
    end
    get 'tickets/:id/check_accessible', controller: 'ticket/channel/internal/tickets', action: 'check_accessible', constraints: { id: /[0-9]+/ }
    resources :contact_fields, controller: 'channel/internal/contact_fields', only: [:index]
    resources :business_calendars, controller: 'channel/internal/business_calendars', only: %i[index] do
      collection do
        get :business_hours
      end
    end
    scope "ws/:workspace_id" do
      resources :lookup, controller: 'channel/internal/lookup', only: [] do
        collection do
          post :metadata, action: 'get_lookup_metadata'
          post :reader
        end
      end
    end
    scope "workflow" do
      resources :reader, controller: 'channel/internal/reader_evaluator', only: [] do
        collection do
          post :metadata, action: 'reader_metadata'
          post :evaluate, action: 'evaluate_reader'
          post :preview, action: 'reader_preview'
        end
      end
      resources :orchestration, controller: 'channel/internal/orchestration_metering', only: [] do
        collection do
          post :increment_usage, action: 'increment_orchestration_usage'
          get  :check_allowed, action: 'check_orchestration_allowed'
        end
      end
      post 'callback/approval', to: 'channel/workflow/callback/approval#handle_callback'
    end
    scope module: 'channel/internal' do
      resources :email_configs, path: 'email-configs', only: [:index, :show]
    end
  end

  journeys_channel_routes = proc do
    namespace :journey, path: 'employee_journeys' do
      resources :users, controller: '/channel/journeys/users', only: [:create, :destroy] do
        member do
          patch :update
          delete :forget
        end
      end
      post 'notification/send', to: '/channel/journeys/email_notifications#trigger_notification'
    end
  end
  internal_private_routes_for(journeys_channel_routes, namespace: 'channel')

  d42_channel_routes = proc do
    resources :agents, controller: 'channel/device42/agents', only: [:index] do
      collection do
        get :fetch_agents
      end
    end
    resources :attachments, controller: 'channel/device42/attachments', only: [:create, :destroy] do
      member do
        get '/', action: :preview_attachment
        patch :associate
      end
    end
    resources :attachments, controller: 'channel/device42/attachments', only: [:create, :destroy] do
      member do
        get '/', action: :preview_attachment
        patch :associate
      end
    end
  end
  internal_private_routes_for(d42_channel_routes, namespace: 'channel/device42')

  servicebot_fs_routes = proc do
    resource :servicebot, only: [], controller: :servicebot do
      collection do
        get '/slack-groups', action: :slack_groups
        get '/gchat-spaces', action: :gchat_spaces
        get '/channel-user', action: :channel_user
        get '/filter-user', action: :filter_users
        get '/msteams-group-parents', action: :msteams_group_parents
        get '/msteams-groups', action: :msteams_groups
        get '/whitelisted-groups', action: :whitelisted_groups
      end
    end
  end
  private_routes_for(servicebot_fs_routes)

  mobile_todo_routes = proc do
    resources :mobile_todo, path: 'mobile', only: [], controller: :mobile_todo do
      collection do
        get :'todo-count'
        get :'overdue-count'
        get :'todo-list'
        get :'overdue-list'
        get :'tickets-summary-count'
      end
    end
  end
  private_routes_for(mobile_todo_routes)

  mobile_login_routes = proc do
    resources :mobile_login, path: 'mobile', only: [], controller: :mobile_login do
        collection do
            post :login_auth_token
            post :logout
        end
    end
  end
  private_routes_for(mobile_login_routes)

  approval_delegate_routes = proc do
    resource :profile, only: [] do
      resource :approval_delegation, only: [:show, :create, :update, :destroy], controller: :approval_delegation
    end
  end
  private_routes_for(approval_delegate_routes)

  sharepoint_routes = proc do
    resource :sharepoint, controller: :sharepoint_connectors, path: 'sharepoint', only: [] do
      get :oauth
      get :callback
    end
  end
  sharepoint_connector_routes = proc do
    resources :sharepoint_connectors, controller: :sharepoint_connectors, path: 'sharepoint-connectors', only: [:index, :update] do
      member do
        get :sites
        get :sync_history, path: 'sync-history'
        get 'sync-history/:sync_id', to: 'sharepoint_connectors#sync_details'
        get 'sync-history/:sync_id/export', to: 'sharepoint_connectors#export'
      end
    end
  end

  private_routes_for(sharepoint_routes)
  private_routes_for(sharepoint_connector_routes)

  channel_routes = proc do
    scope "ws/:workspace_id", constraints: { workspace_id: /[0-9]+/ } do
      resources :email_templates, controller: 'channel/email_templates', path: '/email-templates', only: [:show], constraints: { id: /[0-9]+/ }
    end
  end

  email_template_routes = proc do
    scope "ws/:workspace_id", constraints: { workspace_id: /[0-9]+/ } do
      resources :email_templates, controller: 'email_templates', path: '/email-templates', only: [:show], constraints: { id: /[0-9]+/ }
    end
  end
  private_routes_for(email_template_routes)

  freddy_configs_routes = proc do
    resource :freddy_configs, only: [:show, :update], controller: :freddy_configs, path: 'freddy-configs'
  end
  private_routes_for(freddy_configs_routes)

  time_tracking_config_routes = proc do
    resource :time_tracking_configs, controller: :time_tracking_configs, path: 'time-tracking-configs', only: [:index, :update] do
      get :index
      put :update
    end
  end
  private_routes_for(time_tracking_config_routes)

  collaboration_private_routes = proc do
    resources :helpdesk_collab, controller: :'channel/collaboration', path: 'collaboration', only: [:aggregated_list, :oauth, :create_collaboration, :get_group_parents, :get_groups, :create_group, :add_bot_to_group_parent, :view_conversations, :conversation_summary, :create_meeting, :get_meetings, :remove_meeting, :remove_thread] do
      collection do
        get :aggregated_list, path: 'threads'
        get :oauth, path: 'oauth'
        post :create_collaboration, path: 'thread'
        get :get_group_parents, path: 'group-parents'
        get :get_groups, path: 'groups'
        post :create_group, path: 'group'
        post :add_bot_to_group_parent, path: 'group-parent/:parent_group_id/add-bot'
        get :view_conversations, path: ':thread_id/conversations'
        get :conversation_summary, path: ':thread_id/conv-summary'
        post :create_meeting, path: 'meeting'
        get :get_meetings, path: 'meetings'
        delete :remove_meeting, path: 'meeting'
        delete :remove_thread, path: 'threads'
      end
    end
  end

  service_bot_routes = proc do
    scope :service_catalog do
      resources :items, only: [] do
        member do
          post :place_request, to: 'ticket/channel/service_catalog/request_items#create'
        end
      end
    end
  end
  freddy_routes = proc do
    resources :freddy, controller: 'channel/freddy', only: [] do
      collection do
        post :acl
        post 'generative-ai-callback', action: :generative_ai_callback
      end
    end
  end

  gen_ai_routes = proc do
    namespace :gen_ai, path: 'gen-ai' do
      get :'rts-message', action: :rts_message
      post :'expand-text', action: :expand_text
      post :'rephrase-text', action: :rephrase_text
      post :'tone-enhancer', action: :tone_enhancer
    end
  end

  private_routes_for(gen_ai_routes)

  internal_private_routes_for(freddy_routes, namespace: 'channel', version: 'channel')
  business_rules = proc do
    resources :business_rules, controller: 'itil/business_rules', only: [:index, :create, :update, :show, :destroy], type: :ticket do
      member do
        post :update_state
      end
      collection do
        get :filter_component_source_data
        put :reorder
        get :filtered_index
      end
    end

    resources :change_business_rules, controller: 'itil/change_business_rules',  only: [:index, :create, :update, :show, :destroy], type: :change do
      member do
        post :update_state
      end
      collection do
        get :filter_component_source_data
        put :reorder
        get :filtered_index
      end
    end
    resources :service_request_business_rules, controller: 'itil/service_request_business_rules',  only: [:index, :create, :update, :show, :destroy], type: :service_request do
      member do
        post :update_state
      end
      collection do
        get :list_sr_items
        get :filter_component_source_data
        put :reorder
        get :filtered_index
      end
    end
  end

  surveys = proc do
    resources :surveys, only: [:index, :create, :update, :show, :destroy] do
      collection do
        get :default_survey
        get :response_count
        get :notification
        get :active_survey
        get :filter_component_source_data
        put :reorder
        get :show_survey_checkbox
      end
      member do
        put :preview
        put :activate
        put :deactivate
        post :update_state
        post :update_name
        post :clone
      end
    end
  end

  filter_fields_route = proc do
    get '/:module/filter_fields', controller: 'data_migration', action: :filter_module_fields
  end

  attachment_v2_routes = proc do
    resources :attachments, only: [:show]
    resources :itil_attachments, controller: 'attachments/itil_attachments', only: [:show]
  end

  attachment_routes = proc do
    resources :attachments, only: [:create, :update, :destroy] do
      member do
        get :preview_attachment, path: 'preview'
      end
    end
    resources :cloud_files, controller: :cloud_files, only: :destroy
    resources :itil_attachments, controller: 'attachments/itil_attachments', only: [:create, :destroy]
    resources :shared_attachments, controller: 'attachments/shared_attachments', only: [:create, :destroy]
    resources :inline_images, only: :create, controller: 'inline_images'
  end

  agent_private_routes = proc do
    resources :agents, as: 'api_agents', controller: 'api_agents', only: [] do
      collection do
        put :map_groups_and_roles_workspace_bulk_update
        post 'create-bulk-agents-in-workspace'
      end
      member do
        get :assumable_agents
        get :get_user_roles_with_scope_of_workspace
        put :map_workspace_groups_and_roles
        put :map_workspace
        put :map_workspace_roles
        put :map_workspace_groups
        put :update_agent_departments
        put :unmap_workspace
        get :analytics_reports
        put 'toggle-holiday-theme'
        put 'entity-per-page'
        put 'set-theme-preference'
        patch :update_availability_mode
      end
    end
  end

  freshworks_support_private_routes = proc do
    resource :freshworks_support, controller: 'freshworks_support', only: [:create, :update, :show, :destroy]
  end

  sample_data_loader_private_routes = proc do
    post 'load-sample-data', controller: 'sample_data_loader', action: :load_sample_data
  end

  requester_private_routes = proc do
    resources :requesters, as: 'requesters_api', controller: 'api_contacts', only: [] do
      collection do
        get :get_tab_count
        get :es_search
        get :get_user_by_ids
      end
      member do
        get :timeline
      end
    end
  end

  # Private Journey routes (non-channel) for Journey service integrations
  journey_private_user_routes = proc do
    scope :journey do
      resources :users, controller: 'journey_user/users', only: [:index]
    end
  end

  group_private_routes = proc do
    resources :groups, as: 'api_groups', controller: 'api_groups', only: [:index] do
      member do
        put :restricted_group_approval_remainder
        put :restricted_group_approval_cancel
      end

    end
  end

  cab_private_routes = proc do
    resources :cabs, controller: 'itil/api_cabs', only: [:index]
  end

  cab_public_routes = proc do
    resources :cabs, controller: 'itil/api_cabs', only: [:index, :show, :destroy, :create, :update]
  end

  user_public_routes = proc do
    resources :users do
      resource :delegation, controller: 'user_delegation', only: [:show, :create, :update, :destroy]
    end
  end

  user_private_routes = proc do
    resources :users, as: 'api_users', controller: 'api_users', only: [:index] do
      member do
        get :profile_image_no_blank
        get :show
        get :workspaces
        get :entities
        get :reporting_manager
        put :workspace_banner
        put :user_banner
        get :requested_documents, path: 'requested-documents'
        put 'workspaces/:workspace_id/star', to: 'api_users#star_workspace', as: 'star_workspace'
        put 'workspaces/:workspace_id/unstar', to: 'api_users#unstar_workspace', as: 'unstar_workspace'
        get :nudges
      end
    end
  end

  freshid_private_routes = proc do
    resources :freshid, controller: 'api_freshid', only: [] do
      collection do
        get :user_info
        post 'save-agent-detail', action: :save_agent_detail
      end
    end
  end

  freshplugs_private_routes = proc do
    post 'freshplug-deprecation-configuration', controller: 'admin/freshplug_deprecation_configurations', action: :create
  end

  aws_native_app_private_routes = proc do
    post 'aws-native-app-deprecation-configuration', controller: 'admin/aws_native_app_deprecation_configurations', action: :create
  end

  search_private_routes = proc do
    resources :tickets do
      member do
        get :solutions, to: 'api_search/solutions#index'
      end
    end
    get 'tickets/:id/solutions/:article_id', to: 'api_search/solutions#show'
    namespace :api_search, path: 'search' do
      resources :related_solutions, controller: 'solutions', only: [:index], path: '/related-solutions'
    end
  end

  profile_private_routes = proc do
    resources :profiles, only: [] do
      member do
        post :show_api_key
      end
      collection do
        get :api_key
      end
    end
  end

  fulfill_request_routes = proc do
    resources :fulfill_service_request, only: [:create, :show, :destroy]
  end

  service_catalog_v2_routes = proc do
    namespace :catalog, :path => 'service_catalog' do
      resources :items, controller: 'api_items', only: [:index, :show] do
        collection do
           get :search
         end
      end
      resources :categories, controller: 'api_categories', except: [:new, :edit]
    end
  end

  esm_service_catalog_v2_routes = proc do
    constraints Workspace::Path::WebPath.new do
      scope "ws/:workspace_id", as: 'workspaces', &service_catalog_v2_routes
    end
  end

  esm_common_routes = proc do
    resources :business_hours, controller: 'business_calendars', only: [:index, :show]
  end

  esm_common_public_routes = proc do
    constraints Workspace::Path::WebPath.new do
      scope "ws/:workspace_id", as: 'workspaces', &esm_common_routes
    end
  end

  esm_common_private_routes = proc do
    resources :groups, as: 'api_groups', controller: 'api_groups', only: [] do
      collection do
        get :workspace_groups
      end
    end
    resources :business_hours, controller: 'business_calendars', only: [:index, :show]
  end

  esm_enabled_private_routes = proc do
    constraints Workspace::Path::WebPath.new do
      scope "ws/:workspace_id", as: 'workspaces', &esm_common_private_routes
    end
  end

  service_catalog_channel_routes = proc do
    scope :catalog do
      # catalog/channel_items -> path is not REST standard. Exposing this in similar pattern to channel solutions controllers path.
      resources :channel_items, controller: 'channel/catalog_items', only: [:index, :show]
      get 'fetch_catalog_items', to: 'channel/catalog_items#fetch_catalog_items'
      resources :channel_categories, controller: 'channel/catalog_categories', only: [:index, :show]
    end
  end

  app_callback_private_routes = proc do
    resources :app_callbacks, controller: 'itil/app_callbacks' do
      collection do
        post :handle_orchestration
        post :preview
        post :handle_webrequest
        post :preview_webrequest
      end
    end
  end

  csat_response_private_routes = proc do
    resources :csat_response, controller:'itil/csat_response', only: [:index, :show] do
      member do
        get :show
      end
    end
  end

  central_private_routes = proc do
    constraints(lambda {|req| req.subdomains.first.eql? AppConfig[:freshops_subdomain][PodConfig['CURRENT_POD']]}) do
      namespace :central do
        post :"sync/:model" , controller: "sync", action: :sync
        get :"sync_status/:job_id" , controller: "sync", action: :sync_status
      end
    end
  end

  ms_private_routes = proc do
    get "iam/authenticate", controller: "channel/iam/authentication", action: :authenticate
    get "iam/workspace_strategy", controller: "channel/iam/authentication", action: :workspace_strategy
  end

  iam_user_routes = proc do
    namespace :channel do
      get "iam/freddy/user", controller: "iam/freddy", action: :auth
      get "iam/ai_agents/authenticate", controller: "iam/ai_agents_authentication", action: :authenticate
    end
  end

  # common channel namespace for routing internal channel APIs to /api/_/channel/
  private_channel_routes = proc do
    namespace :channel do
      resources :agents, controller: 'channel_agents', only: :index
      post 'audit_logs/webhook', controller: 'channel_audit_logs', action: 'webhook'
    end
  end

  internal_webhooks = proc do
    post 'bulk_onboard', controller: :ml_service
    post 'ticket-field-prediction', controller: :ml_service, action: 'ticket_field_prediction'
    get 'tfs-config', controller: :ml_service, action: 'tfs_config'
    post 'custom_mailbox_lambda', controller: :internal_webhooks
    post 'haystack-spam-watcher', controller: :internal_webhooks, action: :haystack_spam_watcher
    post 'spam_watcher', controller: :internal_webhooks
    post 'predictive_intelligence/update_freddy_suggestions/multiple', controller: :ml_service, action: :update_freddy_suggestions_multiple
    post 'refresh-cues', controller: :ml_service, action: :refresh_cues
    post 'onboard-kbase-insights', controller: :ml_service, action: :onboard_kbase_insights
    post 'workato/error_alerts/notify-error', controller: :workato_error_alerts, action: :notify_error
  end

  # TODO: remove the private routes with business_objects when all the ember side routes are changed to use custom_objects instead of business_objects
  business_object_route = proc do
    resources :business_objects, controller: 'itil/business_objects', only: [:index, :show, :create, :update, :destroy] do
      collection do
        get :list_fields
        get :service_catalog_fields
        get :asset_fields
        get :inventory_asset_fields
        get :inventory_device_fields
        get :inventory_resource_fields
      end
      member do
        post :add_record
        post :update_record
        get :show_records
        put :delete_records
        post :export_object_records
        get :show_import, controller: 'itil/business_object_import', action: 'show_import'
        post :map_fields, controller: 'itil/business_object_import', action: 'match_fields'
        post :import_data, controller: 'itil/business_object_import', action: 'enqueue_job'
        get :sample_csv, controller: 'itil/business_object_import', action: 'sample_csv'
      end
    end
  end

  custom_object_route = proc do
    resources :custom_objects, controller: 'itil/business_objects', only: [:index, :show, :create, :update, :destroy], constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :itsm) do
      collection do
        get :list_fields
        get :service_catalog_fields
        get :asset_fields
        get :inventory_asset_fields
        get :inventory_device_fields
        get :inventory_resource_fields
        get :meta
        get :active
      end
      member do
        post :add_record
        post :update_record
        get :show_records
        put :delete_records
        post :export_object_records
        get :show_import, controller: 'itil/business_object_import', action: 'show_import'
        post :map_fields, controller: 'itil/business_object_import', action: 'match_fields'
        post :import_data, controller: 'itil/business_object_import', action: 'enqueue_job'
        get :sample_csv, controller: 'itil/business_object_import', action: 'sample_csv'
      end
    end
  end

  business_object_public_route = proc do
    resources :objects, controller: 'itil/business_objects', only: [:index, :show] do
      member do
        get "/records", action: :filter_records
        post "/records", action: :add_record
        put "/records/:record_id", action: :update_record, constraints: {record_id: /\d+/}
        delete "/records/:record_id", action: :delete_records, constraints: {record_id: /\d+/}
      end
    end
  end


  workspaces_public_routes = proc do
    resources :workspaces, controller: 'admin/workspaces', only: [:show, :index]
    resources :workspaces, controller: 'admin/workspaces', only: [:create, :update, :destroy], constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :msp)
    resources :workspace_form_fields, only: :index, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :msp)
  end

  admin_copilot_routes = proc do
    get 'admin/freddy_copilot_usage', to: 'admin/freddy_copilot_usage#index'
    put 'admin/freddy_copilot_usage/assign', to: 'admin/freddy_copilot_usage#assign'
    get 'admin/agent_search', to: 'admin/agent_search#index'
    get 'admin/data-usage', to: 'admin/data_usage#show'
  end

  credentials_channel_routes = proc do
    resources :credentials, controller: 'channel/credentials', only: :show
  end

  departments_channel_routes = proc do
    resources :departments, controller: 'channel/internal/departments', only: [:index, :show]
  end

  central_payload_routes = proc do
    resources 'central-payload', controller: 'channel/central_payload', only: :callback do
      collection do
        post 'callback/:module/:id', action: :callback
      end
    end
  end

  # route to retrive credentials from credential store on account level
  global_credentials_channel_routes = proc do
    resources :credentials, controller: 'channel/global_credentials', only: :show
  end

  # route to retrive agents info from itildesk
  agents_list_channel_route = proc do
    get 'list_agents', controller: 'channel/channel_agents', action: 'list_agents'
  end

  workflow_private_routes = proc do
    resources :workflow_log_views, controller: 'itil/workflow_log_views' do
      collection do
        post :save
        post :save_sort
      end
    end
    resources :workflow_execution_logs, controller: 'itil/workflow_logs', only: [:filtered_index] do
      collection do
        post :filtered_index
        get :sort_data
      end
    end
    resources :orchestration_server, controller: 'itil/orchestration_server', only: [:index, :create, :show, :update, :destroy] do
      collection do
        get :search
      end
      member do
        get :regenerate_token
      end
    end
    resources :credentials, controller: 'itil/credentials', only: [:index, :create, :show, :update, :destroy] do
      collection do
        get :search
        post :authenticate_token
        get :oauth_callback
        post :check_oauth_response
      end
    end
    get 'ext_lookup_search/index', controller: 'ext_lookup_search', action: 'index'

    resources :workspaces, controller: 'admin/workspaces', only: [:create, :update, :show, :index] do
      member do
        get :agents
        put :convert_to_restricted
        put :convert_to_non_restricted
        put :approval_reminder
        put :approval_cancel
        put 'notification-preference', action: :update_notifications_preference, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :msp)
        get 'portal-template-preference', action: :portal_template_preference, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :msp)
        get :adjacent_workspaces, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :msp)
        get 'risk-threshold', action: :risk_threshold
        put 'risk-threshold', action: :update_risk_threshold
      end
      collection do
        post :signup
        put :remove_section, path: 'remove-section'
        get :organize_workspace, path: 'organize-workspace'
        get :meta
        get :configure_export
        post :export
      end
      member do
        get :agent_groups, path: 'agent-groups'
        get :agents
      end
    end
  end

  credentials_route = proc do
    get 'credentials/list', controller: 'itil/credentials', action: 'list'
  end

  data_migration = proc do
    resources :data_migration, controller: 'data_migration', path: 'workspaces/data-migration', only: [] do
      collection do
        post '/:module/filter-condition', action: :filter_condition
        get '/:module/filter-condition', action: :fetch_filter_redis_key
        post :trigger_migration, path: ''
        get :migration_status, path: '/status'
        get :index, path: '/:module'
        post :validate, path: '/:module/validate'
      end
    end
  end

  integration_widget_routes = proc do
    get 'application/:app_name/widget', controller: 'api_integrations/application_widget', action: 'widget'
    get 'application/:page_key/list_apps', controller: 'api_integrations/application_widget', action: 'list_apps'
  end

  fcm_private_routes = proc do
    resources :fcm, only: :none do
      collection do
        get :validate_domain
        post :create_cname
        post :validate_cname
        get :get_certificate_status
      end
    end
  end

  api_integrations_routes = proc do
    namespace :api_integrations do
      resources :freshbooks_api, controller: 'api_freshbooks', only: [] do
        collection do
          get :fetch_projects
          get :fetch_staff
          get :fetch_clients
          get :fetch_tasks
          post :create_task
          post :fetch_time_entry
          post :create_time_entry
          post :update_time_entry
          post :delete_time_entry
        end
      end
    end
    post '/http_request_proxy/fetch', controller: 'http_request_proxy', action: 'fetch'
  end
  api_native_integrations_routes = proc do
    resources :jira, controller: 'api_integrations/jira', path: 'integrations/jira', only: [:destroy] do
      collection do
          get :projects
          post :issues
          post :unlink
          post :link
      end
    end
  end

  predictive_intelligence_routes = proc do
    resources :predictive_intelligence, only: [] do
      collection do
        get :fetch_freddy_config
        put :change_suggestion_status
      end
    end
  end

  freddy_suggestion_routes = proc do
    resources :tickets, controller: 'freddy_suggestion', only: [] do
      member do
        get :freddy_suggestions, action: :fetch_freddy_suggestions
        put :suggestion_feedback
        get 'similar-ticket-suggestions', action: :fetch_similar_ticket_suggestions
        get 'similar-ticket-details', action: :fetch_similar_ticket_details
      end
    end
  end

  quest_routes = proc do
    namespace :helpdesk do
      resources :quests, controller: :api_quests, only: [:index]
    end
  end

  email_config_routes = proc do
    resources :email_configs, controller: 'api_email_configs', only: [:index]
  end

  department_private_routes = proc do
    resources :departments, only: [] do
      member do
        get :department_head, path: '/head-user'
      end
      collection do
        get :get_department_by_ids
      end
    end
  end

  field_private_api_routes = proc do
    resources :time_sheet_fields, controller: 'time_sheet_fields', :only => :index do
      collection do
        put :update
      end
    end

    resources :problem_task_fields, controller: 'itil/problem_task_fields', only: [] do
      collection do
        put :update
      end
    end

    resources :change_task_fields, controller: 'itil/change_task_fields', only: [] do
      collection do
        put :update
      end
    end

    resources :release_task_fields, controller: 'itil/release_task_fields', only: [] do
      collection do
        put :update
      end
    end

    resources :workspace_form_fields, only: :index, constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :msp) do
      collection do
        put :update
      end
    end
  end

  workspaces_private_routes = proc do
    post 'workspace_views/headers', to: 'workspace_views#save'
    get 'workspace_views/headers', to: 'workspace_views#show'
    put 'workspace_views/set_view_preference', to: 'workspace_views#set_view_preference'
    get 'workspace_filters', to: 'workspace_filters#index'
    post 'workspace_filters', to: 'workspace_filters#create'
    put 'workspace_filters/:id', to: 'workspace_filters#update'
    get 'workspace_filters/:id', to: 'workspace_filters#show',  as: 'workspace_filter'
    delete 'workspace_filters/:id', to: 'workspace_filters#destroy'
    put 'workspace_filters/:id/star', to: 'workspace_filters#star'
    put 'workspace_filters/:id/unstar', to: 'workspace_filters#unstar'
  end

  project_migration_routes = proc do
    put 'projects/migration_data', to: 'api_projects#update_migration_data'
    put 'projects/export', to: 'api_projects#export'
  end

  gallery_pre_req_v2_routes = proc do
    resources :gallery_v2_prerequisites, controller: :gallery_v2_prerequisites do
      collection do
        put :update_cache
      end
    end
  end

  explore_plan_routes = proc do
    resources :explore_plan, path: 'explore-plan', only: [] do
      collection do
        resources :feature_recommendations, path: 'feature-recommendations', only: [] do
          collection do
            get 'most-recommended', action: :most_recommended
            get 'recommended-features', action: :recommended_features
            post 'not-interested', action: :not_interested
          end
        end
        get 'upload-url', action: :upload_url
      end
    end
  end
  private_routes_for(explore_plan_routes)

  getting_started_routes = proc do
    resources :account_onboarding, path: 'getting-started/account', controller: 'getting_started/account_onboarding', only: [] do
      collection do
        post 'save-progress', action: 'save_progress'
        get :meta
        patch 'change-helpdesk-url', action: 'change_helpdesk_url'
        get 'get-progress', action: 'get_progress'
        get 'calendly-invite-url', action: 'calendly_invite_url'
      end
    end
  end
  private_routes_for(getting_started_routes)

  trial_subscriptions_routes = proc do
    resources :trial_subscription, path: 'trial-subscription', controller: 'trial_subscriptions', only: [:create] do
      collection do
        put :cancel
      end
    end
  end
  private_routes_for(trial_subscriptions_routes)

  portal_version_routes = proc do
    resources :portal_versions, path: 'portal-versions', only: [:show, :destroy] do
      collection do
        get :download
        post :draft
        post :publish
        put :preview
        put :reset
      end
    end
  end
  private_routes_for(portal_version_routes)

  portal_routes = proc do
    resources :portals, path: 'portals', only: [:show, :index, :create, :update, :destroy] do
      member do
        get :workspaces
        post :clone
      end
    end
  end
  private_routes_for(portal_routes)

  languages_routes = proc do
    resources :languages, only: [:index] do
      collection do
        post :translate
        post :detect
      end
    end
  end
  private_routes_for(languages_routes)

  dkim_config_routes = proc do
    namespace :admin, path: '/' do
      resources :dkim_configs, path: 'dkim-configs', only: [:index, :create, :show, :destroy] do
        member do
          put :verify
        end
      end
    end
  end

  data_migration_mappings_routes = proc do
    resources(:data_migration_mappings, path: 'data-migration-mappings', only: [:index, :create, :update, :show, :destroy])
  end

  channel_marketplace_routes = proc do
    resources :orchestration, controller: 'channel/marketplace/orchestration_config', only: [] do
      collection do
        get :seedable_data
        get :credentials_search, path: '/credentials/search', to: 'channel/marketplace/orchestration_config#search'
        get :get_credential, path: '/credentials/:credential_id'
      end
    end
    resources :jamf_discovery, path: 'jamf-discovery', controller: 'channel/marketplace/jamf_discovery', only: [] do
      collection do
        post 'verify-credential', action: :verify_credential
        post :sync
        get :'sync-status', action: :sync_status
      end
    end
    resources :orchestration_apps, controller: 'channel/marketplace/orchestration_apps', only: [] do
      collection do
        post 'verify-credential'
        get 'get-fields'
      end
    end
  end

  survey_private_api_routes = proc do
    patch 'surveys/toggle-agent-survey', controller: 'surveys', action: :toggle_agent_survey
  end

  change_management_api_routes = proc do
    resources :change_management, controller: :api_change_management, only: :index do
      collection do
        post :create_draft
        get :status_list
        get :used_status_list
        get :get_fields_data
        post :draft_and_publish
        post :matching_lifecycle
      end
      member do
        get :show
        get :pending_changes
        put :update_draft
        put :toggle_state
        put :publish_draft
        put :update_properties
      end
    end
  end

  change_risk_management_routes = proc do
    resources :change_risk_management, controller: :change_risk_management, only: [] do
      collection do
        get :filter_component_source_data
      end
    end
  end

  debug_log_routes = proc do
    get 'debug-logs', controller: 'debug_logs', action: :logs

    constraints Workspace::Path::WebPath.new do
      scope "ws/:workspace_id", as: 'workspaces' do
        get 'debug-logs', controller: 'debug_logs', action: :logs
      end
    end
  end

  closure_rules_private_routes = proc do
    resources :closure_rules, path: 'closure-rules', only: [:index]
  end

  esm_closure_rules_private_routes = proc do
    resources :closure_rules, only: [] do
      collection do
        put :update_ticket_rules
        put :update_problem_rules
      end
    end
  end

  api_bh_policies_private_routes = proc do
    resources :business_hour_policies, controller: 'business_calendar_policies', only: [:index, :create, :show, :update, :destroy] do
      collection do
        put :reorder
        get :filter_component_source_data
      end
    end
    resources :business_hours, controller: 'business_calendars', only: [:create, :update, :destroy] do # create, update, all_calendars, and destroy only in private api.
      collection do
        get 'all_calendars'
      end
    end
  end
  private_routes_for(api_bh_policies_private_routes)

  workspace_import_routes = proc do
    get "workspaces-import/import-status" => "workspace_import#import_status"
    post "workspaces-import/map-fields" => "workspace_import#map_fields"
    post "workspaces-import/import-data" => "workspace_import#enqueue_job"
    get "workspaces-import/sample-csv" => "workspace_import#sample_csv"
  end

  location_import_routes = proc do
    get "locations-import/import-status" => "location_import#import_status"
    post "locations-import/map-fields" => "location_import#map_fields"
    post "locations-import/import-data" => "location_import#enqueue_job"
    get "locations-import/sample-csv" => "location_import#sample_csv"
  end

  departments_import_routes = proc do
    get "departments-import/import-status" => "departments_import#import_status"
    post "departments-import/map-fields" => "departments_import#map_fields"
    post "departments-import/import-data" => "departments_import#enqueue_job"
    get "departments-import/sample-csv" => "departments_import#sample_csv"
  end

  contact_import_routes = proc do
    get "contacts-import/import-status" => "contact_import#import_status"
    post "contacts-import/map-fields" => "contact_import#map_fields"
    post "contacts-import/import-data" => "contact_import#enqueue_job"
    get "contacts-import/sample-csv" => "contact_import#sample_csv"
  end

  esm_private_common_routes = proc do
    constraints Workspace::Path::WebPath.new do
      scope "ws/:workspace_id", as: 'workspaces', &credentials_route
      scope "ws/:workspace_id", as: 'workspaces', &survey_private_api_routes
      scope "ws/:workspace_id", as: 'workspaces', &surveys
      scope "ws/:workspace_id", as: 'workspaces', &esm_closure_rules_private_routes
      scope "ws/:workspace_id", as: 'workspaces', &custom_object_route
      scope "ws/:workspace_id", as: 'workspaces', &workflow_private_routes
      scope "ws/:workspace_id", as: 'workspaces', &business_rules
      scope "ws/:workspace_id", as: 'workspaces', &change_management_api_routes
      scope "ws/:workspace_id", as: 'workspaces', &change_risk_management_routes
      scope "ws/:workspace_id", as: 'workspaces', &filter_fields_route
      scope "ws/:workspace_id", as: 'workspaces', &api_bh_policies_private_routes
    end
  end

  esm_channel_common_routes = proc do
    constraints Workspace::Path::WebPath.new do
      scope "ws/:workspace_id", as: 'workspaces', &credentials_channel_routes
      scope "ws/:workspace_id", as: 'workspaces', &departments_channel_routes
    end
  end

  esm_public_common_routes = proc do
    constraints Workspace::Path::WebPath.new do
      scope "ws/:workspace_id", as: 'workspaces', &surveys
      scope "ws/:workspace_id", as: 'workspaces', &business_object_public_route
    end
  end

  api_roles_private_routes = proc do
    resources :roles, controller: :api_roles, only: [:index, :show, :create, :update, :destroy] do
      member do
        get :clone
        get :agents
      end
    end
  end

  admin_freshid_private_routes = proc do
    namespace :admin do
      resources :freshid, only: [] do
        collection do
          get :authentications
          get :'org-admins', action: :org_admins
        end
      end
    end
  end

  metrics_routes = proc do
    resources :metrics, only: [] do
      collection do
        post '/:feature_name/:event_type', action: 'post_metrics'
      end
    end
  end
  private_routes_for(metrics_routes)

  change_management_private_api_routes = proc do
    get 'change-management/matching-lifecycle-info', controller: 'api_change_management', action: :matching_lifecycle_info
  end

  user_field_groups_api_routes = proc do
    resources :user_field_groups, path: 'user-field-groups'
  end

  recipe_template_fields_routes = proc do
    resources :recipe_template_fields, only: [] do
      collection do
        get 'missing_fields'
      end
    end
  end

  form_fields_routes = proc do
    resources :form_fields, only: [:create]
  end

  constraints(subdomain: AppConfig[:admin_subdomain], domain: AppConfig['base_domain'][Rails.env]) do
    mount InfraAlertProcessor::Engine => '/api/_/channel/infra-alert-processor'
  end

  marketplace_app_helper_routes = proc do
    post 'data_seeding/:app_name', controller: 'api_integrations/marketplace_app_helpers', action: 'seed_data'
    post 'marketplace_apps/notify_via_email', controller: 'api_integrations/marketplace_app_helpers', action: 'notify_via_email'
    get 'marketplace_apps/account_info', controller: 'api_integrations/marketplace_app_helpers', action: 'account_info'
  end

  private_routes_for(change_management_private_api_routes, scope: '/ws/:workspace_id')
  private_routes_for(closure_rules_private_routes)
  private_routes_for(survey_private_api_routes)
  private_routes_for(survey_private_api_routes)
  private_routes_for(project_migration_routes)
  private_routes_for(api_integrations_routes)
  private_routes_for(ticket_approvals)
  private_routes_for(api_native_integrations_routes)
  private_routes_for(approvals)
  internal_private_routes_for(channel_approvals, namespace: 'channel')
  internal_private_routes_for(channel_time_tracking_routes, namespace: 'channel')
  public_routes_for(approval_public_routes)
  private_routes_for(department_private_routes)
  public_routes_for(api_routes)
  public_routes_for(surveys)
  public_routes_for(esm_public_common_routes)
  private_routes_for(esm_private_common_routes)
  public_routes_for(service_catalog_v2_routes)
  public_routes_for(esm_service_catalog_v2_routes)
  public_routes_for(esm_common_public_routes)
  private_routes_for(email_config_routes)
  private_routes_for(dkim_config_routes)
  private_routes_for(orchestrator_routes)
  public_routes_for(workspaces_public_routes)
  private_routes_for(admin_copilot_routes)
  private_routes_for(data_migration_mappings_routes)
  private_routes_for(cab_private_routes)
  public_routes_for(cab_public_routes)
  public_routes_for(user_public_routes)
  public_routes_for(marketplace_app_helper_routes)
  private_routes_for(workspace_import_routes)
  private_routes_for(location_import_routes)
  private_routes_for(contact_import_routes)
  private_routes_for(departments_import_routes)

  public_routes_for(internal_webhooks, {
    scope: '/internal',
    constraints: lambda {|req| req.subdomains.first.eql? AppConfig[:freshops_subdomain][PodConfig['CURRENT_POD']]}
  })

  private_routes_for(ember_routes)
  private_routes_for(react_routes)
  private_routes_for(vue_routes)
  private_routes_for(private_channel_routes)
  private_routes_for(scenario_automations_private_routes)

  private_routes_for(quest_routes)
  private_routes_for(field_finder_routes)
  private_routes_for(attachment_routes)
  private_routes_for(fulfill_request_routes)
  private_routes_for(requester_private_routes)
  private_routes_for(journey_private_user_routes)
  private_routes_for(change_template_private_routes)
  private_routes_for(api_routes)
  private_routes_for(surveys)
  private_routes_for(business_rules)
  private_routes_for(app_callback_private_routes)
  private_routes_for(csat_response_private_routes)
  private_routes_for(workflow_private_routes)
  private_routes_for(sandbox_private_routes)
  private_routes_for(sandbox_private_routes, scope: '/ws/:workspace_id')
  private_routes_for(audit_logs)
  private_routes_for(custom_translation)
  private_routes_for(board_routes)
  private_routes_for(recent_activity_routes)
  private_routes_for(leaderboard_routes)
  private_routes_for(business_object_route)
  private_routes_for(custom_object_route)
  public_routes_for(business_object_public_route)
  private_routes_for(freshid_private_routes)
  private_routes_for(freshplugs_private_routes)
  private_routes_for(aws_native_app_private_routes)
  private_routes_for(service_catalog_channel_routes)
  private_routes_for(search_private_routes)
  private_routes_for(profile_private_routes)
  private_routes_for(agent_private_routes)
  private_routes_for(user_private_routes)
  public_routes_for(attachment_v2_routes)
  private_routes_for(phone_routes, {
    scope: '/channel/phone'
  })
  private_routes_for(chat_routes, {
    scope: '/channel/chat'
  })

  private_routes_for(freshrelease_routes, {
    scope: 'freshrelease'
  })
  public_routes_for(freshrelease_public_routes)

  private_routes_for(freshdesk_routes, {scope: '/channel/freshdesk'})

  private_routes_for(freshchannel_routes, scope: 'channel')
  internal_private_routes_for(channel_routes, namespace: 'channel')
  internal_private_routes_for(internal_channel_routes, namespace: 'channel/internal')

  account_features_channel_routes = proc do
    resources :account, controller: 'channel/internal/accounts', only: [] do
      collection do
        get :features
      end
    end
  end
  internal_private_routes_for(account_features_channel_routes, namespace: 'channel')
  internal_private_routes_for(service_bot_routes, namespace: 'channel', version: 'channel')
  internal_private_routes_for(channel_marketplace_routes, namespace: 'channel', version: 'channel')
  internal_private_routes_for(iam_user_routes, version: 'channel')
  private_routes_for(collaboration_private_routes)
  private_routes_for(eob_private_routes)
  public_routes_for(eob_public_routes)
  private_routes_for(central_private_routes)
  private_routes_for(predictive_intelligence_routes)
  private_routes_for(freddy_suggestion_routes)
  private_routes_for(field_private_api_routes)
  private_routes_for(fcm_private_routes)
  private_routes_for(integration_widget_routes)
  private_routes_for(ms_private_routes)
  private_routes_for(gallery_pre_req_v2_routes)
  private_routes_for(group_private_routes)
  private_routes_for(debug_log_routes)
  private_routes_for(collaboration_config_private_routes)
  private_routes_for(api_roles_private_routes)
  private_routes_for(esm_enabled_private_routes)
  private_routes_for(archival_config_routes)
  private_routes_for(data_migration)
  internal_private_routes_for(esm_channel_common_routes, namespace: 'channel/internal', version: 'channel')
  internal_private_routes_for(central_payload_routes, namespace: 'channel/internal', version: 'channel')
  internal_private_routes_for(global_credentials_channel_routes, namespace: 'channel', version: 'channel')
  internal_private_routes_for(agents_list_channel_route, namespace: 'channel', version: 'channel')
  private_routes_for(sample_data_loader_private_routes)
  private_routes_for(admin_freshid_private_routes)
  private_routes_for(user_field_groups_api_routes)
  private_routes_for(recipe_template_fields_routes)
  private_routes_for(form_fields_routes, scope: '/ws/:workspace_id')
  private_routes_for(workspaces_private_routes)
  private_routes_for(freshworks_support_private_routes)
  private_routes_for(post_incident_reports_admin_config_routes)
  private_routes_for(post_incident_reports_config_view_routes)

  location_import_routes = proc do
    get "locations-import/import-status" => "location_import#import_status"
    post "locations-import/map-fields" => "location_import#map_fields"
    post "locations-import/import-data" => "location_import#enqueue_job"
    get "locations-import/sample-csv" => "location_import#sample_csv"
  end

  private_routes_for(location_import_routes)

  # do we need these?
  scope '/api', defaults: { version: 'v2', format: 'json' }, constraints: { format: /(json|$^)/ } do
    match '*route_not_found.:format', to: 'four_oh_four#route_not_found', via: :all
    match '*route_not_found',         to: 'four_oh_four#route_not_found', via: :all
  end

end

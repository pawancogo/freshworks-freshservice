# frozen_string_literal: true

Ticket::Engine.routes.draw do

  ticket_routes = proc do
    namespace :ticket, path: '' do
      resources :tickets do
        collection do
          get :fetch_drop_down_values
          put :set_view_preference
          put :quick_assign
          post :filtered_index
          get :agent_groups
          get :filter
          post :export
          delete :delete_forever
          delete :empty_trash
          get :fetch_all_ws_status
        end
        member do
          put :restore
          put :move_workspace, to: 'tickets#move_ws'
          put :acknowledge
          get :conversations, to: 'conversations#ticket_conversations'
          post :reply, to: 'conversations#reply'
          post :notes, to: 'conversations#create'
          post :collab_note, to: 'conversations#create_collab_note', path: 'collab-note'
          post :communication_note, to: 'communications#create_communication_note', path: 'communication-note'
          post :reply_document, to: 'conversations#reply_document', path: 'reply-document'
          post :create_child_ticket, to: 'tickets#create', defaults: { actual_action: 'create_child_ticket' }
          post :create_parent_ticket, to: 'tickets#create', defaults: { actual_action: 'create_parent_ticket' }
          get :export_activities
          get :activities
          get :csat_response
          post :split_ticket
          put :unarchive
          get :attachment_list, path: 'linked-attachments'
          get :eval_sr_business_rule, path: 'eval-sr-rule'
        end
        resources :time_entries, except: [:new, :edit]
        resources :requested_items, only: [:index, :update, :create]
      end

      delete '/conversations/:conversation_id/attachments/:id'  => "ticket_attachments#destroy"
      delete '/tickets/:ticket_id/attachments/:id'  => "ticket_attachments#destroy"

      resources :conversations, path: 'conversations', except: [:new, :edit, :show, :index, :create]

      resources :ticket_fields, only: [:index] do
        collection do
          post :sources
        end
      end

      get "(:type)/time_entries" => 'time_entries#time_entries', defaults: { format: 'json' }, constraints: {type: /(ticket)/}

      resources :ticket_statuses, only: [:index]

      get "ticket_form_fields" => 'tickets#api_form_fields', type: 'ticket'


      resources :ticket_field_suggester, only: [] do
        collection do
          put :change_field_status
          post :save
          get :fetch_fields
          patch :update_confidence_for_field
          get :fetch_accuracy_for_all_confidence_thresholds
          patch :toggle
          post :toggle_for_ticket
          get :enable
        end
      end

      # These routes are added already in line 36
      # resources :tickets, controller: 'tickets', only: [] do
      #   resources :requested_items, only: [:update], controller: 'requested_items'
      # end
    end
  end

  ticket_routes_esm = proc do
    namespace :ticket, path: '' do
      get 'ticket_form_fields' => 'tickets#api_form_fields', type: 'ticket'
    end
  end

  ticket_fields_channel = proc do
    get 'ticket-form-fields' => 'ticket/channel/ticket_form_fields#api_form_fields', type: 'ticket'
  end

  internal_channel_routes = proc do
    scope module: 'ticket' do
      namespace :channel do
        namespace :internal do
          resources :tickets, only: [:show]
        end
      end
    end
  end

  ticket_private_routes = proc do
    namespace :ticket, path: '' do
      resources :tickets, only: [] do
        collection do
          post :spam_multiple
          post :unspam_multiple
          post :close_multiple
          put :assign_multiple
          put :pick_up
          put :execute_scenario
          put :quick_action
          put :restore_multiple
          delete :delete_multiple
          put :unwatch_multiple, to: 'ticket_subscriptions#unwatch_multiple'
          put :move_workspace
          put 'intelligent-assign-multiple', to: 'tickets#intelligent_assign_multiple'
          # put :watch_multiple, to: 'ticket_subscriptions#watch_multiple'
        end
        member do
          put :spam
          put :unspam
          put :close
          get :watchers, to: 'ticket_subscriptions#index'
          put :unwatch, to: 'ticket_subscriptions#unwatch'
          post :watch, to: 'ticket_subscriptions#create'
          # from email notification
          get :unsubscribe, to: 'ticket_subscriptions#unsubscribe'
          get :latest_note
          put :properties
          put :promote_to_mi
          put :demote_mi
          get 'suggest/initiating-change', to: 'suggest/initiating_changes#index'
          get 'suggest/initiating-change/preview', to: 'suggest/initiating_changes#preview'
          get 'suggest-agent', to: 'suggest_agent#suggest'
        end
        resources :time_entries, only: [] do
          collection do
            get :meta
          end
          member do
            put :'toggle-timer'
          end
        end
        resources :sharers, only: [:index, :create, :destroy] do
          member do
            put :'email-notification'
          end
          collection do
            get :'auto-suggest'
          end
        end
        resources :outgoing_email_failures, only: [:index], path: '/outgoing-email-failures' do
          collection do
            put :dismiss
          end
        end
      end
      get 'ticket-association-fields' => 'tickets#api_association_fields', type: 'ticket'
    end
  end

  ember_routes = proc do
    scope :search do
      get 'tickets/filter/:search_field', to: 'search/v2/tickets#index'
    end
  end

  tickets_private_routes = proc do
    namespace :ticket, path: '' do
      resources :tickets do
        member do
          get :list_problems
          get :associated_problem
          put :link_problem
          put :unlink_problem
          get :list_changes
          get :associated_change
          get :recent_tickets
          get :tabs
          get :child_tickets_count
          get 'field-suggestion'
          get :associated_assets
          get 'impacted-services'
          put :associate_assets
          put :'associate-impacted-services'
          put 'detach-asset'
          put :replace_asset
          get 'child-tickets', to: 'related_tickets#fetch_child_tickets'
          get :parent_ticket, to: 'related_tickets#fetch_parent_ticket'
          get :suggest_child_tickets, to: 'related_tickets#suggest_child_tickets'
          get :suggest_parent_tickets, to: 'related_tickets#suggest_parent_tickets'
          delete :remove_child, to: 'related_tickets#remove_minor_ticket'
          delete :remove_parent, to: 'related_tickets#remove_major_ticket'
          post 'associate-child-tickets', to: 'related_tickets#associate_child_tickets'
          post 'associate-parent-ticket', to: 'related_tickets#associate_parent_ticket'
          get :adjacent_tickets
          get :score
          get :list_reply_emails
          put :detected_language, path: 'detected-language'
          put :user_preferences, path: 'user-preferences'
          put 'drop-notifications'
          put 'record-notifications'
        end
        collection do
          post 'inline-images', to: 'inline_images#create'
        end
        get :active_requested_documents, controller: 'requested_items'
        get :document_fulfillment_settings, controller: 'requested_items'
        resources :requested_items, only: [:index, :show, :create, :edit, :destroy], controller: 'requested_items' do
          member do
            patch :update_stage
            get :"template-properties", action: 'template_properties'
            post :'generate-document', action: 'generate_document'
            get :'fetch-draft-document', action: 'fetch_draft_document'
            get :'active-requested-document', action: 'active_requested_document'
            post :'document-preview', action: 'document_preview'
            get :'fetch-update-preview', action: 'fetch_update_preview'
            get :'custom-attachment-fields', action: 'custom_attachment_fields'
          end
        end
      end
      resources :bulk_ticket_actions, only: [] do
        collection do
          put :update_multiple
        end
      end
      resources :merge_tickets, only: [] do
        collection do
          post :complete_merge
          post :merge
        end
      end
      resources :ticket_filters, except: [:new, :edit] do
        member do
          put :star
          put :unstar
        end
      end
      resources :templates, only: [:index, :show], path: '/ticket-templates'
    end
  end

  migration_routes = proc do
    namespace :ticket, path: '' do
      resources :tickets, controller: 'channel/migration/tickets', only: [:create, :update] do
        member do
          post :reply, to: 'conversations#reply'
          post :notes, to: 'conversations#create'
        end
      end
    end
  end

  ticket_association_private_routes = proc do
    resources :tickets, only: [] do
      resources :problems, controller: 'ticket/problems', only: [:index, :update]
      resources :changes, controller: 'ticket/changes', only: [:index, :update] do
        collection do
          put :associate
        end
      end
      resources :oncall_responders, path: 'oncall-responders', controller: 'ticket/oncall_responders', only: [:create]
      get '/purchase-orders', controller: 'ticket/purchase_orders', action: :index
      resources :journey_requests, path: 'journey-requests', controller: 'ticket/journey_requests', only: [:index]
    end
  end

  phone_routes = proc do
    namespace :ticket, path: '' do
      resources :recent_tickets, controller: 'channel/phone/recent_tickets', only: [:index]
    end
  end

  freshdesk_routes = proc do
    namespace :ticket, path: '' do
      get "ticket_form_fields" => 'channel/freshdesk/tickets#api_form_fields', type: 'ticket'
      resources :tickets, controller: 'channel/freshdesk/tickets', only: [:show, :create, :update, :destroy] do
        member do
          post :notes, to: 'channel/freshdesk/conversations#create', only:[:create]
          get :conversations, to: 'channel/freshdesk/conversations#ticket_conversations'
          get 'freshdesk-conversations', to: 'channel/freshdesk/conversations#freshdesk_ticket_conversations'
          get :requested_items
          get :ticket_freshdesk
        end
      end
    end
  end

  service_bot_routes = proc do
    namespace :ticket, path: '' do

      resources :tickets, controller: 'channel/service_bot/tickets', only: [:create, :show, :update, :index] do
        collection do
          get :filter
        end
        member do
          post :reply, to: 'channel/conversations#reply'
          post :notes, to: 'channel/conversations#create'
        end
      end
      resources :ticket_fields, controller: 'channel/ticket_fields', only: [:index]
    end
  end

  ticket_personalised_column_views = proc do
    namespace :ticket, path: '' do
      resources :personalised_columns_views, path: 'ticket_personalised_columns_views',
                except: [:index, :new, :create, :edit, :update, :show, :destroy] do
        collection do
          post :save
          patch :save, action: :save_frozen_columns
        end
      end
    end
  end

  search_private_routes = proc do
    namespace :ticket, path: '' do
      namespace :search do
        resources :tickets, only: [:index]
        resources :tickets_global_search, only: [:index]
      end
    end
  end

  service_catalog_v2_routes = proc do
    namespace :ticket, path: 'service_catalog' do
      post :"items/:item_id/place_request", controller: :request_items, action: :create
    end
  end

  service_catalog_private_routes = proc do
    resources :service_items, path: 'catalog/service-items', controller: 'ticket/request_items', only: [:index, :show] do
      member do
        get 'additional-items'
        get :availability
        get 'applicable-workspaces', constraints: FreshserviceSdk::Msp::RoutingConstraint.new(mode: :msp)
      end
    end
    post :"catalog/service-items/:item_id/place-request", controller: 'ticket/request_items', action: :create
    get :"service-categories", path: 'catalog/service-categories', controller: 'ticket/request_items', action: :categories
    get :"catalog/service-categories/:id/children", path: 'catalog/service-categories/:id/children', controller: 'ticket/request_items', action: :children
  end

  private_ticket_routes = proc do
    namespace :ticket, path: '' do
      resources :tickets, only: [] do
        collection do
          post :headers, to: 'personalised_columns_views#save'
          get :headers, to: 'personalised_columns_views#show'
        end
      end
    end
  end

  sidepanel_ticket_routes = proc do
    namespace :ticket, path: '' do
      resources :tickets, only: [] do
        member do
          get :ticket_associations, to: 'tickets#mappings', path: '/mappings'
          get :load_ticket, to: 'tickets#load_miniature_ticket_details'
          get :fetch_conversations, to: 'conversations#fetch_conversations'
        end
      end
    end
  end

  conversation_routes = proc do
    namespace :ticket, path: '' do
      resources :tickets do
        member do
          post :forward, to: 'conversations#forward'
          get :reply_draft, to: 'conversations#get_reply_draft'
          post :reply_draft, to: 'conversations#save_reply_draft'
          delete :reply_draft, to: 'conversations#clear_reply_draft'
          get :reply_template, to: 'conversations#reply_template', path: '/reply-template'
          get :reply_ai_options, to: 'conversations#reply_ai_options', path: '/reply-ai/options'
          get :forward_template, to: 'conversations#forward_template', path: '/forward-template'
        end
      end
      resources :conversations do
        member do
          get :forward_template, to: 'conversations#note_forward_template', path: '/forward-template'
          get :private_note_reply, path: '/private-reply-template'
          get :private_note_forward, path: '/private-forward-template'
          patch :restore
        end
      end
    end
  end

  ticket_approvals = proc do
    resources :tickets, only: [] do
      resources :approval_groups, controller: 'ticket/ticket_approval_groups', only: [:create, :update], path: 'approval-groups' do
        member do
          put :cancel
        end
      end
      resources :approval_chains, controller: 'ticket/ticket_approval_chains', only: [:index, :update], path: 'approval-chains'
    end
  end

  pir_approvals = proc do
    resources :tickets, only: [] do
      resources :post_incident_reports, path: 'post-incident-reports', controller: 'ticket/post_incident_reports', only: [] do
      resources :approval_groups, controller: 'ticket/pir_approval_groups', only: [:create, :update], path: 'approval-groups' do
        member do
          put :cancel
        end
      end
      resources :approval_chains, controller: 'ticket/pir_approval_chains', only: [:index, :update], path: 'approval-chains' do
        member do
          put :cancel
        end
      end
      resources :approvals, controller: 'ticket/pir_approvals', only: [:index, :update], path: 'approvals' do
        member do
          put :cancel
          put :resend
        end
      end
    end
    end
  end

  ticket_approvals_public_routes = proc do
    resources :tickets, only: [] do
      resources :approval_groups, controller: 'ticket/ticket_approval_groups', only: [:create, :update, :index], path: 'approval-groups'
      resource :approval_chains, controller: 'ticket/ticket_approval_chains', only: [:update], path: 'approval-chain-rule'
    end
  end

  freddy_tickets_private_api_routes = proc do
    namespace :ticket, path: '' do
      resources :tickets, controller: 'freddy_tickets', only: [] do
        member do
          get 'freddy-suggestions', action: :solution_articles
          post 'generate-article-summary', action: :generate_article_summary
          post 'generate-ticket-summary', action: :generate_ticket_summary
          post 'resolved-similar-tickets-summary', action: :resolved_similar_tickets_summary
          post 'generate-resolution-notes', action: :generate_resolution_notes
          post 'reply-suggestion', action: :reply_suggestion
          post 'generate-copilot-report', action: :generate_copilot_report
        end
      end
    end
  end

  ticket_board_view_routes = proc do
    resources :board_view, path: 'board-view', only: [] do
      collection do
        get :tickets, to: 'ticket/tickets#board_view'
      end
    end
  end

  post_incident_report_routes = proc do
    resources :"post_incident_reports", path: 'post-incident-reports', controller: 'ticket/post_incident_reports', only: [:index] do
      collection do
        put :'set-view-preference'
      end
    end

    scope module: 'post_incident_report' do
      resources :"post_incident_reports", path: 'post-incident-reports', only: [] do
        collection do
          post :headers, to: 'personalised_columns_views#save'
          get :headers, to: 'personalised_columns_views#show'
        end
      end
    end

    namespace :ticket, path: '' do
      resources :tickets, only: [] do
        resources :post_incident_reports, path: 'post-incident-reports', except: [:new, :edit, :index] do
          collection do
            get :templates
            post :'generate-summary'
            get :'freddy-report-state'
            get :reviewers
          end
          member do
            post :export
          end

          # PIR Sharers routes
          resources :sharers, only: [:index, :create], controller: 'pir_sharers', path: 'sharers' do
            collection do
              delete '/', action: :destroy
              delete :all
            end
          end
        end
      end
    end
  end

  ticket_promote_demote_public_routes = proc do
    namespace :ticket, path: '' do
      resources :tickets do
        member do
          put :promote, to: 'tickets#promote_to_mi'
          put :demote, to: 'tickets#demote_mi'
        end
      end
    end
  end

  post_incident_report_templates_routes = proc do
    scope module: 'post_incident_report' do
      resources :post_incident_reports, path: 'post-incident-reports', only: [] do
        collection do
          get :templates, path: 'templates', controller: 'templates', action: :all_templates
        end
      end
    end
  end

  post_incident_report_templates_admin_routes = proc do
    scope module: 'post_incident_report' do
      resources :post_incident_reports, path: 'post-incident-reports', only: [] do
        collection do
          resources :templates, except: [:new, :edit] do
            collection do
              put :'mark-as-primary'
              get :'download-sample-file'
              get :'fetch-transformed-content'
            end
            member do
              post :export
            end
          end
        end
      end
    end
  end

  post_incident_report_templates_admin_public_routes = proc do
    scope module: 'post_incident_report' do
      resources :post_incident_reports, path: 'post-incident-reports', only: [] do
        collection do
          resources :templates, except: [:new, :edit] do
            member do
              put :'mark-as-primary'
              post :export
            end
          end
        end
      end
    end
  end

  post 'api/v2/merge-tickets' => 'ticket/merge_tickets#complete_merge'

  merge_tickets_public_routes = proc do
    post 'merge_tickets' => 'ticket/merge_tickets#complete_merge'
  end

  public_routes_for(merge_tickets_public_routes)
  public_routes_for(ticket_routes)
  public_routes_for(service_catalog_v2_routes)
  public_routes_for(ticket_approvals_public_routes)

  # TODO: Remove line numbers before DOD
  private_routes_for(ember_routes) #1265
  private_routes_for(ticket_private_routes) #1267
  private_routes_for(ticket_association_private_routes) #1268
  private_routes_for(private_ticket_routes) #1275
  private_routes_for(ticket_personalised_column_views) #1280
  private_routes_for(ticket_routes) #1278
  private_routes_for(search_private_routes) #1294
  private_routes_for(sidepanel_ticket_routes) #1322
  private_routes_for(tickets_private_routes) #1323
  private_routes_for(conversation_routes) #1327
  private_routes_for(ticket_board_view_routes)
  private_routes_for(service_catalog_private_routes)
  private_routes_for(freddy_tickets_private_api_routes)
  private_routes_for(post_incident_report_routes)
  private_routes_for(post_incident_report_templates_routes)
  private_routes_for(ticket_approvals)
  private_routes_for(pir_approvals)
  public_routes_for(ticket_approvals_public_routes)
  public_routes_for(ticket_promote_demote_public_routes)

  private_routes_for(phone_routes, {
    scope: '/channel/phone'
  })
  private_routes_for(freshdesk_routes, {scope: '/channel/freshdesk'})
  internal_private_routes_for(service_bot_routes, namespace: 'channel', version: 'channel')
  internal_private_routes_for(migration_routes, namespace: 'channel/migration', version: 'channel/migration')
  internal_private_routes_for(internal_channel_routes, version: 'channel')
  constraints Workspace::Path::WebPath.new do
    private_routes_for(post_incident_report_templates_admin_routes, { scope: '/ws/:workspace_id' })
    public_routes_for(post_incident_report_templates_admin_public_routes)
    private_routes_for(ticket_routes_esm, { scope: '/ws/:workspace_id' })
    public_routes_for(ticket_routes_esm, { scope: '/ws/:workspace_id' })
    internal_private_routes_for(ticket_fields_channel, version: 'channel', namespace: 'channel/internal/ws/:workspace_id')
  end
end

# HACK: Adding Helpdesk::TicketsController routes directly to Main application
Helpkit::Application.routes.draw do

  # LEGACY ROUTES - START
  esm_common_routes = proc do
    resources :ticket_fields, only: :index do
      collection do
        put :update
      end
    end
  end

  form_template_routes = proc do
    scope :admin do
      resources :ticket_templates, controller: 'itil/ticket_templates' do
        member do
          get :clone_template
        end
        collection do
          get :search_templates
          get :accessible_templates
        end
      end
    end
  end

  esm_common_routes.call()

  post '/helpdesk/tickets/execute_scenario(/:id)(.:format)' => 'helpdesk/tickets#execute_scenario' # For mobile apps backward compatibility

  namespace :helpdesk do
    post '/tickets/collab/:id/notify' => 'collab_tickets#notify'
    get '/tickets/collab/:id/convo_token' => 'collab_tickets#convo_token'

    resources :fd_tickets, only: [:fd_notes, :fd_ticket] do
      member do
        get :fd_notes
        get :fd_ticket
      end
    end

    resources :tickets do
      collection do
        get :user_tickets
        delete :empty_trash
        delete :empty_spam
        delete :delete_forever
        get :user_ticket
        post :custom_search
        post :export_csv
        post :latest_ticket_count
        post :add_requester
        get :filter_options
        get :full_paginate
        get :summary
        get :update_multiple_tickets
        get :configure_export
        get :custom_view_save
        post :assign_to_agent
        # patch :quick_assign
        post :apply_template
        get :ticket_properties
        get :show_scenarios
        patch :apply_workspace
      end

      member do
        get :reply_to_conv
        get :forward_conv
        get :view_ticket
        put :assign
        put :restore
        put :spam
        put :unspam
        post :close
        post :execute_scenario
        put :close_multiple
        put :pick_tickets
        put :change_due_by
        post :split_the_ticket
        get :status
        post :merge_with_this_request
        get :print
        get :latest_note
        delete :clear_draft
        post :save_draft
        put :update_ticket_properties
        get :component
        get :show_scenarios
        get :prevnext
        post :create # For Mobile apps backward compatibility.
        get :fetch_all_children
        put :move_workspace
      end

      resources :conversations do
        collection do
          post :reply
          post :forward
          post :note
          post :send_and_set_as
          get :full_text
        end
      end

      resources :notes do
        collection do
          get :since
          get :agents_autocomplete
        end

        member do
          put :restore
        end
      end

      resources :subscriptions do
        collection do
          post :create_watchers
          get :unsubscribe
          delete :unwatch
          delete :unwatch_multiple
        end
      end

      resources :reminders
      resources :time_sheets do
        member do
          put :toggle_timer
        end
      end
    end

    resources :bulk_ticket_actions do
      collection do
        post :update_multiple
        put :execute_scenario
      end
    end

    resources :merge_tickets do
      collection do
        post :complete_merge
        post :merge
        post :bulk_merge
      end
    end

    resources :reminders do
      member do
        put :complete
        put :restore
      end
    end

    resources :time_sheets do
      member do
        put :toggle_timer
      end
    end

    get '/tickets/filter/:filter_name' => 'tickets#index', as: :filter_view_default
    get '/tickets/view/:filter_key' => 'tickets#index', as: :filter_view_custom
    get '/tickets/filter/requester/:requester_id' => 'tickets#index', as: :requester_filter
    get '/tickets/filter/customer/:customer_id' => 'tickets#index', as: :customer_filter
    get '/tickets/filter/company/:company_id' => 'tickets#index', as: :company_filter
    get '/tickets/get_solution_detail/:id' => 'tickets#get_solution_detail'
    get '/tickets/filter/tags/:tag_id' => 'tickets#index', as: :tag_filter
    get '/tickets/filter/reports/:report_type' => 'tickets#index', as: :reports_filter

    # For mobile apps backward compatibility.
    get '/subscriptions' => 'subscriptions#index'
    delete '/tickets/delete_forever/:id(.:format)' => 'tickets#delete_forever'
    # Mobile apps routes end.
  end

  patch '/helpdesk/tickets/quick_assign/:id' => "helpdesk/tickets#quick_assign", as: :quick_assign_helpdesk_tickets

  get '/helpdesk/similar_tickets/partial/details_modal' => 'helpdesk/tickets#similar_tickets_details_modal'

  namespace :public do
    resources :tickets do
      resources :notes
    end
  end

  namespace :mobile do
    resources :tickets do
      collection do
        get :ticket_properties
        get :load_reply_emails
        get :get_filtered_tickets
        get :mobile_filter_count
        get '/ticket_properties/:id' => 'tickets#ticket_properties'
      end
    end
  end

  scope :itil do
    resources :ticket_templates, controller: 'itil/ticket_templates' do
      member do
        get :clone_template
      end
      collection do
        get :search_templates
        get :accessible_templates
      end
    end
  end

  # Itil ticket routes
  namespace :itil do

    resources :tickets do
      member do
        put :link_problem
        put :unlink_problem
        get :list_problems
        put :attach_ci
        put :replace_ci
        put :link_change
        put :unlink_change
        get :list_changes
        put :link_project
        put :unlink_project
        get :list_projects
        get :view_tab
        get :render_activities
        post :record_notifications
        post :drop_notifications
        get :notifications_status
        get :rhs_menu
        get :load_freshrelease_modals
      end
      resources :time_sheets do
        member do
          put :toggle_timer
        end
      end
    end

    resources :related_tickets do
      member do
        post :associate_ticket
        post :remove_major_ticket
        post :remove_minor_ticket
        get :search_tickets
        get :show_child_overlay
        get :copy_parent_data
        post :create_child_ticket
        post :child_service_request
      end
      collection do
        patch :apply_workspace
      end
    end
  end

  # Requested items routes

  match '/helpdesk/tickets/:service_request_id/requested_items.:format' => 'catalog/request_items#ticket_request_items', via: :get

  namespace :catalog do
    resources :request_items do
      collection do
        get :fetch_catalog_items
        get :fetch_paginated_items
        get :search_catalog_items
        get :paginate_searched_items
        post :add_additional_items
      end
      member do
        post :find_availability
        post :purchase_order
        post :service_request,:action => :purchase_order
        get :fetch_requested_item
        delete :detach_requested_item
        put :update_requested_item
        get :additional_items
        patch :update_stage
      end
    end
  end

  # Requested items routes

  # LEGACY ROUTES - END

  # PIR Email Redirect Endpoint
  namespace :shared do
    resources :post_incident_reports, only: [:show], param: :access_token, path: 'post-incident-reports'
  end

  esm_routes_for(esm_common_routes)
  esm_routes_for(form_template_routes)

end

# frozen_string_literal: true

StatusPage::Engine.routes.draw do

  status_page_routes = proc do
    scope 'ws/:workspace_id', constraints: { workspace_id: /[0-9]+/ } do
      resources :status_pages, path: 'status-pages', only: %i[create index]
    end

    # Services route
    scope '/status-pages' do
      resources :services, only: %i[index]
    end

    # Ticket routes
    resources :tickets, only: [] do
      # Multi-page: list all incidents across status pages for this ticket
      resources :incidents, only: %i[index], path: 'status-pages/incidents', controller: 'accounts/tickets/incidents'

      # Single-page: manage incidents for a specific status page
      resources :status_pages, only: [], path: 'status-pages' do
        resources :incidents, only: %i[show create update destroy] do
          resources :incident_updates, as: :updates, path: 'updates', only: %i[index create update destroy]
        end
        resources :templates, only: [], path: 'incidents/templates', controller: 'templates/incident_templates' do
          member do
            get :preview
          end
        end
      end

      resources :status_pages, only: [], path: 'pages' do
        scope :status do
          get 'publishable-services', to: 'service_components/tickets/tickets#publishable_itam_services'
        end
      end
    end

    # Change routes
    resources :changes, only: [] do
      # Multi-page: list all maintenances across status pages for this change
      resources :maintenances, only: %i[index], path: 'status-pages/maintenances', controller: 'accounts/changes/maintenances'

      # Single-page: manage maintenances for a specific status page
      resources :status_pages, only: [], path: 'status-pages' do
        resources :maintenances, only: %i[show create update destroy], controller: 'change/maintenances' do
          resources :maintenance_updates, path: 'updates', only: %i[index create update destroy], controller: 'change/maintenance_updates'
        end
        resources :templates, only: [], path: 'maintenances/templates', controller: 'templates/change/maintenance_templates' do
          member do
            get :preview
          end
        end
      end

      resources :status_pages, only: [], path: 'pages' do
        scope :status do
          get 'publishable-services', to: 'service_components/changes/changes#publishable_itam_services'
        end
      end
    end

    # Maintenance Window routes
    resources :maintenance_windows, only: [], path: 'maintenance-windows' do
      # Multi-page: list all maintenances across status pages for this maintenance window
      resources :maintenances, only: %i[index], path: 'status-pages/maintenances', controller: 'accounts/maintenance_windows/maintenances'

      # Single-page: manage maintenances for a specific status page
      resources :status_pages, only: [], path: 'status-pages' do
        resources :maintenances, only: %i[show create update destroy], controller: 'maintenance_window/maintenances' do
          resources :maintenance_updates, path: 'updates', only: %i[index create update destroy], controller: 'maintenance_window/maintenance_updates'
        end
        resources :templates, only: [], path: 'maintenances/templates', controller: 'templates/maintenance_window/maintenance_templates' do
          member do
            get :preview
          end
        end
      end

      resources :status_pages, only: [], path: 'pages' do
        scope :status do
          get 'publishable-services', to: 'service_components/maintenance_windows/maintenance_windows#publishable_itam_services'
        end
      end
    end
  end

  internal_channel_routes = proc do
    namespace :channel do
      scope '/status-pages', as: :status_page do
        resources :tickets, only: [:update]
        resources :maintenance_windows, path: 'maintenance-windows', only: %i[update]
      end
      scope 'ws/:workspace_id', constraints: { workspace_id: /[0-9]+/ } do
        resources :status_pages, path: 'status-pages', only: %i[update destroy]
      end
    end
  end

  status_page_public_routes = proc do
    resources :tickets, only: [] do
      resources :status_pages, only: [], path: 'pages' do
        scope :status do
          get 'publishable-services', to: 'service_components/tickets/tickets#publishable_services'
          resources :incidents, only: %i[show create update destroy] do
            resources :incident_updates, as: :updates, path: 'updates', only: %i[index create update destroy]
          end
        end
      end
    end

    resources :maintenance_windows, only: [], path: 'maintenance-windows' do
      resources :status_pages, only: [], path: 'pages' do
        scope :status do
          get 'publishable-services', to: 'service_components/maintenance_windows/maintenance_windows#publishable_services'
          resources :maintenances, only: %i[show create update destroy], controller: 'maintenance_window/maintenances' do
            resources :maintenance_updates, path: 'updates', only: %i[index create update destroy], controller: 'maintenance_window/maintenance_updates'
          end
        end
      end
    end

    resources :changes, only: [] do
      resources :status_pages, only: [], path: 'pages' do
        scope :status do
          get 'publishable-services', to: 'service_components/changes/changes#publishable_services'
          resources :maintenances, only: %i[show create update destroy], controller: 'change/maintenances' do
            resources :maintenance_updates, path: 'updates', only: %i[index create update destroy], controller: 'change/maintenance_updates'
          end
        end
      end
    end
  end

  def public_routes_for(_api_routes, options = {})
    _itildesk_api_ do
      local_scope = options.delete(:scope) || ''

      scope '/v2', as: :api_v2 do
        scope local_scope, options, &_api_routes
      end
    end
  end

  public_routes_for(status_page_public_routes)
  private_routes_for(status_page_routes)
  internal_private_routes_for(internal_channel_routes)
end

# frozen_string_literal: true
Itam::Engine.routes.draw do
  associate_ci_routes = proc do
    resources :tickets, only: [], param: :id do
      member do
        put 'associate-ci', to: 'ticket_ci_associations#associate', defaults: { type: 'itil_tickets' }
        get 'associated-cis', to: 'ticket_ci_associations#associated_cis', defaults: { type: 'itil_tickets' }
        put 'disassociate-ci', to: 'ticket_ci_associations#disassociate', defaults: { type: 'itil_tickets' }
        get 'find-replacement', to: 'ticket_ci_associations#find_replacement', defaults: { type: 'itil_tickets' }
      end

      collection do
        post 'fulfill-device', to: 'service_request_fulfillments#fulfill_device'
        post 'fulfill-software', to: 'service_request_fulfillments#fulfill_software'
      end
    end

    # Resourceful route for Problems
    resources :problems, only: [], param: :problem_id do
      member do
        put 'associate-ci', to: 'problem_ci_associations#associate', defaults: { type: 'itil_problems' }
        get 'associated-cis', to: 'problem_ci_associations#associated_cis', defaults: { type: 'itil_problems' }
        put 'disassociate-ci', to: 'problem_ci_associations#disassociate', defaults: { type: 'itil_problems' }
      end
    end

    # Resourceful route for Changes
    resources :changes, only: [], param: :change_id do
      member do
        put 'associate-ci', to: 'change_ci_associations#associate', defaults: { type: 'itil_changes' }
        get 'associated-cis', to: 'change_ci_associations#associated_cis', defaults: { type: 'itil_changes' }
        put 'disassociate-ci', to: 'change_ci_associations#disassociate', defaults: { type: 'itil_changes' }
      end
    end

    # Resourceful route for Releases
    resources :releases, only: [], param: :release_id do
      member do
        put 'associate-ci', to: 'release_ci_associations#associate', defaults: { type: 'itil_releases' }
        get 'associated-cis', to: 'release_ci_associations#associated_cis', defaults: { type: 'itil_releases' }
        put 'disassociate-ci', to: 'release_ci_associations#disassociate', defaults: { type: 'itil_releases' }
      end
    end

    # Resourceful route for Contracts
    resources :contracts, only: [], param: :id do
      member do
        put 'associate-ci', to: 'contract_ci_associations#associate'
      end
    end

    resources :cmdb_request, only: [], param: :id do
      member do
        delete 'destroy', to: 'cmdb_requests#destroy'
      end
    end
  end

  private_routes_for(associate_ci_routes)

  internal_channel_routes = proc do
    scope 'internal' do
      get 'associations-check', to: '/channel/itam/internal/associations_check#associations_check'
    end
  end

  internal_private_routes_for(internal_channel_routes, namespace: 'channel')
end

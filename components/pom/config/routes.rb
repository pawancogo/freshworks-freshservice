# frozen_string_literal: true

Pom::Engine.routes.draw do

  pom_public_routes = proc do
    # resources :purchase_orders
    resources :purchase_orders, only: [:show, :create, :index, :destroy, :update], controller: 'pom/purchase_orders', constraints: { id: /\d+/ } do
      collection do
        get :search_po
        post :po_feedback
      end
      member do
        get :generate_pdf
        patch :send_for_approval
        get :approvals
        patch "resend_approval/:approvals_id", action: 'resend_approval'
        patch "cancel_approval/:approvals_id", action: 'cancel_approval'
        get :products
        patch :receive
        get  :assets_summary
        get :inventory_summary
        post :add_assets
        patch :update_asset
        put :move_workspace
      end

      # PO -> {ticket | asset | contract} association
      resources :tickets, controller: "pom/purchase_order_tickets", only: [:index, :create] do
        collection do
          delete :destroy
        end
      end
      # resources :contracts, controller: "pom/purchase_order_contracts", only: [:index, :create] do
      #   collection do
      #     delete :destroy
      #   end
      # end
      resources :assets, controller: "pom/purchase_order_assets", only: [:index, :create] do
        collection do
          delete :destroy
        end
      end
      resources :devices, controller: 'pom/purchase_order_devices', only: [:index, :create] do
        collection do
          delete :destroy
        end
      end
      resources :parts, controller: 'pom/purchase_order_parts', only: [:index, :create] do
        collection do
          delete :destroy
        end
      end
      resources :purchase_order_attachments, only: [:index, :create, :destroy], controller: "pom/purchase_order_attachments"
      post :attach, controller: "pom/purchase_order_attachments"
    end

    # {ticket | asset | contract} -> PO assoc
    resources :ticket_purchase_orders, controller: 'pom/ticket_purchase_orders', path: 'ticket/:ticket_id/purchase_orders', constraints: {ticket_id: /\d+/},  only: [:create] do
      collection do
        delete :destroy
      end
    end
    resources :asset_purchase_orders, controller: 'pom/asset_purchase_orders', path: 'asset/:asset_id/purchase_orders', constraints: {asset_id: /\d+/},  only: [:create] do
      collection do
        delete :destroy
      end
    end
    # resources :contract, constraints: {id: /\d+/} do
    #   resources :purchase_orders, controller: "pom/contract_purchase_orders", only: [:create] do
    #     collection do
    #       delete :destroy
    #     end
    #   end
    # end

    resources :purchase_order_fields, controller: 'pom/purchase_order_fields', :only => :index do
      collection do
        put :update
      end
    end
  end

  pom_private_routes = proc do
    resources :purchase_orders, only: [:search_po], controller: 'pom/purchase_orders' do
      collection do
        get :search_po
        post :status, path: '/status'
      end
    end

    resources :tickets, only: [:unassociated_pos], controller: 'pom/ticket_purchase_orders', constraints: {id: /\d+/} do
      member do
        get :unassociated_pos, path: '/unassociated-pos'
      end
    end

    resources :purchase_order_export, only: [:export_csv], controller: 'pom/purchase_order_export' do
      collection do
        post :export_csv
      end
    end
  end

  public_routes_for(pom_public_routes, {
      # scope: '/purchase_orders'
  })
  private_routes_for(pom_public_routes, {
      # scope: '/purchase_orders'
  })
  private_routes_for(pom_private_routes, {
      # scope: '/purchase_orders'
  })
end

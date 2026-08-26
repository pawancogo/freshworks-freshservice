# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  # Add Privileges here
  create_and_edit_purchase_orders do
    resource :"pom/purchase_order", only: [:create]
    resource :"pom/purchase_order", only: [:update, :send_for_approval, :resend_approval, :cancel_approval, :receive, :status, :move_workspace], owned_by: { scoper: :purchase_orders, find_by: :display_id }
    resource :"api_currency", only: [:index, :currency_formats]
    resource :"pom/purchase_order_attachment", only: [:create, :destroy, :attach]
    resource :"pom/purchase_order_ticket", only: [:create, :destroy]
    # resource :"pom/purchase_order_contract", only: [:create, :destroy]
    resource :"pom/purchase_order_asset", only: [:create, :destroy]
    resource :"pom/purchase_order_device", only: [:create, :destroy]
    resource :"pom/purchase_order_part", only: [:create, :destroy]
    resource :"api_search/ticket", :only => [:search]
    resource :"pom/ticket_purchase_order", only: [:create, :destroy, :unassociated_pos]
    resource :"pom/asset_purchase_order", only: [:create, :destroy]
    # resource :"pom/contract_purchase_order", only: [:create, :destroy]
  end

  delete_purchase_orders do
    resource :"pom/purchase_order", only: [:destroy], owned_by: { scoper: :purchase_orders, find_by: :display_id }
  end

  view_purchase_orders do
    resource :"pom/purchase_order", only: [:show, :generate_pdf, :approvals, :assets_summary, :inventory_summary], owned_by: { scoper: :purchase_orders, find_by: :display_id }
    resource :"pom/purchase_order", only: [:index, :search_po, :po_feedback]
    resource :"pom/purchase_order_field", only: [:index]
    resource :"pom/purchase_order_attachment", only: [:index]
    resource :"pom/purchase_order_export", only: [:export_csv]
    resource :"search/v2/spotlight", :only => [:purchase_orders]
    resource :user, only: [:index, :show]
    resource :"ember/user", only: [:show]
    resource :"pom/purchase_order_ticket", only: [:index]
    # resource :"pom/purchase_order_contract", only: [:index]
    resource :"pom/purchase_order_asset", only: [:index]
    resource :"pom/purchase_order_device", only: [:index]
    resource :"pom/purchase_order_part", only: [:index]
    resource :"department", only: [:index, :show, :search]
    resource :"ticket", only: [:api_form_fields]
    resource :"search/v2/autocomplete", only: [:requesters, :agents]
  end

  manage_ci do
    resource :"pom/purchase_order", only: [:products, :add_assets, :update_asset]
  end
end

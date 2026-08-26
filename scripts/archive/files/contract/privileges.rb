# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do
  manage_configuration_settings do
    resource :"cmdb/contract_type"
    resource :"cmdb/contract_type_field"
    resource :"contract/contract_type", only: [:index]
    resource :"contract/contract_type_field", only: [:fields]
  end

  view_ci do
    resource :"cmdb/contract", only: [:detach_item_from_module, :attach_ci, :licenses]
  end

  view_contracts do
    resource :"cmdb/contract", only: [ :index, :filters, :es_filter_assets, :filterable_fields ]
    resource :"cmdb/contract", only: [ :show, :list_assets, :approve, :reject, :reject_comments, :reject_renewal_comments, :reject_renewal, :approve_renewal, :list_history, :list_activities, :remove_resource_data], owned_by: { scoper: :cmdb_contracts, find_by: :display_id }
    resource :"contract/contract", only: [:show, :index, :associated_assets, :attachments]
    resource :"contract/contract_renewal", only: [ :list_renewals ]
    resource :"contract_export", :only => [:export_csv]
  end

  manage_contracts do
    resource :"cmdb/contract", only: [:new, :create, :render_dynamic_fields ]
    resource :"cmdb/contract", only: [:edit, :update, :cancel, :renew_contract, :extend_contract,
            :submit_for_approval, :attach_ci, :detach_item_from_module, :attach_file, :submit_for_renewal, :initiate_esign, :docusign_loader, :void_esign, :edit_envelope], owned_by: { scoper: :cmdb_contracts, find_by: :display_id }
    resource :"contract/contract", only: [:create, :update]
  end

  delete_contracts do
    resource :"cmdb/contract", only: [:destroy]
  end
end

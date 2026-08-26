# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  manage_configuration_settings do
    resource :"itil/product"
    resource :"itil/products_export"
    resource :"itil/products_import"
    resource :"itil/vendor"
    resource :"itil/vendors_import"
    resource :"itil/vendors_export"
    resource :"itil/probe"
    resource :"itil/probes_ui"
    resource :"itil/scan_agents_ui"
    resource :"itil/probe_setting"
    resource :"cmdb/ad_user_field_mapping"
    resource :"cmdb/relationship_type"
    resource :"cmdb/location"
    resource :"cmdb/locations_import"
    resource :"cmdb/vendor_field"
    resource :"cmdb/api_location"
    resource :"cmdb/api_product"
    resource :"cmdb/api_vendor"
  end

  view_ci do
    resource :"itil/product", only:[:fetch_product_vendor_info, :fetch_vendor_details, :paginate]
    resource :"cmdb/relationship_type", only: [:list]
    resource :'cmdb/api_relationship_type', only: [:index]
  end

  manage_ci do
    resource :"itil/product", :only => [:add_product_asset, :load_asset_fields]
    resource :sample_data_loader, only: [:load_sample_data]
  end

  manage_contracts do
    resource :"itil/product", only:[:fetch_vendor_details]
  end

  manage_agents do
    resource :"cmdb/location", account_level_access: true
    resource :"cmdb/api_location", account_level_access: true
  end

  configure_financial_management do
    resource :"cmdb/finance"
    resource :"cmdb/finance/depreciation"
  end  

  helpdesk_actions do
    resource :'cmdb/api_location', only: [:meta]
  end

  create_and_edit_purchase_orders do
    resource :"cmdb/api_location", only: [:index, :show, :search, :hierarchy_list]
    resource :"cmdb/api_product", only: [:index, :show, :search]
    resource :"cmdb/api_product_vendor", only: [:index]
    resource :sample_data_loader, only: [:load_sample_data]
  end

  view_purchase_orders do
    resource :"cmdb/api_vendor", only: [:index, :show, :search]
  end
end

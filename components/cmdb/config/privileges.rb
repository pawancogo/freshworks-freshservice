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
    resource :"cmdb/vendor_field"
    resource :"cmdb/api_product"
    resource :"cmdb/api_vendor"
  end

  manage_locations do
    resource :'cmdb/location'
    resource :'cmdb/locations_import'
    resource :'cmdb/api_location'
  end

  view_locations do
    resource :'cmdb/location', only: [:index, :show, :search, :hierarchy_list]
    resource :'cmdb/api_location', only: [:index, :show, :search, :hierarchy_list, :export, :configure_export]
  end

  admin_tasks do
    resource :'cmdb/admin/discovery_hub', only: [:meta]
    resource :'cmdb/device42/proxy', only: [:download, :get_in_touch]
    resource :'cmdb/api_product', only: [:list]
  end

  view_ci do
    resource :"itil/product", only:[:fetch_product_vendor_info, :fetch_vendor_details, :paginate]
    resource :"cmdb/relationship_type", only: [:list]
    resource :'cmdb/api_relationship_type', only: [:index]
    resource :"cmdb/api_product", only: [:list, :index, :search, :show]
    resource :"cmdb/api_product_vendor", only: [:index]
    resource :"cmdb/api_vendor", only: [:list]
    resource :"cmdb/asset_association", only: [:my_assets_preview, :search_preview, :personalise_columns, :assets_to_associate]
    resource :"ticket/ticket", only: [:index]
    resource :"change/change", only: [:filtered_index]
  end

  manage_ci do
    resource :"itil/product", :only => [:add_product_asset, :load_asset_fields]
    resource :"cmdb/api_product", only: [:list]
    resource :"cmdb/api_vendor", only: [:list]
  end

  manage_contracts do
    resource :"itil/product", only:[:fetch_vendor_details]
    resource :"cmdb/api_vendor", only: [:list]
  end

  configure_financial_management do
    resource :"cmdb/finance"
    resource :"cmdb/finance/depreciation"
  end

  helpdesk_actions do
    resource :'cmdb/api_location', only: [:meta], visible_to: [:business_agent]
  end

  create_and_edit_purchase_orders do
    resource :"cmdb/api_location", only: [:index, :show, :search, :hierarchy_list]
    resource :"cmdb/api_product", only: [:index, :show, :search, :list]
    resource :"cmdb/api_product_vendor", only: [:index]
  end

  view_purchase_orders do
    resource :"cmdb/api_vendor", only: [:index, :show, :search]
  end

  manage_dispatch_rules do
    resource :"cmdb/api_product", only: [:list]
  end

  edit_service_catalog do
    resource :"cmdb/api_product", only: [:list]
  end

end

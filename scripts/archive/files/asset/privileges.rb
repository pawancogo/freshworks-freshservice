# frozen_string_literal: true

Authority::Authorization::PrivilegeList.build do

  edit_ticket_properties do
    resource :"cmdb/item", only: [:detach_item_from_module]
  end

  manage_configuration_settings do
    resource :"cmdb/ci_type"
    resource :"cmdb/ci_type_field", only: [:edit, :update, :edit_ci_types, :edit_default_fields]
    resource :"asset/asset_type", only: [:index, :create, :show, :update, :destroy]
    resource :"asset/asset_type_field", only: [:edit_default_fields, :update_default_fields, :fields]
  end

  manage_problems do
    resource :"cmdb/item", only: [:detach_item_from_module]
  end

  edit_problems do
    resource :"cmdb/item", only: [:detach_item_from_module]
  end

  manage_changes do
    resource :"cmdb/item", only: [:detach_item_from_module]
  end

  create_changes do
    resource :"cmdb/request", only:[:new_change]
  end

  edit_changes do
    resource :"cmdb/item", only: [:detach_item_from_module]
  end

  manage_releases do
    resource :"cmdb/item", only: [:detach_item_from_module]
  end

  edit_releases do
    resource :"cmdb/item", only: [:detach_item_from_module]
  end

  view_ci do
    resource :"cmdb/item", only: [:index, :load_filter_options, :filter_cis, :configure_export, :populate_fields, :fetch_fields,
                                  :convert_to_tree, :fetch_department_users, :list_ci_items_for_module, :fetch_selected_ci_items,
                                  :itil_dialog_search, :fetch_ci_items_data, :fetch_autocomplete_users]
    resource :"cmdb/item", only: [:show, :link_relationship, :autocomplete, :view_tab,
                                  :export_ci, :map_view, :get_child_relationship, :get_asset_details, :have_children,
                                  :installed_machines_for_search, :relationships, :list, :activities], owned_by: { scoper: :config_items, find_by: :display_id }
    resource :"cmdb/component", only: [:index, :show]
    resource :"ci_export"
    resource :"cmdb/asset_personalised_columns_view", only: [:save, :show, :save_sort]
    resource :"asset/asset", only: [:index, :search]
    resource :"asset/asset", only: [:show, :components, :contracts, :requests, :issues], owned_by: { scoper: :config_items, find_by: :display_id }
    resource :"cmdb/barcode", only: [:bulk_barcodes]
    resource :"cmdb/request", only:[:new_ticket, :new_change, :new_project, :new_project_task, :list_incidents, :link_incident, :list_changes, :link_change]
    resource :'asset/relationship', only: [:index, :show, :node_relationships]
    resource :"asset/relationship_map", only: [:node_detail, :node_relationships]
    resource :"mobile/cmdb/item"
  end

  manage_ci do
    resource :"cmdb/item", only: [:new, :create, :quick_associate_dialog, :load_bulk_update_form, :update_multiple]
    resource :"cmdb/item", only: [:edit, :update, :associate, :bulk_associate, :quick_associate, :detach_relationship,
                                  :fetch_selected_ci_items, :more_assets, :fetch_fields_for_update, :update_last_audit_date, :load_detach, :unlink_change, :unlink_incident, :unlink_cmdb_request], owned_by: { scoper: :config_items, find_by: :display_id }
    resource :"cmdb/component"
    resource :"cmdb/items_import"
    resource :"asset/asset", only: [:create]
    resource :"asset/asset", only: [:update], owned_by: { scoper: :config_items, find_by: :display_id }
    resource :"asset/relationship", only: [:bulk_destroy, :bulk_create]
    resource :"asset/relationship_map", only: [:bulk_create, :fetch_nodes]
    resource :"asset/asset_type_field", only: [:fields]
    resource :"asset/asset_type", only: [:index]
    resource :sample_data_loader, only: [:load_sample_data]
  end

  delete_ci do
    resource :"cmdb/item", only: [:destroy, :restore, :delete_forever, :clear_trash]
    resource :"asset/asset", only: [:destroy, :restore, :delete_forever], owned_by: { scoper: :config_items, find_by: :display_id }
  end

  manage_cost do
    resource :"cmdb/expense"
  end

  manage_own_projects do
    resource :"cmdb/item", only: [:detach_item_from_module], visible_to: [:business_agent]
  end

  manage_all_projects do
    resource :"cmdb/item", only: [:detach_item_from_module]
  end
end

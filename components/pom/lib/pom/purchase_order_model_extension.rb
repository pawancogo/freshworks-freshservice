# frozen_string_literal: true
module Pom::PurchaseOrderModelExtension

  HEADING = '__heading__'.freeze
  def self.purchase_order_csv_headers(account)
    csv_headers = [{label: I18n.t('export_data.purchase_order.display_id'), value: 'po_number'.freeze},
     {label: I18n.t('export_data.purchase_order.vendor_name'), value: 'vendor_name'.freeze},
     {label: I18n.t('export_data.purchase_order.vendor_address'), value: 'vendor_details'.freeze},
     {label: I18n.t('export_data.purchase_order.expected_delivery_date'), value: 'delivery_date'.freeze},
     {label: I18n.t('export_data.purchase_order.shipping_address'), value: 'shipping_address'.freeze},
     {label: I18n.t('export_data.purchase_order.billing_address'), value: 'billing_address'.freeze},
     {label: I18n.t('export_data.purchase_order.currency_code'), value: 'currency_code'.freeze},
     {label: I18n.t('export_data.purchase_order.conversion_rate'), value: 'conversion_rate'.freeze}]
    if account.msp_enabled?
      csv_headers.append({label: I18n.t('export_data.purchase_order.department_name_msp'), value: 'department_name'.freeze})
    else
      csv_headers.append({label: I18n.t('export_data.purchase_order.department_name'), value: 'department_name'.freeze})
    end
    csv_headers.append({label: I18n.t('export_data.purchase_order.workspace'), value: 'workspace_id'.freeze}) unless Workspace.single_workspace_mode
    csv_headers
  end

  def self.purchase_order_items_csv_headers
    [{label: I18n.t('export_data.purchase_order.po_item.item_name'), value: 'name'},
     {label: I18n.t('export_data.purchase_order.po_item.description'), value: 'description'},
     {label: I18n.t('export_data.purchase_order.po_item.cost'), value: 'cost'},
     {label: I18n.t('export_data.purchase_order.po_item.quantity'), value: 'ordered'},
     {label: I18n.t('export_data.purchase_order.po_item.tax_rate'), value: 'tax'}]
  end

  def self.purchase_order_cost_details_csv_headers
    [{label: I18n.t('export_data.purchase_order.discount_percentage'), value: 'discount_percentage'.freeze},
     {label: I18n.t('export_data.purchase_order.tax_percentage'), value: 'tax_percentage'.freeze},
     {label: I18n.t('export_data.purchase_order.shipping_cost'), value: 'shipping_cost'.freeze},
     {label: I18n.t('export_data.purchase_order.converted_total_cost'), value: 'converted_total_cost'.freeze},
     {label: I18n.t('export_data.purchase_order.total_cost'), value: 'total_cost'.freeze}]
  end
end

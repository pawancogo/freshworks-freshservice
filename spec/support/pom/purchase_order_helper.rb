# frozen_string_literal: true
module Pom::PurchaseOrderHelper
  def get_vendor_id
    test_vendor = FactoryBot.build(:itil_vendor)
    test_vendor.save
    test_vendor.id
  end

  def create_purchase_order(po_name = nil, options = {}, status = 20)
    params = options.blank? ? get_purchase_order_hash_with_items : options
    purchase_order = Pom::PurchaseOrder.new(params)
    purchase_order.user_id = 1
    purchase_order.status_id = status
    purchase_order.name = po_name unless po_name.nil?
    purchase_order.workspace_id = options[:workspace_id] || Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    purchase_order.save!(validate: false)
    purchase_order
  end

  def create_purchase_order_item
    purchase_order_item = Pom::PurchaseOrderItem.new({
        name: Faker::Name.name,
        item_id: 123,
        item_type_id: 3,
        description: Faker::Name.name,
        cost: 77.3,
        ordered: 2,
        tax: 10.5
    })
    purchase_order_item.purchase_order_id = 1234
    purchase_order_item.save!
    purchase_order_item
  end

  def get_purchase_order_hash_with_items
    {name: Faker::Name.name, po_number: 'PO-4321', vendor_id: get_vendor_id, shipping_address: Faker::Address.secondary_address, billing_address: Faker::Address.secondary_address, billing_same_as_shipping: false,
      "expected_delivery_date": '2020-02-01',
      "vendor_details": 'vendor 1',
      "currency_code": 'USD',
      "conversion_rate": 1.0,
      items_attributes: [
          {
              name: 'Apple MacBook Air 13',
              item_type_id: 3,
              description: 'Apple MacBook Air 13',
              cost: 77.3,
              ordered: 2,
              tax: 10.5
          },
          {
              name: 'Apple Tab',
              item_type_id: 3,
              description: 'Apple Tab',
              cost: 87.3,
              ordered: 2,
              tax: 10.52
          },
      ], discount_percentage: 35, tax_percentage: 5, shipping_cost: 10.2 }
  end

  def custom_fields(label, type, dom_type, choices = [], blob = false)
    [
      {
        default: false,
        position: 1,
        deleted: false,
        required: false,
        label: label,
        type: type,
        choices: choices,
        fields: [],
        field_options: {},
        dom_type: dom_type,
        custom: true,
        column_type_blob: blob
      }
    ]
  end
end

# frozen_string_literal: true
module PurchaseOrderTestHelper
  def purchase_order_pattern(purchase_order, options = {})
    purchase_order_hash = {
      id: purchase_order.display_id,
      name: purchase_order.name,
      po_number: purchase_order.po_number,
      vendor_id: purchase_order.vendor_id,
      total_cost: purchase_order.total_cost.to_f,
      created_by: purchase_order.user_id,
      billing_same_as_shipping: purchase_order.additional_data['billing_same_as_shipping'],
      shipping_address: purchase_order.additional_data['shipping_address'],
      expected_delivery_date: purchase_order.expected_delivery_date,
      billing_address: purchase_order.additional_data['billing_address'],
      tax_percentage: purchase_order.additional_data['tax_percentage'],
      discount_percentage: purchase_order.additional_data['discount_percentage'],
      shipping_cost: purchase_order.additional_data['shipping_cost'],
      vendor_details: purchase_order.additional_data['vendor_details'],
      created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
      "status": Pom::PurchaseOrder::status_ids[purchase_order.status_id],
      "purchase_items": purchase_items(purchase_order.items),
      "custom_fields": purchase_order.custom_fields,
      "currency": currency_payload(purchase_order)
    }
    purchase_order_hash.merge!(workspace_id: options[:workspace_id] || purchase_order.workspace_id) if !Workspace.single_workspace_mode
    { purchase_order: purchase_order_hash }
  end


  def purchase_order_pattern_payload(purchase_order)
    {
        purchase_order: {
            name: purchase_order.name,
            po_number: purchase_order.po_number,
            vendor_id: purchase_order.vendor_id,
            billing_same_as_shipping: purchase_order.additional_data['billing_same_as_shipping'],
            shipping_address: purchase_order.additional_data['shipping_address'],
            expected_delivery_date: purchase_order.expected_delivery_date.strftime("%Y-%m-%d"),
            billing_address: purchase_order.additional_data['billing_address'],
            tax_percentage: purchase_order.additional_data['tax_percentage'],
            discount_percentage: purchase_order.additional_data['discount_percentage'],
            shipping_cost: purchase_order.additional_data['shipping_cost'],
            vendor_details: purchase_order.additional_data['vendor_details'],
            currency_code: purchase_order.additional_data['currency_code'],
            conversion_rate: purchase_order.additional_data['conversion_rate'],
            "status": Pom::PurchaseOrder::status_ids[purchase_order.status_id],
            "purchase_items": purchase_items_payload(purchase_order.items),
            "custom_fields": purchase_order.custom_fields
        }
    }
  end

  def purchase_items_payload(purchase_items)
    purchase_item_list = []
    purchase_items.each do |purchase_item|
      purchase_item_list << purchase_items_pattern_payload(purchase_item)
    end
    purchase_item_list
  end

  def currency_payload(purchase_order)
    {
        "id": purchase_order.currency_code,
        "conversion_rate": purchase_order.conversion_rate,
        "symbol": purchase_order.currency_symbol,
        "name": purchase_order.currency_name
    }
  end

  def purchase_items_pattern_payload(purchase_item)
    {
        "description": purchase_item.description,
        "item_name": purchase_item.name,
        "cost": purchase_item.cost.to_f,
        "quantity": purchase_item.ordered,
        "tax_percentage": purchase_item.tax.to_f,
        "item_type": purchase_item.item_type_id
    }
  end



  def purchase_items(purchase_items)
    purchase_item_list = []
    purchase_items.each do |purchase_item|
      purchase_item_list << purchase_items_pattern(purchase_item)
    end
    purchase_item_list
  end

  def purchase_items_pattern(purchase_item)
    {
        "id": purchase_item.id,
        "item_id": nil,
        "description": purchase_item.description,
        "item_name": purchase_item.name,
        "cost": purchase_item.cost.to_f,
        "quantity": purchase_item.ordered,
        "received": purchase_item.received,
        "tax_percentage": purchase_item.tax.to_f,
        "total_cost": purchase_item.total.to_f,
        "item_type": purchase_item.item_type_id,
        created_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$},
        updated_at: %r{^\d\d\d\d[- \/.](0[1-9]|1[012])[- \/.](0[1-9]|[12][0-9]|3[01])T\d\d:\d\d:\d\dZ$}

    }
  end


  def get_vendor_id
    test_vendor = FactoryBot.build(:itil_vendor, address_attributes: {zip: '12345'})
    test_vendor.save!
    test_vendor.id
  end

  def create_purchase_order_attachment(account_id, po_id, name=nil)
    attachment = Itil::Attachment.new
    attachment.account_id = account_id
    attachment.attachable_id = po_id
    attachment.content_file_name = name unless name.nil?
    attachment.attachable_type = Pom::PurchaseOrder
    attachment.content_content_type = "application/pdf"
    attachment.save!
    attachment
  end

  def create_purchase_order(po_name=nil, options={}, status = 20)
    workspace_id = options.delete(:workspace_id) || Workspace.primary_workspace.display_id
    params = options.blank? ? get_purchase_order_hash_with_items : options
    params[:workspace_id] = workspace_id if workspace_id
    purchase_order = Pom::PurchaseOrder.new(params)
    purchase_order.user_id = 1
    purchase_order.status_id = status
    purchase_order.name = po_name unless po_name.nil?
    purchase_order.save!
    purchase_order
  end

  def get_params(api_call: true)
    params = { name: Faker::Name.name, vendor_id: get_vendor_id, shipping_address: Faker::Address.secondary_address, billing_address: Faker::Address.secondary_address, billing_same_as_shipping: false,
     "expected_delivery_date": "2020-02-01",
     "po_number": "PO-123",
     "currency_code": "USD",
     "conversion_rate": 1.0,
     "vendor_details": "vendor 1",
     discount_percentage: 35, tax_percentage: 5, shipping_cost: 10.2 }
    params
  end

  def get_params_with_items(api_call: true)
    if api_call
      items = {
        purchase_items: [
            {
                item_name: "Apple MacBook Air 13",
                item_type: 3,
                description: "Apple MacBook Air 13",
                cost: 77.3,
                quantity: 2,
                tax_percentage: 10.5
            },
            {
                item_name: "Apple Tab",
                item_type: 3,
                description: "Apple Tab",
                cost: 87.3,
                quantity: 2,
                tax_percentage: 10.52
            },
        ]}
    else
      items = {
        items_attributes: [
            {
                name: "Apple MacBook Air 13",
                item_type_id: 3,
                description: "Apple MacBook Air 13",
                cost: 77.3,
                ordered: 2,
                tax: 10.5
            },
            {
                name: "Apple Tab",
                item_type_id: 3,
                description: "Apple Tab",
                cost: 87.3,
                ordered: 2,
                tax: 10.52
            },
        ]}
    end
    get_params(api_call: api_call).merge(items)
  end

  def get_params_with_items_type_one(api_call: true)
    test_product = FactoryBot.build(:itil_product)
    test_product.account_id = @account.id
    test_product.status = Itil::Product::STATUSES.sample[2]
    test_product.ci_type_id = @account.ci_types.hardware.id
    test_product.save!
    test_software = FactoryBot.build(:cmdb_applications)
    test_software.status_id = Cmdb::Application::STATUS_CODES.key(:managed)
    test_software.save
    if api_call
      items = {
        purchase_items: [
            {
                item_name: test_product.name,
                item_type: 1,
                item_id: test_product.id,
                description: test_product.name,
                cost: 377.3,
                quantity: 2,
                tax_percentage: 10.5
            },
            {
                item_name: test_software.name,
                item_type: 2,
                item_id: test_software.id,
                description: test_software.name,
                cost: 107.3,
                quantity: 2,
                tax_percentage: 10.52
            }
        ]}
    else
      items = {
          items_attributes: [
            {
                name: test_product.name,
                item_type_id: 1,
                item_id: test_product.id,
                description: test_product.name,
                cost: 377.3,
                ordered: 2,
                tax: 10.5
            },
            {
                name: test_software.name,
                item_type_id: 2,
                item_id: test_software.id,
                description: test_software.name,
                cost: 107.3,
                ordered: 2,
                tax: 10.52
            }
          ]
        }
    end
    get_params(api_call: api_call).merge(items)
  end

  def get_purchase_order_hash_with_items
    {name: Faker::Name.name, po_number: "PO-4321", vendor_id: get_vendor_id, shipping_address: Faker::Address.secondary_address, billing_address: Faker::Address.secondary_address, billing_same_as_shipping: false,
     "expected_delivery_date": "2020-02-01",
     "vendor_details": "vendor 1",
     "currency_code": "USD",
     "conversion_rate": 1.0,
     items_attributes: [
         {
             name: "Apple MacBook Air 13",
             item_type_id: 3,
             description: "Apple MacBook Air 13",
             cost: 77.3,
             ordered: 2,
             tax: 10.5
         },
         {
             name: "Apple Tab",
             item_type_id: 3,
             description: "Apple Tab",
             cost: 87.3,
             ordered: 2,
             tax: 10.52
         },
     ], discount_percentage: 35, tax_percentage: 5, shipping_cost: 10.2 }
  end

  def get_purchase_order_hash_with_items_custom_fields
    get_purchase_order_hash_with_items
  end

  def fake_purchase_item
    {
        item_name: Faker::Name.name,
        item_type: 3,
        description: Faker::Name.name,
        cost: 77.3,
        quantity: 2,
        tax_percentage: 10.5
    }
  end

  def factory_bot_product_instance(ci_type_id, category_id = 1)
    product = FactoryBot.build(:itil_product,
                                name: Faker::Name.name,
                                account_id: @account.id,
                                description: 'some description of test product',
                                ci_type_id: ci_type_id,
                                category_id: category_id,
                                acq_mode: 1,
                                status: 1)
    product.save!
    product
  end

  def factory_bot_sw_product_instance
    software = FactoryBot.build(:cmdb_applications)
    software.status_id = Cmdb::Application::STATUS_CODES.key(:managed)
    software.save!
    software
  end

  def factory_bot_vendor_instance
    vendor = FactoryBot.build(:itil_vendor,
                                name: Faker::Name.name,
                                description: 'some description of test vendor',
                                account_id: @account.id,
                                user_id: 1,
                                vendor_type: 0,
                                address_attributes: { zip: '12345' })
    vendor.save!
    vendor
  end

  def factory_bot_purchase_order_instance(product, vendor, po_status = 20, args = {})
    # po = FactoryBot.build(:purchase_order)
    po = Pom::PurchaseOrder.new
    po.name = Faker::Name.name
    po.po_number = "PO-123"
    po.conversion_rate = args[:conversion_rate]
    po.currency_code = args[:currency_code] || 'USD'
    po.shipping_address = 'shrirampur Maharashtra 413709'
    po.billing_address = 'shrirampur Maharashtra 413709'
    if Account.current.itam_powered_from_device42?
      po.vendor_id = vendor.id
    else
      po.vendor = vendor
    end
    po.vendor_details = "vendor details"
    po.billing_same_as_shipping = true
    po.account_id = @account.id
    po.status_id = 20
    po.workspace_id = args[:workspace_id] || Workspace.primary_workspace.display_id
    po.items_attributes = [{name: product.name,
                            item_type_id: 1,
                            item_id: product.id,
                            description: product.name,
                            cost: 77.3,
                            ordered: 5,
                            tax: 10.5, }]
    po.user_id = 1
    po.save!(validate: false)
    po.status_id = po_status
    po.save!(validate: false)
    po
  end

  def get_params_with_items_type1
    get_params.merge({
                         purchase_items: [
                             {
                                 item_name: "Apple MacBook Air 13",
                                 item_type: 1,
                                 description: "Apple MacBook Air 13",
                                 cost: 77.3,
                                 quantity: 2,
                                 tax_percentage: 10.5
                             },
                             {
                                 item_name: "Apple Tab",
                                 item_type: 1,
                                 description: "Apple Tab",
                                 cost: 87.3,
                                 quantity: 2,
                                 tax_percentage: 10.52
                             },
                         ]})
  end

  def factory_bot_service_request_instance
    factory_bot_ticket_instance
  end

  def factory_bot_incident_instance
    factory_bot_ticket_instance('Incident')
  end

  def factory_bot_ticket_instance(ticket_type = 'Service Request')
    service_request = FactoryBot.build(:ticket)
    service_request.ticket_type = ticket_type
    service_request.requester_id = User.first.id
    service_request.responder_id = 1
    service_request.display_id = nil
    service_request.subject = Faker::Name.name
    service_request.save!
    service_request
  end

  def factory_bot_asset_instance
    test_ci = FactoryBot.build(:cmdb_config_item,
                                name: Faker::Name.name,
                                description: ('description of asset ' + Faker::Name.name),
                                impact: 2,
                                ci_type_id: 25,
                                user_id: 1,
                                account_id: @account.id)
    test_ci.deleted = 0
    test_ci.usage_type = 1
    test_ci.location_id = 1
    test_ci.group_id = 1
    test_ci.asset_tag = 'ASSET-10'
    test_ci.workspace_id = Workspace.current.try(:display_id) || Workspace.primary_workspace_display_id
    test_ci.save!(validate: false)
    test_ci
  end

  def factory_bot_contract_instance(vendor)
    contract = FactoryBot.build(:cmdb_contract)
    contract.contract_type = 3
    contract.vendor_id = vendor.id
    contract.status = 4
    contract.license_type = 3
    contract.group_id = nil
    contract.account_id = @account.id
    contract.application_id = 2
    contract.auto_renew = 1
    contract.current_data_attributes = {
        :cost => "#{rand(500..4000)}",
        :start_date => "#{Date.today.strftime("%Y/%m/%d")}",
        :end_date => "#{rand(1.year.to_i).seconds.from_now.strftime("%Y/%m/%d")}"
    }
    contract.save!
    contract
  end

  # Reusable factory girl instance to assoc PO->SR , PO->multiple SR, SR->PO, SR->multiple PO and contracts and assets
  def factory_bot_purchase_order_association_instance(purchase_orders, entities, type)
    purchase_orders.each do |po|
      entities.each do |entity|
        assoc = Pom::PurchaseOrderAssociation.new()
        assoc.account_id = @account.id
        assoc.module_id = type
        assoc.purchase_order_id = po.id
        assoc.item_id = entity.id
        assoc.save!
      end
    end
  end

  def products(po_id)
    products = []
    purchase_order = Pom::PurchaseOrder.find(po_id)
    purchase_order.items.includes(:product).where(item_type_id:1).each do |po_item|
      next if(po_item.added_to_inventory == ( po_item.received || 0))
      asset_type = ""
      asset_root_ref_id = ""
      asset_type_id = " "
      if po_item.product.is_hardware?
        asset_type = "hardware"
        asset_root_ref_id = Account.current.ci_types.hardware.ref_id
        asset_type_id = po_item.product.ci_type_id
      elsif po_item.product.is_consumable?
        asset_type = "consumable"
        asset_root_ref_id = Account.current.ci_types.consumable.ref_id
        asset_type_id = po_item.product.ci_type_id
      end
      products << product_hash(po_item, asset_type, asset_root_ref_id, asset_type_id)
    end
    products
  end

  def product_hash(po_item, asset_type, asset_root_ref_id, asset_type_id)
    product = {}
    product[:total_count] = po_item.ordered
    product[:asset_type] = asset_type
    product[:asset_type_id] = asset_type_id
    product[:asset_type_root_ref_id] = asset_root_ref_id
    product[:cost] = po_item.cost
    product[:received] = po_item.received
    product[:associated_assets_count] = po_item.added_to_inventory
    if(po_item.received == po_item.ordered)
      product[:status] = 'all_item_received'
    elsif(po_item.received == 0)
      product[:status] = 'not_received'
    else
      product[:status] = 'partially_received'
    end
    product[:id] = po_item.item_id
    product[:name] = po_item.name
    product[:in_progress] = get_others_redis_key(Redis::RedisKeys.multi_key(:po_assets, current_account.id, "#{@item.id}:#{po_item.item_id}")) || false
    product
  end

  def delete_custom_fields_po
    po_form = Account.current.purchase_order_form
    return unless po_form
    while po_form.fields&.last&.name&.starts_with?"cf"
      po_form.fields.pop
    end
    po_form.save!
  end

  def create_custom_string_field_po(options = {})
    po_form = Account.current.purchase_order_form
    defaults = {
      id: SecureRandom.hex(18),
      label: options[:label] || 'test_custom_string',
      placeholder: '',
      account_id: Account.current.id,
      form_id: po_form.id,
        default: options[:default] || false,
        required: options[:required] || false,
        type: 1001,
        name: 'cf_custom_string',
        column_name: 'cf_str01'
    }
    field = Pom::PurchaseOrderFormField.new(defaults)
    po_form.fields.push(field)
    po_form.save!
    field
  end

  def create_params_po_association(module_id, purchase_order)
    item_ids = purchase_order.items.ids.flatten
    array = []
    item_ids.each do |item_id|
      array << {'module_id': module_id,
                'purchase_order_id': purchase_order.id,
                'item_id': item_id}
    end
    save_po_association_array!(array)
    array
  end

  def save_po_association_array!(attributes = nil, options = {}, &block)
    if attributes.is_a?(Array)
      attributes.collect { |attr| save_po_association_array!(attr, options, &block) }
    else
      object = new(attributes, options)
      yield(object) if block_given?
      object.save!
      object
    end
  end
end

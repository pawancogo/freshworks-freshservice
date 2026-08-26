class Pom::PurchaseOrderBlueprint < ApplicationBlueprint
  view :public_api_show do
    field :display_id, name: :id
    fields :name, :po_number, :department_id
    field :vendor_id do |obj|
      if Account.current.itam_powered_from_device42?
        obj.d42_vendor_id
      else
        obj.vendor_id
      end
    end
    field :vendor_details, unless: -> (_field_name, _obj, _options) { Account.current.itam_powered_from_device42? }
    field :user_id, name: :created_by
    fields :expected_delivery_date, :shipping_address, :billing_same_as_shipping, :billing_address, :created_at, :updated_at, :custom_fields
    field  :status do |obj|
      Pom::PurchaseOrder.status_ids[obj.status_id]
    end
    association :purchase_items, blueprint: Pom::PoItemBlueprint, view: :public_api_show
    fields :discount_percentage, :tax_percentage, :shipping_cost, :workspace_id
    field :total_cost do |obj|
      obj.converted_total_cost
    end
    field :currency do |obj|
      {
          id: obj.currency_code,
          conversion_rate: obj.conversion_rate,
          symbol: obj.currency_symbol,
          name: obj.currency_name,
          currency_country: obj.currency_country,
          separator: obj.currency_separator
      }
    end
  end

  view :public_api_index do
    field :display_id, name: :id
    fields :name, :po_number, :workspace_id
    field :total_cost do |obj|
      obj.total_cost.to_s.to_f
    end
    fields :expected_delivery_date, :created_at, :updated_at, :department_id
    field :vendor_id do |obj|
      if Account.current.itam_powered_from_device42?
        obj.d42_vendor_id
      else
        obj.vendor_id
      end
    end
    field :user_id, name: :created_by
    field :custom_fields, if: -> (_field_name, _obj, options) { options[:include]&.include?('custom_fields') }
    field  :status do |obj|
      Pom::PurchaseOrder.status_ids[obj.status_id]
    end
    field :workspace_name, name: :workspace_name, if: -> (_field_name, _obj, _options) { Current.private_api? }
    association :purchase_items, blueprint: Pom::PoItemBlueprint, view: :public_api_show, if: -> (_field_name, _obj, options) { options[:include]&.include?('purchase_items') }
  end

  view :attachment do
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :associated_skeleton
  end

  view :public_api_search do
    field :display_id, name: :id
    fields :name, :po_number, :workspace_id
    field :status do |obj|
      Pom::PurchaseOrder.status_ids[obj.status_id]
    end
  end

  view :products do
    fields :id, :name, :total_count, :associated_assets_count, :status, :asset_type,
           :asset_type_id, :asset_type_root_ref_id, :cost, :received , :in_progress
  end

  view :support_approvals do
    fields :human_display_id, :subject
  end

  view :assets_summary do
    field :item_id, name: :id
    field :name
  end

  view :vendor do
    fields :vendor_id, :vendor_details
  end

  view :central_heavy_fields do
    field  :status do |obj|
      Pom::PurchaseOrder.status_ids[obj.status_id]
    end
  end

  view :central_skeleton do
    fields :id, :updated_at, :name, :display_id, :po_number, :user_id, :workspace_id
    field :expected_delivery_date, if: ->(purchase_order, _expected_delivery_date) { purchase_order.expected_delivery_date.present? }
    fields :shipping_address, :billing_same_as_shipping, :billing_address
    fields :discount_percentage, :tax_percentage, :shipping_cost, :item_names, :item_descriptions, :delivery_date, :vendor_id, :d42_vendor_id, :vendor_name
    field  :status do |obj|
      Pom::PurchaseOrder.status_ids[obj.status_id]
    end
    field :approval_status do |purchase_order|
      I18n.t("itil.ticket.approvals.#{Itil::Approval::APPROVAL_NAMES_BY_KEY[purchase_order.central_approval_status]}", locale: :en)
    end
    fields :ordered_date, :cancelled_date, :approved_date, :rejected_date, :received_date
    field :total_cost do |obj|
      obj.total_cost.to_f
    end
    field :tickets_count do |purchase_order, _purchase_order_tickets|
      purchase_order.purchase_order_tickets.size
    end
    field :assets_count do |purchase_order, _purchase_order_assets|
      purchase_order.purchase_order_assets.size
    end
    field :devices_count, if: -> (_field_name, _obj, _options) { Account.current.itam_powered_from_device42? } do |purchase_order, _purchase_order_devices|
      purchase_order.purchase_order_devices.size
    end
    field :parts_count, if: -> (_field_name, _obj, _options) { Account.current.itam_powered_from_device42? } do |purchase_order, _purchase_order_parts|
      purchase_order.purchase_order_parts.size
    end

    field :custom_single_line_texts do |obj|
      obj.field_attributes
    end
    association :custom_fields, blueprint: Pom::PurchaseOrderFieldBlueprint, view: :po_custom_fields do |purchase_order, options|
      options[:cf_hash] = purchase_order.custom_field
      purchase_order.custom_form.custom_fields
    end
  end

  view :central_associations do
    # association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :associated_skeleton
    # association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :associated_skeleton
    # association :items, name: :purchase_order_items, blueprint: Pom::PoItemBlueprint , view: :associated_skeleton
    association :user, name: :requester, blueprint: UserBlueprint, view: :associated_skeleton
    association :vendor, blueprint: Cmdb::VendorBlueprint, view: :associated_skeleton, unless: -> (_field_name, _obj, _options) { Account.current.itam_powered_from_device42? }
    association :department, blueprint: Itil::DepartmentBlueprint, view: :support, if: ->(purchase_order, _department_id) { purchase_order.department_id.present? }
  end

  view :api_association do
    field :display_id, name: :id
    fields :name, :po_number, :workspace_id
    field  :status do |obj|
      Pom::PurchaseOrder.status_ids[obj.status_id]
    end
    field :status_name do |obj|
      I18n.t("search.purchase_order.statuses.#{obj.status_id}")
    end
  end
end

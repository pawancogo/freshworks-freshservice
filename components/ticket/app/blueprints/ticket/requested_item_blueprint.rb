class Ticket::RequestedItemBlueprint < ApplicationBlueprint

  view :associated_skeleton do
    fields :service_request_id, :item_id, :quantity
    field :is_parent, name: :parent
    field :stage_hash, name: :stage
    field :loaned?, name: :loaned
    field :requested_item_cost, name: :cost_per_request
  end

  view :skeleton do
    fields :remarks
  end

  view :central_heavy_fields do
    field :custom_field_hash_v2, name: :custom_fields
    fields :custom_dropdown_tags, :custom_boolean_tags, :ff_single_line_tf, :custom_paragraphs, :quantity,
           :remarks, :from_date, :to_date, :updated_at, :service_request_id
    field :is_parent, name: :parent
    field :stage_hash, name: :stage
    field :loaned?, name: :loaned
    field :requested_item_cost, name: :cost_per_request
    field :checklist_id, if: ->(_field_name, _obj, _options) { Account.current.esm_agent_checklist? }
    field :checklist_status_for_central, name: :checklist_status, if: ->(_field_name, _obj, _options) { Account.current.esm_agent_checklist? }
    field(:custom_multi_select_dropdown_tags) { |obj| obj.multi_select_fields_for_es[:ids] }
    field(:custom_multi_select_dropdowns) { |obj| obj.multi_select_fields_for_es[:values] }
  end

  view :central_associations do
    association :service_request, blueprint: ::Ticket::TicketBlueprint, view: :associated_skeleton
    association :item, blueprint: Catalog::ItemBlueprint, view: :associated_skeleton
  end

  view :requested_ticket_skeleton do
    field(:display_id) { |obj| obj.ticket.display_id }
    field(:subject) { |obj| obj.ticket.subject }
    field(:human_display_id) { |obj| obj.ticket.human_display_id }
    field(:workspace_id) { |obj| obj.ticket.workspace_id }
  end

  view :basic_with_item_info do
    field :id
    association :item, blueprint: Catalog::ItemBlueprint, view: :basic_info
  end

  view :archived_central_associations do
    association :archived_service_request, blueprint: ::Ticket::TicketBlueprint, view: :associated_skeleton, name: :service_request
    association :item, blueprint: Catalog::ItemBlueprint, view: :associated_skeleton
  end

  view :public_api do
    fields :stage, :delivery_time, :quantity, :is_parent
    field :from_date, if: -> (_field_name, obj, _options) { obj.loaned? }
    field :to_date, if: -> (_field_name, obj, _options) { obj.loaned? }
    field :service_item_id do |obj|
      obj.item.display_id
    end
    field :service_item_name do |obj|
      obj.item.name
    end
    field :custom_field_v2_param_values, name: :custom_fields
    excludes :service_request_id, :item_id, :parent
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :public_api do |requested_item|
      requested_item.default_attachments
    end
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :public_api
  end

  view :bots_api do
    association :item, blueprint: Catalog::ItemBlueprint, view: :associated_skeleton
  end

  view :service_bot do
    field(:name) { |requested_item| requested_item.item.name }
    field :cost, if: ->(_field_name, requested_item, _options) { requested_item.item.cost_visibility } do |requested_item|
      "#{Account.current.currency_symbol}#{requested_item.requested_item_cost}"
    end
    field :quantity, if: ->(requested_item, _options) { requested_item.item.is_quantity_visible? }
  end

  view :default_info do
    fields :id, :from_date, :to_date
    field :item_display_id, name: :item_id
    field :location_info, name: :location
    field(:quantity) { |requested_item| requested_item.item.is_quantity_visible? ? requested_item.quantity : 1 }
  end

  view :base_info do
    fields :service_request_id, :remarks, :is_parent
    field :fulfilled_quantity
    field :stage_hash, name: :stage
    field :requested_item_total_cost, name: :cost
    field(:ticket_id) { |_requested_item, options| options[:ticket_id] }
    field :document_fulfilled?, name: :document_fulfilled
    field :restricted_document?, name: :is_restricted_document, if: ->(obj, _options) { !Account.current.old_sandbox? && obj.document? && obj.item.document? }
    include_view :default_info
    field :checklist_id, if: ->(_obj, _options) { Account.current.esm_agent_checklist? }
    field :checklist_status, if: ->(_obj, _options) { Account.current.esm_agent_checklist? }
  end

  # Channel internal API: base_info + catalog item (id, name) for service-to-service calls.
  view :channel_internal do
    include_view :base_info
    association :item, blueprint: Catalog::ItemBlueprint, view: :basic_info
  end

  view :private_ember_index do
    include_view :base_info
    association :item,
      blueprint: Catalog::ItemBlueprint,
      view: :requested_item_private_api_index,
      options: ->(_field_name, _req_item, options) { { translate: options[:translate] } } # for not supporting translations in mobile
  end

  view :more_info do
    fields :id, :item_id
    field :custom_fields do |req_item, options|
      req_item.custom_field_v2_param_values({ translate: options[:translate], approver_visible_fields: options[:approver_visible_fields] })
    end
    association :item, blueprint: Catalog::ItemBlueprint, view: :item_more_info
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api do |requested_item|
      requested_item.default_attachments
    end
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api
  end

  view :edit_info do
    include_view :default_info
    field :custom_field_v2_param_values, name: :custom_fields
    association :item, blueprint: Catalog::ItemBlueprint, view: :item_fields
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :private_api do |requested_item|
      requested_item.default_attachments
    end
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api
  end

  view :support_edit_info do
    include_view :default_info
    field :custom_field_support_v2_param_values, name: :custom_fields
    association :item, blueprint: Catalog::ItemBlueprint, view: :item_fields
    association :attachments, blueprint: Helpdesk::AttachmentBlueprint, view: :support_edit_info do |requested_item|
      requested_item.default_attachments
    end
    association :cloud_files, blueprint: Helpdesk::CloudFileBlueprint, view: :private_api
  end

  view :private_api_show do
    include_view :base_info
    field :custom_fields do |req_item, options|
      req_item.custom_field_v2_param_values({ approver_visible_fields: options[:approver_visible_fields] })
    end
    association :item,
      blueprint: Catalog::ItemBlueprint,
      view: :requested_item_private_api_show,
      options: ->(_field_name, _req_item, options) { { translate: options[:translate] } } # for not supporting translations in mobile
  end

  view :update_stage do
    fields :id, :item_id, :remarks
    field :stage_hash, name: :stage
  end

  view :contextual_collab_requester_view do
    include_view :public_api
    field :custom_fields do |obj|
      obj.custom_fields_requester_va_hash.map do |field|
        field[:level] = nil if field[:level].present?
        Itil::Approval::ApprovableCustomFieldHelper.new(field: field).call
      end.compact
    end
    field :quantity do |obj|
      obj.item.is_quantity_visible? ? obj.quantity.to_s : ServiceBot::Collaboration::Constants::EMPTY_VALUE
    end
    field :price do |obj|
      obj.item.is_cost_visible? ? "#{Account.current.currency_symbol} #{'%.2f' % obj.requested_item_cost}" : ServiceBot::Collaboration::Constants::EMPTY_VALUE
    end
  end
  view :contextual_collab_agent_view do
    field :custom_fields do |obj|
      obj.custom_fields_va_hash.map do |field|
        field[:level] = nil if field[:level].present?
        Itil::Approval::ApprovableCustomFieldHelper.new(field: field).call
      end.compact
    end
  end

  view :workflow_evaluator_view do
    field :id
    field :stage
  end

  view :workflow_evaluator_service_item_basic_view do
    fields :id
  end

  view :workflow_evaluator_id_name_view do
    fields :id
  end
end

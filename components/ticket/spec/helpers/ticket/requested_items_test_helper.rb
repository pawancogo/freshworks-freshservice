require "#{Rails.root}/spec/support/ticket_helper.rb"
require "#{Rails.root}/spec/support/itil/catalog_item_helper.rb"

module Ticket::RequestedItemsTestHelper
  include TicketHelper
  include Catalog::ItemHelper

  def get_ticket(ticket_display_id = nil, options = {})
    ticket_display_id.present? ? Helpdesk::Ticket.find_by(display_id: ticket_display_id) : create_sr_ticket(options)
  end

  # Helpers - Returns Ticket Display ID
  def create_service_request(options = {})
    ticket = get_ticket(options[:ticket_id], options)
    requested_item = FactoryBot.build(:requested_catalog_item,
                                   account_id: @account.id,
                                   service_request_id: ticket.id,
                                   is_parent: true,
                                   item_id: options[:item_id] || @account.catalog_items.first.id,
                                   stage: options[:stage] || 1,
                                   remarks: Faker::Lorem.sentence)
    requested_item.build_requested_item_value
    requested_item.save
    requested_item.reload
    ticket.display_id
  end

  # Add another item to service request
  def add_service_request(ticket_display_id, options = {})
    ticket = get_ticket(ticket_display_id, options)
    requested_item = FactoryBot.build(:requested_catalog_item,
                                       account_id: @account.id,
                                       service_request_id: ticket.id,
                                       is_parent: false,
                                       item_id: options[:item_id] || @account.catalog_items.first.id,
                                       stage: options[:stage] || 1,
                                       remarks: Faker::Lorem.sentence)
    requested_item.save
    requested_item.reload
    ticket.display_id
  end

  def create_sr_ticket(options = {})
    service_request = FactoryBot.build(:ticket)
    service_request.ticket_type = 'Service Request'
    service_request.requester_id = options[:requester_id] || Account.current.users.contacts.first.id
    service_request.display_id = nil
    service_request.workspace_id = options[:workspace_id] if options[:workspace_id]
    service_request.save!
    service_request
  end

  def create_loaned_sr(item_id, from_date, to_date)
    sr_display_id = create_service_request({ item_id: item_id })
    sr = get_ticket(sr_display_id)
    requested_item = sr.requested_catalog_items.last
    requested_item.from_date = Time.zone.parse(from_date)
    requested_item.to_date = Time.zone.parse(to_date)
    requested_item.save!
    [sr_display_id, requested_item.id]
  end

  def frame_cf_params(service_item)
    cf_hash = service_item.fields.each_with_object({}) do |field, resp|
      if field.type_as_token == 'multi_select_dropdown'
        resp.merge!(get_multiselect_drodpown_data_param(field))
      elsif field.type_as_token == 'lookup_bigint'
        resp.merge!({ field.api_name => @account.requesters.first.id })
      elsif field.type_as_token == 'url'
        resp.merge!({ field.api_name => 'https://test.com' })
      elsif field.type_as_token == 'dependent_selects'
        h = field.formatted_nested_choices
        parent_v = nil
        nested_vals = []
        if h.present?
          cat = h.keys.sample
          sub_hash = h[cat]
          nfs = field.nested_fields.to_a
          eligible = sub_hash.select { |_sub, items| items.is_a?(Array) && items.any? }
          sub, items = eligible.any? ? eligible.to_a.sample : sub_hash.first
          parent_v = cat
          nested_vals << sub if sub
          nested_vals << items.sample if nfs.size > 1 && items.is_a?(Array) && items.any?
        else
          parent_v = field.choices.sample.value
          nested_vals = field.nested_fields.map { |nf| nf.choices.sample.value }
        end
        resp.merge!({ field.api_name => parent_v })
        field.nested_fields.each_with_index { |nf, i| resp.merge!({ nf.api_name => nested_vals[i] }) if nested_vals[i] }
      else
        resp.merge!({ field.api_name => fetch_random_field_values(field) })
      end
    end
    cf_hash.deep_symbolize_keys
  end

  def invalid_cf_values(service_item)
    cf_hash = service_item.fields.each_with_object({}) do |field, resp|
      if field.type_as_token == 'multi_select_dropdown' || field.type_as_token == 'multi_lookup'
        resp.merge!({ field.api_name => 'invalid string' })
      elsif field.type_as_token == 'lookup_bigint'
        resp.merge!({ field.api_name => 98765432101 })
      end
    end
    cf_hash.deep_symbolize_keys
  end

  def more_info_pattern(requested_item, catalog_item)
    {
      id: requested_item.id,
      item_id: requested_item.item_id,
      custom_fields: requested_item.custom_field_v2_param_values,
      item: {
        short_description: catalog_item.short_description,
        description: catalog_item.description_text,
        fields: catalog_item.custom_field_as_json_v2
      }
    }
  end

  def update_stage_pattern(requested_item)
    {
      requested_item: {
        id: requested_item.id,
        item_id: requested_item.item_id,
        remarks: requested_item.remarks,
        stage: requested_item.stage_hash
      }
    }
  end

  def requested_item_index_pattern(requested_item, config_item)
    response = {
      id: requested_item.id,
      item_id: requested_item.item_id,
      service_request_id: requested_item.service_request_id,
      stage: requested_item.stage_hash
    }
    loan_hash = if requested_item.loaned?
      {
        location: requested_item.location_info,
        from_date: requested_item.from_date,
        to_date: requested_item.to_date
      }
    else
      {
        location: nil,
        from_date: nil,
        to_date: nil
      }
    end
    response.merge!(loan_hash)
    response.merge!({ remarks: requested_item.remarks }) if requested_item.cancelled?
    item_show = {
      name: config_item.name,
      display_id: config_item.display_id,
      quantity: config_item.quantity,
      deleted: config_item.deleted,
      item_type: {
        id: config_item.item_type,
        name: Catalog::ItemConstants::ITEM_TYPE_BY_KEY[config_item.item_type]
      },
      ci_type_id: config_item.ci_type_id,
      cost_visibility: config_item.cost_visibility,
      quantity_visibility: config_item.quantity_visibility,
    }
    item_show.merge!(config_item.cost_visibility ? { cost: config_item.cost_for_portal } : nil)
    item_show.merge!(config_item.quantity_visibility ? { quantity: requested_item.quantity } : nil)
    app_info = config_item.software? && config_item.application ? { application_id: config_item.application.id } : { application_id: nil }
    item_show.merge!({ application: app_info })
    response.merge!({ item: item_show })
  end

  def validation_failure_message(field, message, code)
    {
      description: 'Validation failed',
      errors:[
        {
          field: field,
          message: message,
          code: code
        }
      ]
    }
  end
end

# frozen_string_literal: true
module ApprovalHelpdeskTicketHelper
  include TicketHelper
  include Itil::ApprovalHelper
  include Catalog::ItemHelper
  include AttachmentHelper

  def create_service_item_with_all_customfields
    category = create_service_category
    create_service_item_with_all_custom_fields(category.id)
  end

  def create_approval_with_custom_fields
    category = create_service_category
    ticket = create_ticket({ ticket_type: 'Service Request' })
    item = create_service_item_with_custom_fields(category.id, { label_value: [:number, :decimal, :checkbox], name: 'Dell laptop' })
    req_data = { item.fields.first.name => 123, item.fields.second.name => '123.45', item.fields.last.name => '1' }
    requested_item = create_catalog_requested_item(ticket.id, item.id, 1)
    requested_item.requested_item_value_attributes = req_data
    requested_item.save
    create_service_request_approval(approvable: ticket, member_id: User.current.id)
  end

  def create_service_item_with_attachment
    category = create_service_category
    create_service_item(category.id, { attachment_visibility: 'true', attachment_mandatory: 'true' } )
  end

  def create_approval_helpdesk_ticket_with_attachments_and_custom_fields
    category = create_service_category
    ticket = create_ticket({ ticket_type: 'Service Request' })
    item = create_service_item_with_custom_fields(category.id, { label_value: [:number, :decimal, :checkbox], name: 'Dell laptop', attachment_visibility: 'true', attachment_mandatory: 'true'})
    req_data = { item.fields.first.name => 123, item.fields.second.name => '123.45', item.fields.last.name => '1' }
    requested_item = create_catalog_requested_item(ticket.id, item.id, 1)
    requested_item.requested_item_value_attributes = req_data
    requested_item.save
    create_helpdesk_ticket_attachment(ticket.id)
    create_service_request_approval(approvable: ticket, member_id: User.current.id)
  end

  def create_approval_helpdesk_ticket_with_custom_fields(item)
    ticket = create_ticket(ticket_type: 'Service Request')
    requested_item = create_catalog_requested_item(ticket.id, item.id, 1)
    requested_item.requested_item_value_attributes = requested_item_params(item)
    requested_item.save
    create_service_request_approval(approvable: ticket, member_id: User.current.id)
  end

  def create_approval_helpdesk_ticket_with_attachments(item)
    ticket = create_ticket(ticket_type: 'Service Request')
    create_catalog_requested_item(ticket.id, item.id, 1)
    create_helpdesk_ticket_attachment(ticket.id)
    create_service_request_approval(approvable: ticket, member_id: User.current.id)
  end

  def requested_item_params(item)
    multi_select = custom_field(item, 'multi_select_dropdown')
    {
      custom_field(item, 'text').name => "dummy text",
      custom_field(item, 'paragraph').name => "dummy paragraph",
      custom_field(item, 'decimal').name => '123.45',
      custom_field(item, 'checkbox').name => true,
      multi_select.name => [multi_select.choices.first.id],
      custom_field(item, 'date_time').name => "Wed, 08 Mar 2023 00:31:57 IST +05:30".in_time_zone
    }
  end

  def custom_field(item, type)
    item.fields.select { |field| field.type_as_token == type }.first
  end

  def create_approval_for_helpdesk_ticket
    ticket = create_ticket(ticket_type: 'Service Request')
    create_service_request_approval(approvable: ticket, member_id: add_new_user(@account).id)
  end
end

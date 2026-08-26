# frozen_string_literal: false
require 'spec_helper'

module OpenTicketOtherDetailsModalPayloadHelper
  include TicketHelper
  include Catalog::ItemHelper
  include AttachmentHelper

  def incident_payload(ticket_id: nil)
    { "action_block" => { "payload" => { "actions" => [{ "value" => "{\"ticket_id\":#{ticket_id}}", "actionId" =>"FS_SERVICE_BOT_SLACK_INCIDENT_OTHER_DETAILS_MODAL"}],"type" => "block_actions"}}}.with_indifferent_access
  end

  def service_request_payload(ticket_id: nil)
    { "action_block" => { "payload" => { "actions" => [{ "value" => "{\"ticket_id\":#{ticket_id}}", "actionId" =>"FS_SERVICE_BOT_SLACK_SR_OPEN_OTHER_DETAILS_MODAL"}],"type" => "block_actions"}}}.with_indifferent_access
  end
  
  def create_incident_ticket
    create_ticket({subject: 'Test ticket for collab Incident', status: Ticket::TicketField::TicketStatus::OPEN})
  end

  def create_service_request_ticket
    create_ticket({subject: 'Test ticket for collab Service Request', status: Ticket::TicketField::TicketStatus::OPEN, ticket_type: 'Service Request'})
  end

  def create_incident_ticket_with_custom_fields
    custom_ticket_field1 = create_custom_text_field(options: {name: 'Custom Text'})
    custom_ticket_field2 = create_dropdown_field({field_alias: "custom_dropdown_#{@account.id}"})
    ticket = create_ticket({subject: 'Test ticket for collab Incident', status: Ticket::TicketField::TicketStatus::OPEN})
    ticket.send("#{custom_ticket_field1.name}=", 'Text column value')
    ticket.send("#{custom_ticket_field2.name}=", custom_ticket_field2.picklist_values.pluck(:display_id)[0])
    ticket.save
    ticket
  end

  def create_service_request_ticket_with_custom_fields
    category = create_service_category
    ticket = create_ticket({subject: 'Test ticket for collab Service Request', status: Ticket::TicketField::TicketStatus::OPEN, ticket_type: 'Service Request'})
    item = create_service_item_with_custom_fields(category.id, { label_value: [:number, :decimal, :checkbox], name: 'Dell laptop' })
    item.fields.each { |field| field.field_options[:displayed_to_requester] = "false" if field.custom && field.label == 'number' }
    item.save
    req_data = { item.fields.first.name => 123, item.fields.second.name => '123.45', item.fields.last.name => '1' }
    requested_item = create_catalog_requested_item(ticket.id, item.id, 1)
    requested_item.requested_item_value_attributes = req_data
    requested_item.save
    ticket
  end

  def create_incident_ticket_with_attachments
    ticket = create_ticket({subject: 'Test ticket for collab Incident', status: Ticket::TicketField::TicketStatus::OPEN})
    create_helpdesk_ticket_attachment(ticket.id)
    ticket
  end

  def create_service_request_ticket_with_attachments
    ticket = create_ticket({subject: 'Test ticket for collab Service Request', status: Ticket::TicketField::TicketStatus::OPEN, ticket_type: 'Service Request'})
    create_helpdesk_ticket_attachment(ticket.id)
    ticket
  end

  def create_incident_ticket_with_attachments_and_custom_fields
    custom_ticket_field1 = create_custom_text_field(options: {name: 'Custom Text'})
    custom_ticket_field2 = create_dropdown_field({field_alias: "custom_dropdown_#{@account.id}"})
    ticket = create_ticket({subject: 'Test ticket for collab Incident', status: Ticket::TicketField::TicketStatus::OPEN})
    ticket.send("#{custom_ticket_field1.name}=", 'Text column value')
    ticket.send("#{custom_ticket_field2.name}=", custom_ticket_field2.picklist_values.pluck(:display_id)[0])
    ticket.save
    create_helpdesk_ticket_attachment(ticket.id)
    ticket
  end

  def create_service_request_ticket_with_attachments_and_custom_fields
    category = create_service_category
    ticket = create_ticket({subject: 'Test ticket for collab Service Request', status: Ticket::TicketField::TicketStatus::OPEN, ticket_type: 'Service Request'})
    item = create_service_item_with_custom_fields(category.id, { label_value: [:number, :decimal, :checkbox], name: 'Dell laptop' })
    req_data = { item.fields.first.name => 123, item.fields.second.name => '123.45', item.fields.last.name => '1' }
    requested_item = create_catalog_requested_item(ticket.id, item.id, 1)
    requested_item.requested_item_value_attributes = req_data
    requested_item.save
    create_helpdesk_ticket_attachment(ticket.id)
    ticket
  end

  def expected_payload(params:)
    {
      "type": 'VIEW_UPDATE',
      "view": send(params[:response_type], params)
    }
  end

  def expected_response(params)
    ticket = params[:ticket]
    {"type" => "modal", "title" => { "type" => "plain_text", "text" => "Other Details", "emoji" => true }, "close" => { "type" => "plain_text", "text" => "Close", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*#{ticket.subject} -* <#{Rails.application.routes.url_helpers.public_ticket_url(ticket.access_token, host: ticket.portal_host, protocol: ticket.url_protocol )} | [##{ticket.human_display_id}]>" } }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Requester" }, { "type" => "mrkdwn", "text" => ": #{ticket.requester_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Source" }, { "type" => "mrkdwn", "text" => ": #{ticket.source_name}" }] },  { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Type" }, { "type" => "mrkdwn", "text" => ": #{ticket.ticket_type}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Status" }, { "type" => "mrkdwn", "text" => ": #{ticket.status_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Urgency" }, { "type" => "mrkdwn", "text" => ": #{ticket.urgency_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Impact" }, { "type" => "mrkdwn", "text" => ": #{ticket.impact_name}"}] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Priority" }, { "type" => "mrkdwn", "text" => ": #{ticket.priority_name}"}] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Group" }, { "type" => "mrkdwn", "text" => ": #{ticket.group_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Assigned to" }, { "type" => "mrkdwn", "text" => ": #{ticket.agent_name}" }] }] }
  end

  def expected_response_with_pagination_incident(params)
    ticket = params[:ticket]
    {"type" => "modal", "title" => { "type" => "plain_text", "text" => "Other Details", "emoji" => true }, "close" => { "type" => "plain_text", "text" => "Close", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*#{ticket.subject} -* <#{Rails.application.routes.url_helpers.public_ticket_url(ticket.access_token, host: ticket.portal_host, protocol: ticket.url_protocol )} | [##{ticket.human_display_id}]>" } }, { "type" => "context", "elements" => [{ "type" => "mrkdwn", "text" => "*Showing 1 - 10 of 11*" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Requester" }, { "type" => "mrkdwn", "text" => ": #{ticket.requester_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Source" }, { "type" => "mrkdwn", "text" => ": #{ticket.source_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Status" }, { "type" => "mrkdwn", "text" => ": #{ticket.status_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Urgency" }, { "type" => "mrkdwn", "text" => ": #{ticket.urgency_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Impact" }, { "type" => "mrkdwn", "text" => ": #{ticket.impact_name}"}] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Priority" }, { "type" => "mrkdwn", "text" => ": #{ticket.priority_name}"}] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Group" }, { "type" => "mrkdwn", "text" => ": #{ticket.group_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Assigned to" }, { "type" => "mrkdwn", "text" => ": #{ticket.agent_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Type" }, { "type" => "mrkdwn", "text" => ": #{ticket.ticket_type}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Custom Text" }, { "type" => "mrkdwn", "text" => ": Text column value" }] }, {"type" =>  "actions", "elements" => [{ "type" => "button", "text" => {"type" => "plain_text", "emoji" => true, "text" => "Next"}, "value" => "{\"page_number\":2,\"ticket_id\":#{ticket.display_id}}", "action_id"=>"FS_SERVICE_BOT_SLACK_INCIDENT_OTHER_DETAILS_NEXT"}] }] }
  end

  def expected_response_with_pagination_for_requester_service_request(params)
    ticket = params[:ticket]
    {"type" => "modal", "title" => { "type" => "plain_text", "text" => "Other Details", "emoji" => true }, "close" => { "type" => "plain_text", "text" => "Close", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*#{ticket.subject} -* <#{Rails.application.routes.url_helpers.public_ticket_url(ticket.access_token, host: ticket.portal_host, protocol: ticket.url_protocol )} | [##{ticket.human_display_id}]>" } }, { "type" => "context", "elements" => [{ "type" => "mrkdwn", "text" => "*Showing 1 - 4 of 5*" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Requester" }, { "type" => "mrkdwn", "text" => ": #{ticket.requester_name}" }] },{ "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Status" }, { "type" => "mrkdwn", "text" => ": #{ticket.status_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Assigned to" }, { "type" => "mrkdwn", "text" => ": #{ticket.agent_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "decimal" }, { "type" => "mrkdwn", "text" => ": 123.45" }] }, {"type" =>  "actions", "elements" => [{ "type" => "button", "text" => {"type" => "plain_text", "emoji" => true, "text" => "Next"}, "value" => "{\"page_number\":2,\"ticket_id\":#{ticket.display_id}}", "action_id"=>"FS_SERVICE_BOT_SLACK_SR_OTHER_DETAILS_NEXT"}] }] }
  end

  def expected_response_with_attachments_for_requester_incident(params)
    ticket = params[:ticket]
    {"type" => "modal", "title" => { "type" => "plain_text", "text" => "All Details", "emoji" => true }, "close" => { "type" => "plain_text", "text" => "Close", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*#{ticket.subject} -* <#{Rails.application.routes.url_helpers.public_ticket_url(ticket.access_token, host: ticket.portal_host, protocol: ticket.url_protocol )} | [##{ticket.human_display_id}]>" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*Attachments (1)*" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "<https://sample.com/image.gif|image.gif>" } }, {"type" => "divider"}, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Requester" }, { "type" => "mrkdwn", "text" => ": #{ticket.requester_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Status" }, { "type" => "mrkdwn", "text" => ": #{ticket.status_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Assigned to" }, { "type" => "mrkdwn", "text" => ": #{ticket.agent_name}" }] }] }
  end

  def expected_response_with_attachments_service_request(params)
    ticket = params[:ticket]
    {"type" => "modal", "title" => { "type" => "plain_text", "text" => "All Details", "emoji" => true }, "close" => { "type" => "plain_text", "text" => "Close", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*#{ticket.subject} -* <#{Rails.application.routes.url_helpers.public_ticket_url(ticket.access_token, host: ticket.portal_host, protocol: ticket.url_protocol )} | [##{ticket.human_display_id}]>" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*Attachments (1)*" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "<https://sample.com/image.gif|image.gif>" } }, {"type" => "divider"}, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Requester" }, { "type" => "mrkdwn", "text" => ": #{ticket.requester_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Source" }, { "type" => "mrkdwn", "text" => ": #{ticket.source_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Type" }, { "type" => "mrkdwn", "text" => ": #{ticket.ticket_type}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Status" }, { "type" => "mrkdwn", "text" => ": #{ticket.status_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Urgency" }, { "type" => "mrkdwn", "text" => ": #{ticket.urgency_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Impact" }, { "type" => "mrkdwn", "text" => ": #{ticket.impact_name}"}] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Priority" }, { "type" => "mrkdwn", "text" => ": #{ticket.priority_name}"}] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Group" }, { "type" => "mrkdwn", "text" => ": #{ticket.group_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Assigned to" }, { "type" => "mrkdwn", "text" => ": #{ticket.agent_name}" }] }] }
  end

  def expected_response_with_attachments_and_custom_fields_incident(params)
    ticket = params[:ticket]
    {"type" => "modal", "title" => { "type" => "plain_text", "text" => "All Details", "emoji" => true }, "close" => { "type" => "plain_text", "text" => "Close", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*#{ticket.subject} -* <#{Rails.application.routes.url_helpers.public_ticket_url(ticket.access_token, host: ticket.portal_host, protocol: ticket.url_protocol )} | [##{ticket.human_display_id}]>" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*Attachments (1)*" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "<https://sample.com/image.gif|image.gif>" } }, {"type" => "divider"}, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Requester" }, { "type" => "mrkdwn", "text" => ": #{ticket.requester_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Source" }, { "type" => "mrkdwn", "text" => ": #{ticket.source_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Status" }, { "type" => "mrkdwn", "text" => ": #{ticket.status_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Urgency" }, { "type" => "mrkdwn", "text" => ": #{ticket.urgency_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Impact" }, { "type" => "mrkdwn", "text" => ": #{ticket.impact_name}"}] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Priority" }, { "type" => "mrkdwn", "text" => ": #{ticket.priority_name}"}] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Group" }, { "type" => "mrkdwn", "text" => ": #{ticket.group_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Assigned to" }, { "type" => "mrkdwn", "text" => ": #{ticket.agent_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Type" }, { "type" => "mrkdwn", "text" => ": #{ticket.ticket_type}" }]}, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Custom Text" }, { "type" => "mrkdwn", "text" => ": Text column value" }]}, {"type" => "section", "fields"=> [{"type"=>"mrkdwn", "text"=>"Custom Dropdown #{@account.id}"}, {"type"=>"mrkdwn", "text"=>": #{ticket.send("custom_dropdown_#{@account.id}")}"}] }] }
  end

  def expected_response_with_attachments_and_custom_fields_service_request(params)
    ticket = params[:ticket]
    {"type" => "modal", "title" => { "type" => "plain_text", "text" => "All Details", "emoji" => true }, "close" => { "type" => "plain_text", "text" => "Close", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*#{ticket.subject} -* <#{Rails.application.routes.url_helpers.public_ticket_url(ticket.access_token, host: ticket.portal_host, protocol: ticket.url_protocol )} | [##{ticket.human_display_id}]>" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "*Attachments (1)*" } }, { "type" => "section", "text" => { "type" => "mrkdwn", "text" => "<https://sample.com/image.gif|image.gif>" } }, {"type" => "divider"}, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Requester" }, { "type" => "mrkdwn", "text" => ": #{ticket.requester_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Source" }, { "type" => "mrkdwn", "text" => ": #{ticket.source_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Type" }, { "type" => "mrkdwn", "text" => ": #{ticket.ticket_type}" }]}, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Status" }, { "type" => "mrkdwn", "text" => ": #{ticket.status_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Urgency" }, { "type" => "mrkdwn", "text" => ": #{ticket.urgency_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Impact" }, { "type" => "mrkdwn", "text" => ": #{ticket.impact_name}"}] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Priority" }, { "type" => "mrkdwn", "text" => ": #{ticket.priority_name}"}] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Group" }, { "type" => "mrkdwn", "text" => ": #{ticket.group_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "Assigned to" }, { "type" => "mrkdwn", "text" => ": #{ticket.agent_name}" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "number" }, { "type" => "mrkdwn", "text" => ": 123" }] }, { "type" => "section", "fields" => [{ "type" => "mrkdwn", "text" => "decimal" }, { "type" => "mrkdwn", "text" => ": 123.45" }] }, {"type" => "section", "fields"=> [{"type"=>"mrkdwn", "text"=>"checkbox"}, {"type"=>"mrkdwn", "text"=>": Yes"}] }] }
  end

  def archived_error_response(params)
    { "type" => "modal", "title" => { "type" => "plain_text", "text" => "Other Details", "emoji" => true},  "close" => {"type" => "plain_text", "text" => "Close", "emoji" => true }, "blocks" => [{ "type" => "section", "text" => {"type" => "plain_text", "text" => "Unable to fetch details for this ticket", "emoji" => true}}] }
  end
end
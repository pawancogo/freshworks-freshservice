# frozen_string_literal: true
module Offboarding
  class RequestsBlueprint < ApplicationBlueprint
    view :table_ui_private do
      field :display_id, name: :id
      fields :display_id, :status, :status_name, :subject, :created_at, :stakeholders_info
      field :requester_id
      association :requester, name: :initiator, blueprint: UserBlueprint, view: :requester_ticket_index
      association :ticket, name: :parent_ticket, blueprint: Ticket::TicketBlueprint, view: :offboarding_ticket_fields, if: -> (req, _options) { req.ticket_id.present? } do |req|
        req.ticket || Account.current.archived_tickets.find_by(ticket_id: req.ticket_id)
      end
      field :fetch_request_fields, name: :custom_fields
    end
  end
end

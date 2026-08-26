# frozen_string_literal: true
class Ticket::TicketStatesBlueprint < ApplicationBlueprint
  view :skeleton do
    exclude :id
    fields :ticket_id, :opened_at, :group_escalated, :inbound_count, :status_updated_at, :outbound_count, :pending_since, :resolved_at, :closed_at, :first_assigned_at, :assigned_at, :agent_responded_at, :requester_responded_at
    field :first_response_time, name: :first_responded_at
    field :first_resp_time_by_bhrs, name: :first_resp_time_in_secs
    field :resolution_time_by_bhrs, name: :resolution_time_in_secs
  end

  view :public_ticket_show do
    include_view :skeleton
    exclude :requester_responded_at
  end

  view :private_ticket_show do
    include_view :public_ticket_show
    field :requester_responded_at
    field :sla_timer_stopped_at, name: :stopped_since
    excludes :opened_at, :group_escalated, :inbound_count, :outbound_count, :pending_since
  end

  # board ui doesn't require other stats field
  view :default_board_view do
    fields :status_updated_at, :resolved_at, :closed_at, :updated_at, :pending_since
  end
end

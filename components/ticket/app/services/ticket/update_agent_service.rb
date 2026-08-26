# frozen_string_literal: true

module Ticket
  class UpdateAgentService < ApplicationService
    attr_reader :ticket, :agent_id, :assigned_via_route_service

    def initialize(ticket:, agent_id:, assigned_via_route_service:)
      @ticket = ticket
      @agent_id = agent_id
      @assigned_via_route_service = assigned_via_route_service
    end

    def call
      ticket.assigned_via_route_service = assigned_via_route_service
      ticket.update(responder_id: agent_id)
    end
  end
end

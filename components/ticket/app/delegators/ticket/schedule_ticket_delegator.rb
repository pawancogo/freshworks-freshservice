# frozen_string_literal: true

module Ticket
  class ScheduleTicketDelegator < BaseDelegator
    include Ticket::MspTicketValidation
    include ParserUtil

    attr_accessor :ticket, :workspace, :email, :requester_id, :requested_for_email, :requested_for_id

    def initialize(ticket, workspace, schedule, params = {})
      @ticket = ticket
      @workspace = workspace
      @schedule = schedule
      @handler = schedule.handler
      @email = extract_email(@handler.handler_data.dig(:helpdesk_ticket, :email)) if valid_email?(@handler.handler_data.dig(:helpdesk_ticket, :email))
      @requester_id = @handler.handler_data.dig(:helpdesk_ticket, :requester_id)
      @requested_for_email = @handler.handler_data.dig(:helpdesk_ticket, :requested_for_email)
      @requested_for_id = @handler.handler_data.dig(:helpdesk_ticket, :requested_for_id)
      super(params)
    end

    private

    def workspace_object
      workspace
    end

    def workspace_id
      workspace.try(:display_id)
    end
  end
end

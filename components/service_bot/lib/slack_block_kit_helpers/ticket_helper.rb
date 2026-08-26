# frozen_string_literal: true

module SlackBlockKitHelpers
  module TicketHelper
    def inc_field_params(field, params)
      ServiceBot::Slack::TicketType::ParamsFactory::TICKET_TYPE_HANDLER['INC'].new(field: field, params: params).call
    end

    def sr_field_params(field, params)
      ServiceBot::Slack::TicketType::ParamsFactory::TICKET_TYPE_HANDLER['SERVICE_REQUEST'].new(field: field, params: params).call
    end

    def department_arr
      User.current.agent? ? agent_departments : requester_departments
    end

    def agent_departments
      @_agent_departments ||= WorkspaceStrategies::Scoper::Base.new(mod: :departments, workspace: Workspace.current).call
    end

    def requester_departments
      @_requester_departments ||= User.current.departments
    end

    def self.ember_ticket_url(ticket)
      recipient_host = User.current.blank? ? nil : User.current.client&.portal&.host
      protocol ||= Account.current.url_protocol
      "#{protocol}://#{WorkspaceStrategies::Helpers::Ticket.fetch('portal_host', ticket, recipient_host)}#{Ember::PathConstants::TICKETS_LIST_PATH}/#{ticket.display_id}"
    end
  end
end

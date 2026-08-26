# frozen_string_literal: true

module ServiceBot
  module Helpers
    module Ticket
      module UrlHelper
        # Determine the portal host for both MSP and ITSM scenarios
        # @param ticket [Ticket] The ticket object
        # @param user [User, nil] The current user (defaults to User.current)
        # @return [String] The portal host to use for URL generation
        def self.portal_host(ticket, user = nil)
          user ||= User.current
          recipient_host = user.present? ? user.client&.portal&.host : nil
          WorkspaceStrategies::Helpers::Ticket.fetch('portal_host', ticket, recipient_host)
        end

        # Generate helpdesk ticket URL with appropriate portal host
        # @param ticket [Ticket] The ticket object
        # @param user [User, nil] The current user (defaults to User.current)
        # @param protocol [String, nil] The protocol to use (defaults to Account.current.url_protocol)
        # @return [String] The complete helpdesk ticket URL
        def self.helpdesk_ticket_url(ticket, user = nil, protocol: nil)
          host = portal_host(ticket, user)
          protocol ||= Account.current.url_protocol
          Rails.application.routes.url_helpers.helpdesk_ticket_url(ticket, host: host, protocol: protocol)
        end

        # Generate support portal URL with appropriate portal host
        # @param ticket [Ticket] The ticket object
        # @param user [User, nil] The current user (defaults to User.current)
        # @return [String] The complete support ticket URL
        def self.support_ticket_url(ticket, user = nil)
          host = portal_host(ticket, user)
          Rails.application.routes.url_helpers.support_ticket_url(id: ticket.display_id, host: host, protocol: 'https')
        end
      end
    end
  end
end

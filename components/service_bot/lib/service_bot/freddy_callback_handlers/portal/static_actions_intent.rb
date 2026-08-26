# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Portal
      class StaticActionsIntent
        ACTION_HANDLER = {
          show_specific_ticket: ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowSpecificTicket,
          show_my_tickets: ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowMyTickets,
          show_my_closed_tickets: ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowMyClosedTickets,
          show_my_pending_tickets: ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowMyPendingTickets,
          report_incident: ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ReportIncident,
          show_my_approvals: ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowMyApprovals,
          filter_my_tickets: ServiceBot::FreddyCallbackHandlers::Portal::StaticActions::ShowMyTickets # fallback to showmytickets as we do not have filter_my_tickets for portal
        }.with_indifferent_access
        ACTION_HANDLER.default = ServiceBot::FreddyCallbackHandlers::Portal::UnknownIntent

        def initialize(params:)
          @params = params
        end

        def call
          ACTION_HANDLER[action].new(params: @params).call
        end

        private

        def action
          @params[:responses].first[:intent_meta][:action]
        end
      end
    end
  end
end

# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module StaticActions
        class Group
          STATIC_ACTIONS_HANDLER = {
            educate_user: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::EducateUser,
            greeting_with_educate_user: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::EducateUser,
            report_incident: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::RaiseTicket,
            show_my_tickets: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch,
            show_my_closed_tickets: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch,
            show_my_pending_tickets: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch,
            show_my_approvals: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch,
            show_specific_ticket: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch,
            filter_my_tickets: ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::ContextSwitch
          }.with_indifferent_access
          STATIC_ACTIONS_HANDLER.default = ServiceBot::FreddyCallbackHandlers::Gchat::StaticActions::Group::Default

          def initialize(params:)
            @params = params
          end

          def call
            STATIC_ACTIONS_HANDLER[action].new(params: @params).call
          end

          private

          def action
            @params[:responses][0][:intent_meta][:action]
          end
        end
      end
    end
  end
end

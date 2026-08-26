# frozen_string_literal: true
module ServiceBot
  module ExperienceHandler
    module Msteams
      module Group
        class OpenTicketUpdateForm
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper

          def initialize(params:)
            @params = params
          end

          def call
            set_default_locale
            agents.present? ? success_view : error_view
          end

          private

          def success_view
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :open_update_ticket_form,
              template_params: template_params
            ).task_fetch_payload
          end

          def template_params
            { agents: agents, ticket_id: payload['ticket_id'], default_agent: default_agent, set_default_locale: payload['set_default_locale'] }
          end

          def agents
            @agents ||= ticket.group.agents.pluck(:name, :email)
          end

          def ticket
            @_ticket ||= Account.current.tickets.find_by(display_id: payload['ticket_id'])
          end

          def default_agent
            ticket.responder&.email
          end

          def error_view
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :_simple_message_msteams,
              template_params: { message: I18n.t("answer_bot.no_agent_group"), width: 'small' }
            ).task_fetch_payload
          end

          def set_default_locale
            I18n.locale = I18n.default_locale if payload['set_default_locale']
          end
        end
      end
    end
  end
end

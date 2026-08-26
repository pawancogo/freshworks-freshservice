# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      module StaticActions
        class ShowSpecificTicket < ServiceBot::A3CallbackHandlers::BaseIntent
          include ServiceBot::A3CallbackHandlers::Msteams::TicketApprovalsData
          include ServiceBot::A3CallbackHandlers::Msteams::TicketActionButtons
          include ServiceBot::Helpers::AccountDomainHelper
          include ServiceBot::Message::PayloadTypeResolver

          # V1 :ticket_card uses an SR-superset of i18n keys (works for both Ticket and SR).
          TICKET_CARD_I18N = %i[status priority due_by reply submit add_a_comment add_private_note more_details private_note_comment total_cost requested_item qty price].freeze

          def call
            v1_dm_path? ? post_v1_dm_message : post_message
          end

          private

          def v1_dm_path?
            !Account.current.msteams_v2_account?
          end

          def post_v1_dm_message
            ServiceBot::Actions::V1::PostMessage.new(payload: v1_dm_payload).call
          end

          def v1_dm_payload
            return v1_ticket_not_found_payload if ticket.blank?

            ServiceBot::Message::PayloadFactory.new(
              template: :ticket_card,
              values: v1_ticket_card_values,
              to: channel_context&.dig(:user_email),
              params: payload_factory_params
            ).call
          end

          def v1_ticket_card_values
            {
              ticket: ticket_hash_for_template(ticket),
              meta: { error: nil, agent: User.current.agent?, show_reply: User.current.customer? || User.current.privilege?(:reply_ticket), hide_actions: false },
              translations: ticket_card_translations
            }
          end

          def v1_ticket_not_found_payload
            ServiceBot::Message::PayloadFactory.new(
              template: :simple_message_text,
              values: { message: I18n.t('answer_bot.ticket_not_found') },
              to: channel_context&.dig(:user_email),
              params: payload_factory_params
            ).call
          end

          def ticket_card_translations
            TICKET_CARD_I18N.index_with { |key| I18n.t("answer_bot.templates.#{key}") }
          end

          def payload_factory_params
            @params.merge(channel_context: channel_context || {})
          end

          def post_message
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def payload
            return ticket_not_found_payload if ticket.blank?

            template_params = template_params_for_ticket_card
            if group_scope?
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :ticket_card,
                template_params: template_params
              ).teams_channel_payload
            elsif Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(
                template: :ticket_card,
                template_params: template_params
              )
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :ticket_card,
                template_params: template_params
              ).teams_dm_payload
            end
          end

          def ticket_not_found_payload
            not_found_params = { message: I18n.t('answer_bot.ticket_not_found') }
            if group_scope?
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :text_message,
                template_params: not_found_params
              ).teams_channel_payload
            elsif Account.current.mee_msteams_streaming?
              dm_or_streaming_payload(
                template: :text_message,
                template_params: not_found_params
              )
            else
              ServiceBot::Actions::MessagePayloadFactory.new(
                context: channel_context,
                template: :text_message,
                template_params: not_found_params
              ).teams_dm_payload
            end
          end

          def ticket
            @ticket ||= tickets.first
          end

          def template_params_for_ticket_card
            display_id = ticket.with_indifferent_access[:id].to_i
            helpdesk_ticket = helpdesk_ticket_for_display_id(display_id)
            {
              ticket: ticket_hash_for_template(ticket),
              meta: { message: nil, account_domain: account_domain },
              buttons: ticket_action_buttons(helpdesk_ticket)
            }
          end
        end
      end
    end
  end
end

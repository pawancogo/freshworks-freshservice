# frozen_string_literal: true
module ServiceBot
  module Msteams
    module Notifications
      module Group
        class TicketAssign
          include ServiceBot::Msteams::Notifications::TicketNotificationHelper

          def initialize(params:)
            @params = params
          end

          def call
            set_current_user
            post_notifications_to_channels
          end

          private

          def post_notifications_to_channels
            ServiceBot::Actions::PostMessage.new(payload: notification_payload).call
          end

          def ticket
            Account.current.tickets.find(@params[:object_id])
          end

          def notification_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: group_context,
              template: :ticket_card,
              template_params: template_params
            ).teams_channel_payload
          end

          def template_params
            { meta: meta, ticket: ticket_data, buttons: buttons_list }
          end

          def ticket_data
            ::Ticket::TicketBlueprint.render_as_hash(ticket, view: ticket.service_request? ? :channel_service_request_card : :channel_card)
          end

          def meta
            { message: I18n.t('answer_bot.user_ticket_assign_to_group', user: User.current.try(:name) || I18n.t('answer_bot.templates.system')), account_domain: portal_domain }
          end

          def get_channel_id
            Account.current.servicebot_mappings.msteams.where(mappable_id: ticket.group.id).first&.external_group_id
          end

          def group_context
            { group_id: get_channel_id, channel_type: 'ms_teams' }
          end

          def buttons_list
            ServiceBot::Msteams::ButtonsHelper.new(params: { ticket: ticket, set_default_locale: true }).construct_buttons_list([:group_update_ticket, :group_conversation_reply])
          end

          def set_current_user
            Account.current.users.find(@params[:options][:doer_id]).make_current if @params[:options][:doer_id].present?
          end
        end
      end
    end
  end
end

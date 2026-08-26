# frozen_string_literal: true

module ServiceBot
  module Message
    module Msteams
      module Group
        class FetchTickets
          include ServiceBot::ExperienceHandler::Msteams::PayloadHelper

          def initialize(params:)
            @params = params
          end

          def call
            (User.current.agent? && group_channel_mapping.present?) ? post_my_tickets_group_buttons : post_error_message
          end

          private

          def post_my_tickets_group_buttons
            ServiceBot::Actions::PostMessage.new(payload: payload).call
          end

          def post_error_message
            ServiceBot::Actions::PostMessage.new(payload: error_payload).call
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :show_my_tickets_in_group,
              template_params: template_params,
              context: channel_context
            ).teams_channel_payload
          end

          def error_payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              template: :simple_message_msteams,
              template_params: { message: message, weight: 'Default' },
              context: channel_context
            ).teams_channel_payload
          end

          def channel_context
            {
              event_type: event_type,
              scope: @params[:group_id].present? ? 'GROUP' : 'DM',
              channel_type: @params[:channel_type],
              channel_id: @params[:client][:channel_id],
              user_email: email_id,
              group_id: @params[:group_id],
              channel_thread_id: @params[:channel_thread_id]
            }
          end

          def event_type
            @_event_type ||= @params[:event].downcase
          end

          def template_params
            {
              event_type: event_type,
              statuses: Helpdesk::TicketStatus.status_names_by_key(Account.current).map { |key, value| { title: value, value: key.to_s } },
              priorities: TicketConstants::PRIORITIES.map { |i| { title: TicketConstants.translate_priority_name(i[2]), value: i[2].to_s } },
            }
          end

          def group_channel_mapping
            Account.current.servicebot_mappings.msteams.find_by(external_group_id: @params[:group_id])
          end

          def message
            User.current.customer? ? I18n.t('answer_bot.do_not_have_privilege') : I18n.t('answer_bot.no_channel_associated')
          end
        end
      end
    end
  end
end

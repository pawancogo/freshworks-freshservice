# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module V2
        module StaticActions
          class FilterMyTickets
            include ServiceBot::FreddyCallbackHandlers::Msteams::V2::StaticActions::StaticActionsHelper
            include ServiceBot::Message::PayloadTypeResolver

            def initialize(params:)
              @params = params
            end

            def call
              ask_user_to_check_dm_in_channel
              User.current.agent? ? post_agent_filter_options : post_requester_filter_options
            end

            private

            def post_agent_filter_options
              User.current.privilege?(:manage_tickets) ? agent_filter_options_response : agent_invalid_access_response
            end

            def post_requester_filter_options
              ServiceBot::Actions::PostMessage.new(payload: requester_payload).call
            end

            def requester_payload
              if Account.current.mee_msteams_streaming?
                dm_or_streaming_payload(template: :requester_ticket_filter_options, template_params: { trace_id: @params[:responses].first[:trace_id], conversation_id: @params[:conversation_id], event_type: @params[:channel_context][:event_type] })
              else
                ServiceBot::Actions::MessagePayloadFactory.new(
                  context: @params[:channel_context],
                  template: :requester_ticket_filter_options,
                  template_params: { trace_id: @params[:responses].first[:trace_id], conversation_id: @params[:conversation_id], event_type: @params[:channel_context][:event_type] }
                ).teams_dm_payload
              end
            end

            def agent_filter_options_response
              ServiceBot::Actions::PostMessage.new(payload: agent_filters_options_payload).call
            end

            def agent_filters_options_payload
              if Account.current.mee_msteams_streaming?
                dm_or_streaming_payload(template: :agent_ticket_filter_options, template_params: template_params)
              else
                ServiceBot::Actions::MessagePayloadFactory.new(
                  context: @params[:channel_context],
                  template: :agent_ticket_filter_options,
                  template_params: template_params
                ).teams_dm_payload
              end
            end

            def agent_invalid_access_response
              ServiceBot::Actions::PostMessage.new(payload: error_payload).call
            end

            def template_params
              {
                priorities: TicketConstants::PRIORITIES.map { |i| { title: TicketConstants.translate_priority_name(i[2]), value: i[2].to_s } },
                statuses: Helpdesk::TicketStatus.status_names_by_key(Account.current).map { |key, value| { title: value, value: key.to_s } },
                event_type: @params[:channel_context][:event_type]
              }
            end

            def error_payload
              if Account.current.mee_msteams_streaming?
                dm_or_streaming_payload(template: :text_message, template_params: { message: I18n.t('answer_bot.do_not_have_privilege') })
              else
                ServiceBot::Actions::MessagePayloadFactory.new(
                  context: @params[:channel_context],
                  template: :text_message,
                  template_params: { message: I18n.t('answer_bot.do_not_have_privilege') }
                ).teams_dm_payload
              end
            end
          end
        end
      end
    end
  end
end

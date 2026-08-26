# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Unknown
      module AgentHandoverHandler
        include ::ServiceBot::ExperienceHandler::Slack::ChannelContext
        include ServiceBot::Message::Slack::AutoTicketCreationMethods
        include ServiceBot::Message::Slack::StreamingMessageHandler

        def handle_agent_handover(scope, params)
          @params = params
          @scope = scope
          return unless agent_handover_status?
          post_agent_handover_response
        end

        private

        def post_agent_handover_response
          if Account.current.slack_group_streaming?
            post_or_update_message(create_agent_handover_response)
          else
            ServiceBot::Actions::PostMessage.new(payload: create_agent_handover_response).call
          end
        end

        def agent_handover_status?
          Account.current.mee_agent_live_handover? && status == 'AGENT_HANDOVER'
        end

        def action_id_for_scope
          return 'FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_DM' if @scope.nil?
          case @scope.downcase
          when 'channel'
            "FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_GROUP"
          else
            "FS_SERVICE_BOT_SLACK_AGENT_LIVE_HELP_IN_DM"
          end
        end

        def create_agent_handover_response
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: Account.current.slack_group_streaming? ? channel_context : @params[:channel_context],
            template: :agent_handover_response,
            template_params: template_params
          ).send(@scope.downcase + '_payload')
        end

        def template_params
          {
            message: I18n.t('answer_bot.templates.agent_handover_message', video_call_link: get_video_call_link, room_name: get_video_link_text),
            action_id: action_id_for_scope,
            button_name: I18n.t('answer_bot.templates.get_live_agent_help'),
            parent_thread_id: parent_thread_id,
            video_call_link: get_video_call_link,
            group_id: @params[:channel_context][:group_id],
            channel_unique_id: @params[:channel_context][:channel_unique_id],
            trace_id: trace_id,
            query_text: @params[:query_text][0..500],
            conversation_id: @params[:conversation_id],
            auto_ticket_creation: @scope.casecmp('channel').zero? && va_auto_incident_creation_enabled?,
            auto_ticket: slack_thread&.threadable
          }
        end

        def parent_thread_id
          @params[:channel_context][:channel_thread_id] || @params[:channel_context][:channel_message_id]
        end

        def trace_id
          @params[:message_id]
        end

        def status
          @params.dig(:responses, 0, :intent_meta, :status)
        end
      end
    end
  end
end

# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      module FeedbackButtonHelper
        include ServiceBot::Message::Scope
        def post_feedback_controls_to_thread
          ServiceBot::Actions::PostMessage.new(payload: feedback_buttons_payload).call
        end

        def feedback_buttons_payload
          dm_scope? ? feedback_control_suggestions_payload.dm_payload : feedback_control_suggestions_payload.channel_ephemeral_payload
        end

        def feedback_control_suggestions_payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: @params[:channel_context],
            template: :channel_summary_feedback_controls,
            template_params: template_params
          )
        end

        def template_params
          {
            feedback_controls: { show_thumbs_up: true, show_thumbs_down: true, hide_raise_a_ticket: true, v3_raise_ticket: (follow_up_required? and Account.current.virtual_agent_v3?), agent_live_handover: Account.current.mee_agent_live_handover? },
            conversation_id: @params[:conversation_id],
            channel_unique_id: @params[:channel_context][:channel_unique_id],
            group_id: @params[:channel_context][:group_id],
            parent_thread_id: @params[:channel_context][:channel_thread_id],
            query_text: @params[:query_text],
            scope: @params[:channel_context][:scope],
            trace_id: @params[:message_id]
          }
        end
      end
    end
  end
end

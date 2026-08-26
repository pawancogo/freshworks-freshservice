# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Msteams
      module FeedbackButtonHelper
        include ServiceBot::Message::Scope

        def post_feedback_buttons
          ServiceBot::Actions::PostMessage.new(payload: feedback_buttons_payload).call
        end

        private

        def feedback_buttons_payload
          dm_scope? ? payload.teams_dm_payload : payload.teams_channel_payload
        end

        def payload
          ServiceBot::Actions::MessagePayloadFactory.new(
            context: @params[:channel_context],
            template: :summarised_feedback_controls,
            template_params: feedback_buttons_params
          )
        end

        def feedback_buttons_params
          {
            trace_id: @params[:message_id],
            channel_unique_id: @params[:channel_context][:channel_unique_id],
            conversation_id: @params[:conversation_id],
            scope: @params[:channel_context][:scope],
            query_text: @params[:query_text],
          }
        end
      end
    end
  end
end

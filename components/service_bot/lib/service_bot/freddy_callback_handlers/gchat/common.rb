# frozen_string_literal: true
module ServiceBot
  module FreddyCallbackHandlers
    module Gchat
      module Common
        def template_common_values(scope, feedback_property: nil)
          {
            trace_id: trace_id,
            parent_thread_id: parent_thread_id,
            group_id: @params[:channel_context][:group_id],
            query_text: query_text,
            parent_query_text: parent_query_text,
            scope: scope,
            conversation_id: @params[:conversation_id],
            raise_ticket_portal_url: ServiceBot::Gchat::RaiseTicketPortalUrl.build(
              user: User.current,
              query_text: query_text,
              trace_id: trace_id,
              conversation_id: @params[:conversation_id],
              is_helpful: false
            ),
            event_type: @params[:channel_context][:event_type],
            markdown_text: markdown_text,
            channel_unique_id: @params[:channel_context][:channel_unique_id],
            gchat_feedback_thumbs_up_payload: gchat_thumbs_feedback_click_payload(scope, 'YES'),
            gchat_feedback_thumbs_down_payload: gchat_thumbs_feedback_click_payload(scope, 'NO')
          }
        end

        def query_text
          @params[:query_text][0..500]
        end

        private

        def gchat_thumbs_feedback_click_payload(scope, suffix)
          {
            action_id: "FS_SERVICE_BOT_GCHAT_SOLUTION_SUGGESTIONS_FEEDBACK_IN_#{scope}_#{suffix}",
            group_id: @params[:channel_context][:group_id],
            parent_thread_id: parent_thread_id,
            trace_id: trace_id,
            query_text: @params[:parent_query_text] || @params[:query_text],
            conversation_id: @params[:conversation_id],
            channel_unique_id: @params[:channel_context][:channel_unique_id]
          }
        end

        def trace_id
          @params[:message_id]
        end

        def parent_thread_id
          @params[:channel_context][:channel_thread_id] || @params[:channel_context][:channel_message_id]
        end

        def parent_query_text
          return unless @params[:parent_query_text]
          @params[:parent_query_text][0..500]
        end

        def markdown_text
          @params[:channel_context][:markdown_text]
        end

        def chatgpt_enabled?
          Account.current.va_summarize_enabled?
        end

        def feedback_message
          chatgpt_enabled? ? " " : I18n.t('answer_bot.templates.try_below_options')
        end

        def summary_response_status?
          @params[:responses].first.dig(:intent_meta, :status).eql?(ServiceBot::SUMMARIZATION_STATUS)
        end

        def conv_summary_from_freddy
          ServiceBot::Freddy::ConvSummary.new( params: @params ).call
        end
      end
    end
  end
end

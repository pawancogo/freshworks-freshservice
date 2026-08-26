# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class FeedbackIntent
        module FeedbackTemplateParams
          private

          def feedback_template_params(dm_controls_scope = nil, context_switched_conversation_id = nil)
            new_channel_context = channel_context.presence || {}.with_indifferent_access
            context = new_channel_context.merge(scope: dm_controls_scope || scope)
            {
              channel_unique_id: new_channel_context[:channel_unique_id],
              conversation_id: context_switched_conversation_id || conversation_id,
              channel_type: new_channel_context[:channel_type],
              scope: context[:scope],
              query_text: markdown_text || quick_reply_payload[:user_query],
              context: context,
              data: quick_reply_payload,
              trace_id: quick_reply_payload[:uuid]
            }
          end

          # First quick-reply option payload (e.g. Yes/No) carries trace metadata from A3.
          def quick_reply_payload
            @quick_reply_payload ||= begin
              reply_contents = Array(first_message[:reply_contents])
              block = reply_contents.find { |r| r[:type].to_s == 'button_options' }
              return {}.with_indifferent_access unless block

              sections = block.dig(:data, :sections) || []
              contents = sections.flat_map { |s| Array(s[:contents]) }
              first = contents.first
              (first&.dig(:payload) || {}).with_indifferent_access
            end
          end
        end
      end
    end
  end
end

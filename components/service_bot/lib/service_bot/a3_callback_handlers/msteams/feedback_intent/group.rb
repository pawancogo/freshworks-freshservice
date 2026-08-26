# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Msteams
      class FeedbackIntent
        class Group < ServiceBot::A3CallbackHandlers::BaseIntent
          include FeedbackIntent::FeedbackTemplateParams

          def call
            sleep(1)
            ServiceBot::Actions::PostMessage.new(payload: feedback_payload).call
          end

          private

          def feedback_payload
            if context_switched?
              feedback_message(scope: 'DM', context_switched_conversation_id: context_switched_conversation_id).teams_dm_payload
            else
              feedback_message(scope: 'GROUP').teams_channel_payload
            end
          end

          def context_switched_conversation_id
            "#{Account.current.id}_#{User.current.id}"
          end

          def context_switched?
            BaseRedis.key_exists?(context_switch_key)
          end

          def context_switch_key
            @context_switch_key ||= Redis::RedisKeys::VA_SCOPE_SWITCH % {
              account_id: Account.current,
              conversation_id: conversation_id
            }
          end

          def feedback_message(scope: nil, context_switched_conversation_id: nil)
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context,
              template: :summarised_feedback_controls,
              template_params: feedback_template_params(scope, context_switched_conversation_id)
            )
          end
        end
      end
    end
  end
end

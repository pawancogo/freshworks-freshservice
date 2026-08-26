# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      module SrMultiturnIntent
        class PrivateHandler <
          ServiceBot::FreddyCallbackHandlers::Slack::SrMultiturnIntent::PrivateHandler
          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_multiturn_response
          end

          def dm_thread_support_enabled?
            group_scope?
          end

          def post_multiturn_response
            post_or_update_message(payload)
          end

          def payload
            ServiceBot::Actions::MessagePayloadFactory.new(
              context: channel_context.merge(va_scope_switch_ref_id),
              template: :sr_simple_message,
              template_params: { message: message, context_switch_message: context_switch_message }
            ).dm_payload
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

module ServiceBot
  module A3CallbackHandlers
    module Slack
      module CreateServiceRequest
        class ConfirmationMessagePrivateHandler <
          ServiceBot::FreddyCallbackHandlers::Slack::CreateServiceRequest::ConfirmationMessagePrivateHandler
          def call
            ask_user_to_check_dm_in_channel
            set_va_scope_switch_metadata_in_redis
            post_scope_switch_message
            notify_user
            save_thread_id
            save_slack_meta_info if emoji_support?
            post_ticket_sync_message_in_dm_thread
            handle_context_switch_flow if slack_reactions_write_enabled? && scope_switch_data.present?
          end

          def dm_thread_support?
            true
          end

          def slack_streaming_enabled?
            true
          end

          def slack_reactions_write_enabled?
            true
          end

          def conversational_support_enabled?
            group_scope?
          end
        end
      end
    end
  end
end

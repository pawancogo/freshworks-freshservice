# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      class LoadingIntent
        include ServiceBot::Message::Slack::AutoTicketCreationMethods
        include ServiceBot::Message::Scope
        def initialize(params:)
          @params = params
        end

        def call
          return if (!Account.current.slack_group_streaming? && group_scope?) || message_already_sent?
          add_eyes_emoji_to_thread if should_add_eyes_emoji?
          SidekiqWorker.enqueue(ServiceBot::LoadingIntentWorker, params: @params.with_indifferent_access)
        end

        private

        def message_already_sent?
          ServiceBot::LoadingEvent.new(channel_context: @params[:channel_context]).message_already_sent?
        end

        def should_add_eyes_emoji?
          group_scope? &&
          parent_message? &&
          va_auto_incident_creation_enabled? &&
          can_post_emoji?
        end

        def parent_message?
          @params.dig(:channel_context, :is_parent_message) == true
        end

        def can_post_emoji?
          Account.current.mee_slack_reactions_write? &&
          Account.current.va_summarize_enabled? &&
          current_workspace.slack_app_gte?(ServiceBot::SLACK_REACTIONS_WRITE_VERSION)
        end

        def add_eyes_emoji_to_thread
          ServiceBot::Actions::PostEmoji.new(payload: emoji_payload).call
        rescue => e
          Rails.logger.error("Failed to add eyes emoji in loading intent for thread #{thread_id}: #{e.message}")
        end

        def emoji_payload
          {
            body: {
              act_as: "bot",
              realm_emoji_identifier: "eyes",
              realm: "slack",
              realm_channel_id: @params.dig(:channel_context, :ext_channel_id),
              realm_workspace_id: workspace_id
            },
            thread_id: thread_id
          }
        end

        def thread_id
          @params.dig(:channel_context, :channel_thread_id)
        end
      end
    end
  end
end

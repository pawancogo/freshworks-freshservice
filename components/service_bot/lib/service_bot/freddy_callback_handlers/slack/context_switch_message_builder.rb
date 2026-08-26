# frozen_string_literal: true

module ServiceBot
  module FreddyCallbackHandlers
    module Slack
      class ContextSwitchMessageBuilder
        def initialize(params:)
          @params = params
        end

        def call
          I18n.t('answer_bot.slack.context_switch_message', user_handle: user_handle, channel_name: channel_name, query: query_text) if conversational_support_in_channel?
        end

        private

        # Advice/A3 echoes +scope+ inside merged +channel_context+ (same as Freddy). Prefer a
        # case-insensitive check like `A3CallbackHandlers::BaseIntent#group_scope?`—payloads may use
        # "GROUP", "group", or symbols after indifferent hash coercion.
        def conversational_support_in_channel?
          group_scope_in_channel_context? &&
            (Account.current.conversational_support_in_slack_channel? || Account.current.chat_ai_agent_studio_enabled?)
        end

        def group_scope_in_channel_context?
          @params.dig(:channel_context, :scope).to_s.casecmp('group').zero?
        end

        def user_handle
          "@#{User.current.email.split('@').first}"
        end

        def channel_name
          slack_channel.present? ? slack_channel['realm_channel_name'] : 'channel'
        end

        def slack_channel
          gid = @params.dig(:channel_context, :group_id)
          @_slack_channel ||= slack_groups&.find { |slack_group| slack_group['id'].eql?(gid.to_s) }
        end

        def slack_groups
          @_slack_groups ||= ServiceBot::Actions::SlackGroups.new.call
        end

        # Freddy sends top-level +query_text+; Agent Studio (A3) passes the user phrase as
        # +channel_context.markdown_text+ after `MessageReceived` merges metadata.
        def query_text
          p = @params.respond_to?(:with_indifferent_access) ? @params.with_indifferent_access : @params
          raw = p[:query_text].presence ||
                p.dig(:channel_context, :markdown_text).presence ||
                p.dig(:metadata, :channel_context, :markdown_text).presence
          raw.to_s.truncate(50)
        end
      end
    end
  end
end

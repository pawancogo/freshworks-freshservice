# frozen_string_literal: true

module IntegrationServices
  module Services
    module ServiceBot
      module EventHandlers
        module Gchat
          class AppMention
            include IntegrationServices::Services::ServiceBot::EventHandlers::SessionHandler
            include ::ServiceBot::EventHandlers::CommonMethods
            INTENT_PREFERENCES =
              {
                solution_articles_enabled: true,
                service_items_enabled: true
              }.freeze

            HYBRID_RESPONSE_SIZE = 10

            def initialize(input = {})
              @params = input[:params]
              @application = input[:application]
              @account = Account.current
              @workspace_id = @params.dig(:client, :channel_unique_id)
            end

            def call
              if virtual_agent_enabled? && @account.gchat_conversational_va_exai_enabled?
                handle_session
                advice_from_freddy
              else
                notify_va_not_configured
              end
            end

            private

            def payload
              {
                query_text: query_text,
                intent_preferences: intent_preferences,
                channel_context: channel_context
              }
            end

            def intent_preferences
              {
                chatgpt_enabled: chatgpt_enabled?,
                coversational_form_fill: chatgpt_enabled?,
                smalltalk_enabled: true,
                static_actions_enabled: true,
                hybrid_response_enabled: true,
                hybrid_response_size: HYBRID_RESPONSE_SIZE,
                group_scope_multiturn_enabled: true,
                threaded_conversations_enabled: threaded_conversations?
              }
            end

            def channel_context
              {
                event_type: :app_mention,
                channel_message_id: @params[:channel_message_id],
                channel_thread_id: gchat_channel_thread_id,
                realm_workspace_id: @params.dig(:client, :channel_unique_id),
                group_id: @params[:group_id],
                scope: 'GROUP',
                channel_type: @params[:channel_type],
                channel_id: @params[:client][:channel_id],
                intent_preferences: INTENT_PREFERENCES.merge(intent_preferences),
                markdown_text: markdown_text,
                channel_name: channel_name,
                ext_channel_id: @params.dig(:ext_conversation_id)
              }.merge(threaded_conversations? ? threaded_conversations_context : {})
            end

            def query_text
              raw = markdown_text.presence || @params.dig(:message, :content, :text)
              raw&.gsub(::ServiceBot::MESSAGE_USER_STRING_SEARCH_REGEX, '')
                 &.gsub(::ServiceBot::MESSAGE_CHANNEL_HERE_MENTION_SEARCH_REGEX, '')
                 &.gsub(::ServiceBot::MESSAGE_FC_TAG_SEARCH_REGEX, '')
                 &.squish
            end

            def notify_va_not_configured
              SidekiqWorker.enqueue(::ServiceBot::Message::NotificationsWorker, channel_context.merge(handler: :va_not_configured))
            end

            def chatgpt_enabled?
              @account.conversational_support_in_gchat_channel? && @account.va_summarize_enabled?
            end

            def threaded_conversations?
              @account.va_summarize_enabled? # Gchat supports threaded conversations
            end

            def threaded_conversations_context
              {
                is_parent_message: ::ServiceBot::Gchat::ThreadHelper.parent_message?(
                  channel_message_id: @params[:channel_message_id],
                  channel_thread_id: @params[:channel_thread_id]
                )
              }
            end

            def gchat_channel_thread_id
              ::ServiceBot::Gchat::ThreadHelper.resolve_channel_thread_id(
                channel_message_id: @params[:channel_message_id],
                channel_thread_id: @params[:channel_thread_id]
              )
            end

            def channel_name
              ::ServiceBot::Actions::GchatGroups.new.channel_name_for(@params[:group_id])
            end

            # Gchat is currently single-workspace. Do not reuse Slack's multi-workspace resolver.
            def virtual_agent_enabled?
              raw = (@account.installed_app_data(:service_bot_gchat)&.configs || {}).with_indifferent_access
              inputs = (raw[:inputs].is_a?(Hash) ? raw[:inputs] : raw).with_indifferent_access
              !!inputs[:virtual_agent]
            end
          end
        end
      end
    end
  end
end

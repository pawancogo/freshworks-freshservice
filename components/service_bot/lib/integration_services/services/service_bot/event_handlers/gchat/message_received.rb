# frozen_string_literal: true

module IntegrationServices
  module Services
    module ServiceBot
      module EventHandlers
        module Gchat
          class MessageReceived
            include IntegrationServices::Services::ServiceBot::EventHandlers::SessionHandler
            include ::ServiceBot::EventHandlers::CommonMethods
            INTENT_PREFERENCES =
              {
                solution_articles_enabled: true,
                service_items_enabled: true
              }.freeze

            GCHAT_DM_SCOPE = 'DM'.freeze

            def initialize(input = {})
              @params = input[:params]
              @account = Account.current
              @application = input[:application]
              @workspace_id = @params.dig(:client, :channel_unique_id)
            end

            def call
              if va_ticket_reply?
                ::ServiceBot::VirtualAgentTicketReply.new(params: @params).call
              elsif virtual_agent_enabled? && @account.gchat_conversational_va_exai_enabled?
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

            def channel_context
              {
                event_type: :message_received,
                scope: GCHAT_DM_SCOPE,
                channel_type: @params[:channel_type],
                user_email: user_email,
                channel_id: @params[:client][:channel_id],
                intent_preferences: INTENT_PREFERENCES.merge(intent_preferences),
                markdown_text: markdown_text,
                dm_thread_id: dm_thread_id,
                external_group_id: ext_conversation_id,
                channel_unique_id: @params[:client][:channel_unique_id],
                ext_conversation_type: @params[:ext_conversation_type],
                ext_conversation_id: @params[:ext_conversation_id],
                channel_thread_id: gchat_channel_thread_id
              }.merge(va_summarized? ? threaded_conversations_context : {})
            end

            def ext_conversation_id
              @params[:ext_conversation_id]
            end

            def intent_preferences
              {
                smalltalk_enabled: true,
                static_actions_enabled: true,
                hybrid_response_enabled: true,
                hybrid_response_size: 10,
                chatgpt_enabled: chatgpt_enabled?,
                conversational_form_fill: chatgpt_enabled?,
                threaded_conversations_enabled: va_summarized?
              }
            end

            def chatgpt_enabled?
              @account.conversational_support_in_gchat_channel? && va_summarized?
            end

            def notify_va_not_configured
              SidekiqWorker.enqueue(::ServiceBot::Message::NotificationsWorker,
                                    @params.merge(user_email: user_email,
                                                  message: I18n.t(::ServiceBot::ChannelConstants::ERRORS[@params[:channel_type]][:va_not_configured]),
                                                  handler: :va_not_configured))
            end

            def query_text
              sanitized_query_text
            end

            def sanitized_query_text
              raw = markdown_text.presence || user_query_text
              raw&.gsub(::ServiceBot::MESSAGE_FC_TAG_SEARCH_REGEX, '')&.squish
            end

            def user_query_text
              @params.dig(:message, :content, :text) || @params.dig('message', 'content', 'text')
            end

            def user_email
              @params.dig(:app_users, 0, :profile, :profile_unique_id)
            end

            def thread_message?
              @params[:channel_thread_id].present?
            end

            def va_summarized?
              @account.va_summarize_enabled?
            end

            def dm_thread_id
              gchat_channel_thread_id if va_summarized?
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
              resolved = ::ServiceBot::Gchat::ThreadHelper.resolve_channel_thread_id(
                channel_message_id: @params[:channel_message_id],
                channel_thread_id: @params[:channel_thread_id]
              )
              resolved
            end

            # Gchat DM conversations can be threaded. When a user replies inside an existing VA-created
            # ticket thread, we treat it as a "ticket reply" continuation (not a new Freddy advice query).
            # The `ServicebotThread` lookup anchors the DM thread_id to a non-auto ticket so we can route
            # follow-up messages to `VirtualAgentTicketReply` and preserve context.
            # Use resolved thread id (same as +dm_thread_id+ / ThreadHelper) so replies match +ServicebotThread+
            # when FC sends only +channel_message_id+ or when thread id matches +ext_ch_thread_id+ from MESSAGE_DELIVERED.
            def va_ticket_reply?
              return false unless va_summarized?
              @account.servicebot_threads.non_auto_ticket.where(thread_id: gchat_channel_thread_id).where('scope = ? OR scope IS NULL', '1').first
            end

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

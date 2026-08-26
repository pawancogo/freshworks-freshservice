# frozen_string_literal: true

module IntegrationServices
  module Services
    module ServiceBot
      module EventHandlers
        module Portal
          class MessageReceived
            include IntegrationServices::Services::ServiceBot::EventHandlers::SessionHandler
            include ::ServiceBot::EventHandlers::Concerns::ChatAiAgentChannelConcern

            def initialize(input = {})
              @params = input[:params]
              @account = Account.current
            end

            def call
              return unless incoming_message_type.eql?('query')
              handle_session if @params[:preview].blank?
              a3_portal_advice_enabled? ? advice_from_a3 : advice_from_freddy
            end

            private

            def a3_portal_advice_enabled?
              chat_ai_agent_deployed_in_account_level? || @params[:preview].present?
            end

            def advice_from_a3
              IntegrationServices::Services::A3::Advice.new(payload: a3_advice_payload).call
            end

            def a3_advice_payload
              IntegrationServices::Services::A3::AdvicePayloadBuilder.new(
                params: @params,
                channel_context: channel_context,
                is_parent_message: parent_message?,
                query_text: markdown_text,
                product_ticket_id: dm_thread_id
              ).build
            end

            def advice_from_freddy
              IntegrationServices::Services::Freddy::Portal::Advice.new(
                params: @params,
                payload: advice_payload
              ).call
            end

            def incoming_message_type
              message_payload[:type]
            end

            def payload
              {
                query_text: markdown_text,
                intent_preferences: intent_preferences,
                channel_context: channel_context
              }
            end

            def channel_context
              {
                event_type: :message_received,
                channel_type: @params[:channel_type] || "support_portal",
                rts_channel: rts_channel,
                markdown_text: markdown_text,
                dm_thread_id: dm_thread_id,
                is_parent_message: parent_message?
              }
            end

            def intent_preferences
              {
                chatgpt_enabled: portal_va_enabled?,
                coversational_form_fill: portal_va_enabled?,
                contains_attachment: false,
                threaded_conversations_enabled: portal_va_enabled?,
                federated_search_enabled: true,
                gpt5_upgrade_enabled: @account.mee_gpt5_upgrade?
              }
            end

            def portal_va_enabled?
              @_portal_va_enabled ||= @account.virtual_agent_portal_enabled?
            end

            def rts_channel
              @params.dig(:context, :rts_channel)
            end

            def markdown_text
              message_payload[:content][:markdown_text]
            end

            def dm_thread_id
              thread_id = message_payload[:channel_thread_id]
              message_id = message_payload[:channel_message_id]
              thread_id.presence || message_id
            end

            def parent_message?
              thread_id = message_payload[:channel_thread_id]
              thread_id.blank?
            end

            def message_payload
              Array(@params[:message]).first || {}
            end
          end
        end
      end
    end
  end
end

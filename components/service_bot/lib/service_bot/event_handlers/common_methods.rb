# frozen_string_literal: true

module ServiceBot
  module EventHandlers
    module CommonMethods
      def virtual_agent_enabled?
        ::ServiceBot::Slack::CurrentWorkspace.new(workspace_id: @workspace_id).virtual_agent_enabled?
      end

      def advice_from_freddy
        ::IntegrationServices::Services::Freddy::Advice.new(params: @params, payload: advice_payload).call
      end

      def advice_from_agent_studio
        ::IntegrationServices::Services::A3::Advice.new(payload: a3_advice_payload).call
      end

      def a3_advice_payload
        ::IntegrationServices::Services::A3::AdvicePayloadBuilder.new(
          params: @params,
          channel_context: channel_context,
          is_parent_message: parent_message?,
          query_text: query_text,
          product_ticket_id: product_ticket_id
        ).build
      end

      def product_ticket_id
        @params[:channel_thread_id] || @params[:channel_message_id]
      end

      def active_agent_channel_instance_mapping_exists?
        ::AiAgentChannelMapping.active_agent_channel_instance_mapping_from_cache(
          @account.id,
          @params[:channel_type],
          @workspace_id
        ).present?
      end

      # Skipping only for Slack group scope no-mentions scenario (handlers implement +group_source?+, +user_email+).
      def notify_va_not_configured
        return if group_source?

        SidekiqWorker.enqueue(
          ServiceBot::Message::NotificationsWorker,
          @params.merge(
            user_email: user_email,
            message: I18n.t(ServiceBot::ChannelConstants::ERRORS[@params[:channel_type]][:va_not_configured]),
            handler: :va_not_configured
          )
        )
      end

      def markdown_text
        @params.dig(:message, :content, :markdown_text)
      end

      def multi_modal_fields
        return {} unless Account.current.mee_multi_modal_support?
        {
            query_text_with_attachments: ::ServiceBot::sanitize_all(markdown_text),
            attachments: @params.dig(:message, :attachments)
        }
      end

      def conversation_id
        @params[:channel_thread_id].presence || @params[:channel_message_id].presence
      end

      def other_user_involved_in_thread?
        return false if conversation_id.blank?

        key = Itil::RedisKeys::THREAD_OTHER_USER_INVOLVED % {
          account_id: @account.id,
          conversation_id: conversation_id
        }
        BaseRedis.key_exists?(key)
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

      # True when Agent Studio advice should not run: another user is involved in the thread
      # or VA scope-switch metadata is already in Redis. Logs the reason for observability.
      def skip_agent_studio_advice_for_thread_or_scope_switch?
        channel_label = @params[:channel_type]

        if other_user_involved_in_thread?
          Rails.logger.info(
            "ServiceBot MessageReceived: skipping Agent Studio advice (#{channel_label}) reason=thread_other_user_involved " \
            "account_id=#{@account.id} workspace_id=#{@workspace_id} conversation_id=#{conversation_id.inspect}"
          )
          return true
        end

        if context_switched?
          Rails.logger.info(
            "ServiceBot MessageReceived: skipping Agent Studio advice (#{channel_label}) reason=va_scope_switch_metadata_present " \
            "account_id=#{@account.id} workspace_id=#{@workspace_id} conversation_id=#{conversation_id.inspect}"
          )
          return true
        end

        false
      end
    end
  end
end

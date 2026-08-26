# frozen_string_literal: true

module ServiceBot
  class BotInteractionConsumer < ApplicationConsumer
    def consume_message
      return unless @event == 'bot_interaction'

      tenant_data = extract_tenant_data
      unless tenant_data
        Rails.logger.warn("BotInteractionConsumer - No valid tenant found in payload: #{payload.inspect}")
        return
      end

      tenant_account_id = tenant_data['tenant_account_id']
      if tenant_account_id.blank?
        Rails.logger.warn('BotInteractionConsumer - tenant_account_id is blank')
        return
      end

      Sharding.select_shard_of(tenant_account_id) do
        account = setup_account(tenant_account_id)
        return unless account&.chat_ai_agent_studio_enabled?

        dispatch_loading_event
      end
    rescue => e
      Rails.logger.error("BotInteractionConsumer - Processing failed: #{e.message}")
      Rails.logger.error("BotInteractionConsumer - Backtrace: #{e.backtrace}")
      raise e
    end

    private

    def setup_account(tenant_account_id)
      account = Account.fetch_by_id(tenant_account_id)
      unless account
        Rails.logger.warn("BotInteractionConsumer - Account not found for id: #{tenant_account_id}")
        return
      end

      account.make_current
      ActsAsTenant.current_tenant = account
      account
    end

    def dispatch_loading_event
      channel_context = extract_channel_context
      return if channel_context.blank?

      case channel_context['channel_type']
      when 'support_portal'
        dispatch_portal_loading(channel_context)
      when 'SLACK'
        dispatch_slack_loading(channel_context)
      when 'MS_TEAMS'
        dispatch_msteams_loading(channel_context)
      else
        Rails.logger.debug { "BotInteractionConsumer: no loading handler for channel_type=#{channel_context['channel_type'].inspect}" }
      end
    end

    def dispatch_portal_loading(channel_context)
      ServiceBot::LoadingEvent.new(channel_context: channel_context).save_epoch
      ServiceBot::A3CallbackHandlers::Portal::LoadingIntent.new(params: { metadata: { channel_context: channel_context } }.with_indifferent_access).call
    end

    # Same enqueue path as Freddy callbacks (streaming delay, group guards, emoji).
    def dispatch_slack_loading(channel_context)
      ServiceBot::FreddyCallbackHandlers::Slack::LoadingIntent.new(
        params: { channel_context: channel_context }.with_indifferent_access
      ).call
    end

    def dispatch_msteams_loading(channel_context)
      ServiceBot::FreddyCallbackHandlers::Msteams::LoadingIntent.new(
        params: { channel_context: channel_context }.with_indifferent_access
      ).call
    end

    def extract_tenant_data
      tenant_accounts = payload['tenant_accounts']
      return nil if tenant_accounts.blank?

      tenant_accounts.find { |ta| ta['tenant']&.upcase == 'FRESHSERVICE' }
    end

    def extract_channel_context
      context = payload.dig('model_properties', 'channel_context')
      return if context.blank?

      normalize_channel_context(context)
    end

    def normalize_channel_context(context)
      merged = context.deep_stringify_keys
      merged['rts_channel'] ||= merged['rtsChannel']
      merged['request_id'] ||= merged['requestId']
      merged['fs_request_id'] ||= merged['fsRequestId']
      merged['channel_type'] ||= merged['channelType']
      merged['event_type'] ||= merged['eventType']
      %w[rtsChannel requestId fsRequestId channelType eventType].each { |k| merged.delete(k) }
      merged.compact
    end
  end
end

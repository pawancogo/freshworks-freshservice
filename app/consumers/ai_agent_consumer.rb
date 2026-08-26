# frozen_string_literal: true

class AiAgentConsumer < ApplicationConsumer
  ALLOWED_PAYLOAD_TYPES = %w[agent_create agent_update agent_delete].freeze
  CHAT_AGENT = 'CHAT'

  def consume_message
    return unless ALLOWED_PAYLOAD_TYPES.include?(@event) && agent_type_chat?

    tenant_account_id = validated_tenant_account_id
    return unless tenant_account_id

    process_with_shard(tenant_account_id)
  rescue => e
    log_consumer_error(e)
    raise e
  end

  private

  def validated_tenant_account_id
    tenant_data = extract_tenant_data
    unless tenant_data
      Rails.logger.warn('AiAgent Consumer - No valid tenant found in payload')
      return nil
    end

    tenant_account_id = tenant_data['tenant_account_id']
    if tenant_account_id.blank?
      Rails.logger.warn('AiAgent Consumer - tenant_account_id is blank')
      return nil
    end

    tenant_account_id
  end

  def process_with_shard(tenant_account_id)
    Sharding.select_shard_of(tenant_account_id) do
      account = Account.fetch_by_id(tenant_account_id)
      account.make_current
      ActsAsTenant.current_tenant = account
      return unless Account.current.chat_ai_agent_studio_enabled?

      set_current_user if payload['actor']
      call_sync_service(account)
    end
  end

  def call_sync_service(account)
    Karafka::AiAgent::SyncService.call(
      event: @event,
      payload: @payload,
      model_properties: payload['model_properties'],
      model_changes: payload.dig('changes', 'model_changes'),
      associations: payload['associations'],
      action_epoch: payload['action_epoch'],
      account_id: account.id
    )
  end

  def log_consumer_error(error)
    Rails.logger.error("AiAgent Consumer - Processing failed: #{error.message}")
    Rails.logger.error("AiAgent Consumer - Backtrace: #{error.backtrace}")
  end

  def agent_type_chat?
    payload.dig('model_properties', 'agent_type') == CHAT_AGENT
  end

  def extract_tenant_data
    tenant_accounts = payload['tenant_accounts'] || payload.dig('model_properties', 'tenant_accounts')
    return nil if tenant_accounts.blank?

    fs_tenant = tenant_accounts.find { |ta| ta['tenant']&.upcase == 'FRESHSERVICE' }
    return fs_tenant if fs_tenant
  end

  def set_current_user
    user = User.find_by(id: payload.dig('actor', 'id'))
    user.make_current if user.present? && !user.system_user?
  end
end

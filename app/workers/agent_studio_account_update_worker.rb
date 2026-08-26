# frozen_string_literal: true

class AgentStudioAccountUpdateWorker < BaseWorker
  sidekiq_options queue: :ai_agent_studio_account_update, retry: 1

  include Ams::AgentStudioJwtConcern

  AI_AGENT_STUDIO_HOST = SERVICE_BOT_CONFIG.dig(:ai_agent_studio, :host)
  AI_AGENT_STUDIO_ACCOUNT_URI = SERVICE_BOT_CONFIG.dig(:ai_agent_studio, :account_uri)
  API_TIMEOUT = 60

  def perform(args)
    @account = Account.current
    @account_id = @account.id
    @payload = build_payload.to_json
    update_ai_agent_studio_account
  rescue => error
    Rails.logger.info("AI Agent Studio Account Update Failed for account_id: #{@account_id}, error: #{error.message}, \n Traceback: #{error.backtrace.join("\n")}")
    raise
  end

  private

  def update_ai_agent_studio_account
    log_payload
    response = RestClient::Request.execute(
      method: :put,
      url: url,
      payload: @payload,
      headers: build_headers,
      timeout: API_TIMEOUT
    )
    Rails.logger.info("AI Agent Studio Account Update Success - Response: #{response.body}")
  rescue => e
    Rails.logger.info("AI Agent Studio Account Update Failed - Error: #{e.inspect}, Message: #{e.message}, Response: #{e.response if e.respond_to?(:response)}")
    raise
  end

  def url
    "#{AI_AGENT_STUDIO_HOST}#{AI_AGENT_STUDIO_ACCOUNT_URI}?product=#{PRODUCT}&product_account_id=#{@account_id}"
  end

  def build_headers
    {
      'Authorization' => "Bearer #{generate_jwt_token}",
      'x-fwi-tenant-account-id' => @account_id.to_s,
      'x-fwi-tenant-id' => PRODUCT,
      'Content-Type' => 'application/json'
    }
  end

  def organisation
    @_organisation ||= @account.organisation_from_cache
  end

  def build_payload
    {
      account_domain: @account.full_domain,
      account_name: @account.name,
      account_admin_email: @account.admin_email,
      sku_type: @account.mode.upcase,
      org_id: organisation.org_uid,
      org_domain: organisation.domain,
      freshid_account_id: @account.freshid_account_id,
      bot_features: [{ ai_agent: { state: 'enabled' } }],
      widget_properties: {
          "host": organisation.domain,
          "token": 'cmjclffz200003b6ohjogbrax',
          "preview_widget_id": 'cmjclffz200003b6ohjogbrax'
      }
    }
  end

  def jwt_payload
    {
      iss: PRODUCT,
      iat: current_time,
      exp: current_time + JWT_EXPIRY_TIME.to_i,
      privileges: '0',
      product: PRODUCT,
      account_id: @account_id.to_s,
      user_id: '0',
      additional_info: nil,
      type: 'user',
      username: 'System'
    }
  end

  def log_payload
    Rails.logger.info("AI Agent Studio Account Update - URL: #{url}")
    Rails.logger.info("AI Agent Studio Account Update - Payload: #{@payload}")
  end
end

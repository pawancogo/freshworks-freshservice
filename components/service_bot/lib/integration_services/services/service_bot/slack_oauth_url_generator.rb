# frozen_string_literal: true

class IntegrationServices::Services::ServiceBot::SlackOauthUrlGenerator
  def initialize(request:, params:, consent_bypass: false)
    @account = Account.current
    @request = request
    @params = params
    @consent_bypass = consent_bypass
  end

  def call
    store_states
    "#{SERVICE_BOT_CONFIG[:slack][:oauth_url]}?scope=#{scope}&client_id=#{client_id}&state=#{state}"
  end

  private

  def store_states
    features = @params[:features].to_s.split(',').map(&:to_sym)
    BaseRedis::set_key_and_expiry(::ServiceBot::Slack::InstallationConfigs.states_key, {
      virtual_agent: features.include?(:virtual_agent),
      collaborate: features.include?(:collaborate),
      chat_ai_agent: features.include?(:chat_ai_agent),
      upgrade_available: @params[:app_upgrade].present?
    }.to_json,
    15.minutes.to_i
    )
  end

  def scope
    SERVICE_BOT_CONFIG[:slack][:"scope_v#{::ServiceBot.slack_install_version}"]
  end

  def client_id
    SERVICE_BOT_CONFIG[:slack][:client_id]
  end

  def state
    IntegrationServices::Services::Freshchannel::InstallTokenGenerator.new(params: {
      channel_type: 'slack',
      installation_url: installation_url,
      redirect_url: redirect_url,
      request_id: @request.uuid,
      domain: @account.full_domain,
      is_admin_user: consent_required?,
      create_channel: @params[:create_channel],
      workspace_id: @params[:workspace_id]
    }).call
  end

  def installation_url
    "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/oauth/install_token"
  end

  def redirect_url
    @params[:redirect_url].presence || "https://#{host}#{SERVICE_BOT_CONFIG[:slack][:redirect_url]}"
  end

  def host
    Rails.env.development? ? ngrok_host : @request.host
  end

  def consent_required?
    @consent_required ||= @consent_bypass ? false : User.current.privilege?(:admin_tasks)
  end

  # :nocov:
  def ngrok_host
    SERVICE_BOT_CONFIG[:ngrok_host] # Example: 'ee6988a97817.ngrok.io'
  end
  # :nocov:
end

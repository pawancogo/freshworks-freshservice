# frozen_string_literal: true

class IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator
  def initialize(request:, params:, consent_bypass: false)
    @account = Account.current
    @request = request
    @params = params
    @consent_bypass = consent_bypass
  end

  def call
    store_states
    uri = "#{SERVICE_BOT_CONFIG[:msteams][:oauth_url]}?client_id=#{client_id}&response_type=code&redirect_uri=#{redirect_uri}&response_mode=query&scope=#{scope}&state=#{state}"
    uri = "#{uri}&prompt=consent" if consent_required?
    uri
  end

  private

  def scope
    SERVICE_BOT_CONFIG[:msteams][:scope]
  end

  def store_states
    features = @params[:features].to_s.split(',').map(&:to_sym)
    BaseRedis::set_key_and_expiry(::ServiceBot::Msteams::InstallationConfigs.states_key, {
        virtual_agent: features.include?(:virtual_agent),
        collaborate: features.include?(:collaborate),
        chat_ai_agent: features.include?(:chat_ai_agent),
        app_upgrade: @params[:app_upgrade].present?
      }.to_json,
      15.minutes.to_i
    )
  end

  def redirect_uri
    "#{SERVICE_BOT_CONFIG[:msteams][:redirect_uri]}/#{SERVICE_BOT_CONFIG[:msteams][:app_id]}"
  end

  def client_id
    SERVICE_BOT_CONFIG[:msteams][:client_id]
  end

  def state
    IntegrationServices::Services::Freshchannel::InstallTokenGenerator.new(params: {
      channel_type: 'msteams',
      installation_url: installation_url,
      redirect_url: redirect_url,
      request_id: @request.uuid,
      domain: @account.full_domain,
      is_admin_user: consent_required?,
      workspace_id: @params[:workspace_id]
    }).call
  end

  def installation_url
    "#{SERVICE_BOT_CONFIG[:msteams][:install_token_host]}/api/v2/oauth/install_token"
  end

  def redirect_url
    return @params[:redirect_url] if !consent_required? && @params[:redirect_url].present?
    callback_handler = "#{host}#{SERVICE_BOT_CONFIG[:msteams][:redirect_url]}"
    callback_handler = "#{callback_handler}?redirect_url=#{@params[:redirect_url]}" if @params[:redirect_url]
    callback_handler
  end

  def consent_required?
    @consent_required ||= @consent_bypass ? false : User.current.privilege?(:admin_tasks)
  end

  def host
    Rails.env.development? ? "http://#{@request.host}" : "https://#{@request.host}"
  end
end

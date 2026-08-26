# frozen_string_literal: true
class Auth::WorkflowmaxAuthenticator < Auth::Authenticator
  CONFIGS_EXPIRY_TIME = 1200
  def self.title
    "workflow_max".freeze
  end
  def after_authenticate(params)
    access_token = @omniauth.credentials
    config_params = {
      'app_name' => "#{@app.name}",
      'oauth_token' => "#{access_token.token}",
      'refresh_token' => "#{access_token.refresh_token}",
      'expires_at' => "#{access_token.expires_at}",
      'tenant_id' => "#{@omniauth.extra.raw_info.tenantId}",
      'tenant_name' => "#{@omniauth.extra.raw_info.tenantName}"
    }
    set_redis_keys config_params, CONFIGS_EXPIRY_TIME
    @result.redirect_url = get_redirect_url
    @result
  end
  def register_middleware(omniauth)
    omniauth.provider(
      :workflow_max,
      Integrations::OAUTH_CONFIG_HASH["workflow_max"]["consumer_token"],
      Integrations::OAUTH_CONFIG_HASH["workflow_max"]["consumer_secret"],
      scope: 'openid email profile offline_access workflowmax'
      )
  end

  private

  def get_redirect_url
    redirect_url = ''
    redirect_url = '/a/admin/marketplace/gallery/rd' if  @origin_account.freshid_org_v2_enabled?
    @installed_app = @origin_account.installed_app_data(Integrations::Constants::APP_NAMES[:workflow_max])
    @installed_app ? "#{@portal_url}#{redirect_url}/integrations/workflow_max/edit" : "#{@portal_url}#{redirect_url}/integrations/workflow_max/new"
  end
end

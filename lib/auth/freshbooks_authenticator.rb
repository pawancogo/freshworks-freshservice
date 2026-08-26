# frozen_string_literal: true
class Auth::FreshbooksAuthenticator < Auth::Authenticator
  CONFIGS_EXPIRY_TIME = 39600

  def self.title
    'freshbooks'.freeze
  end

  def after_authenticate(params)
    config_params = {
      app_name: "#{@app.name}",
      oauth_token: "#{@omniauth.credentials.token}",
      refresh_token: "#{@omniauth.credentials.refresh_token}",
      token_renewal_date: "#{@omniauth.credentials.expires_at}",
      freshbooks_note: "Freshservice Ticket # {{ticket.id}}"
    }
    @installed_app = Account.fetch_by_id(@origin_account.id).installed_app_data(Integrations::Constants::APP_NAMES[:freshbooks])
    set_redis_keys config_params, CONFIGS_EXPIRY_TIME
    @result.redirect_url = get_redirect_url(@installed_app.nil?)
    @result
  end

  def register_middleware(omniauth)
    omniauth.provider(:freshbooks, Integrations::OAUTH_CONFIG_HASH["freshbooks"]["consumer_token"],
                      Integrations::OAUTH_CONFIG_HASH["freshbooks"]["consumer_secret"])
  end

  private

  def get_redirect_url(new_record)
    redirect_url = ''
    redirect_url = '/a/admin/marketplace/gallery/rd' if @origin_account.freshid_org_v2_enabled?
    new_record ? "#{@portal_url}#{redirect_url}/integrations/freshbooks/new" : "#{@portal_url}#{redirect_url}/integrations/freshbooks/edit"
  end
end

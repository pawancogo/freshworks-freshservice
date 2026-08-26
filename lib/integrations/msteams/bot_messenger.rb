class Integrations::Msteams::BotMessenger
  include Integrations::Constants

  def push_auth_key_to_bot(installed_app)
    auth_key_to_bot(installed_app) if msteams_v2_flag_disabled_or_freshid_v1?
  end

  def auth_key_to_bot(installed_app)
    return if installed_app.configs[:inputs]['tenant_id'].blank?
    add_msteams(installed_app)
    body_params = {
      "user_id": User.current.id,
      "auth_key": installed_app.generate_jwt_token,
      "tenant_id": installed_app.configs[:inputs]['tenant_id'],
      "domain": installed_app.account.full_domain,
      "portal_url": installed_app.account.host
    }
    HTTParty.post(
      bot_end_point('install'),
      body: body_params.to_json,
      headers: {
        'Content-Type' => 'application/json',
        'Accept' => 'application/json'
      },
      timeout: 15
    )
  end

  def remove_auth_key_from_bot(installed_app)
    begin
      # return early as remove integration and hodor bot handling not needed for new installation flow
      return if WorkspaceStrategies::Helpers::ServiceBot.fetch(:multi_msteams_tenant?)
      remove_msteams(installed_app)
      body_params = {
        "tenant_id": installed_app.configs[:inputs]['tenant_id'],
      }
      HTTParty.post(
        bot_end_point('uninstall'),
        body: body_params.to_json,
        headers: {
          'Content-Type' => 'application/json',
          'Accept' => 'application/json'
        },
        timeout: 15
      )
    rescue
      Rails.logger.error 'Failed to push auth key to bot'
    end
  end

  private

  def msteams_v2_flag_disabled_or_freshid_v1?
    account = Account.current
    (!account.ms_teams_v2? || !account.freshid_org_v2_enabled?)
  end

  def add_msteams(installed_app)
    remote_integ_map = get_remote_mapping(installed_app)
    if remote_integ_map
      installed_app.errors.add(:base, I18n.t('integrations.msteams.message.account_already_linked'))
      raise 'Microsoft Teams has already been linked with another freshservice account.'.freeze
    end
    remote_integ_map = Integrations::MsteamsRemoteId.new
    remote_integ_map.account_id = installed_app.account_id
    remote_integ_map.remote_id = installed_app.configs[:inputs]['tenant_id']
    remote_integ_map.save
  end

  def remove_msteams(installed_app)
    remote_integ_map = get_remote_mapping(installed_app)
    remote_integ_map.destroy unless remote_integ_map.nil?
  end

  def bot_end_point(action)
    msteam_keys = Integrations::OauthHelper::get_oauth_keys('msteams').symbolize_keys!
    "#{msteam_keys[:bot_url]}/fs/#{action}"
  end

  def get_remote_mapping(installed_app)
    Integrations::MsteamsRemoteId.find_by(remote_id: installed_app.configs[:inputs]['tenant_id'])
  end
end

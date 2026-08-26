# frozen_string_literal: true
module ApplicationWidgetHelper
  include Integrations::AppsUtil

  def account_configs
    {
      account_id: current_account.id,
      user_id: current_user.id,
      user_email: current_user.email
    }
  end

  def note_parser
    @json_response[:app_info][:configs]["#{@app_name}_note"] = parse_config(@item, @json_response[:app_info][:configs]["#{@app_name}_note"])
  end

  def pagerduty_config_framer
    auth_info = @installed_app.user_credentials.first.try(:auth_info)
    @json_response[:app_info][:configs].merge!({ account: auth_info[:account] }) if auth_info
  end

  def logmein_hash_framer(current_user = api_current_user)
    cache = get_cached_values(@item.id) || {}
    auth_info = @installed_app.user_credentials.find_by(user_id: current_user.id).try(:auth_info)
    logmein_hash = {
      secret: get_secret,
      pincode: cache['pincode'],
      pinTime: cache['pintime'],
      ssoId: current_user.email,
      authcode: auth_info.try(:[], 'authcode')
    }
    @json_response[:app_info][:configs].merge!(logmein_hash)
  end

  private

  def parse_config(item, string_to_parse)
    root_key = (@app_name == 'jira') ? 'item' : 'ticket'
    Liquid::Template.parse(string_to_parse).render(root_key => item)
  end
end

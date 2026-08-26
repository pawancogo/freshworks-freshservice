# frozen_string_literal: true
module Freshid::MobileControllerMethods
  def freshid_v2_mobile_authorize_url(account = Account.current, portal = nil, options = {})
    flag_value = Freshid::ControllerMethods::AUTH_CALLBACK_HASH[:mobile_login_flow] + Freshid::ControllerMethods::AUTH_CALLBACK_HASH[:authorize_flow]
    redirect_url = freshid_authorize_callback_url(host: account.full_domain, params: {fl: flag_value, hd: portal.host}, protocol: ((Rails.env.development? || Rails.env.test?) ? 'http' : 'https'))
    return Freshid::V2::UrlGenerator.freshid_authorize(redirect_url, nil, false, current_account.freshid_account_id, portal&.slug)
  end

  def freshid_v2_default_sso_mobile_authorize_url(account = Account.current, portal = nil)
    flag_value = Freshid::ControllerMethods::AUTH_CALLBACK_HASH[:mobile_login_flow] + Freshid::ControllerMethods::AUTH_CALLBACK_HASH[:authorize_flow]
    redirect_url = freshid_authorize_callback_url(host: account.full_domain, params: {fl: flag_value, hd: portal.host}, protocol: ((Rails.env.development? || Rails.env.test?) ? 'http' : 'https'))
    query_params = {
        client_id:    FRESHID_V2_CLIENT_ID,
        redirect_uri: redirect_url,
        account_id: current_account.freshid_account_id,
        response_type: Freshid::V2::Constants::CODE_RESPONSE_TYPE
    }
    default_sso_url = URI.parse(current_portal.default_sso_url)
    uri = URI::HTTPS.build(host: default_sso_url.host, path: default_sso_url.path, query: URI.encode_www_form(query_params))
    uri.to_s
  end

  def freshid_v2_mobile_login_url(options = {})
    account = Account.current
    options[:set_response_type] = true
    options[:show_login] = false
    options[:fid_account_id] = account.freshid_account_id
    redirect_url = generate_authorize_callback_url([Freshid::ControllerMethods::AUTH_CALLBACK_HASH[:mobile_login_flow]])
    return freshid_v2_default_sso_mobile_authorize_url(account, current_portal) if account.freshid_org_v2_enabled? && current_portal.default_sso_url.present?
    return Freshid::V2::UrlGenerator.login_url(redirect_url, options) if current_portal&.entrypoint_id.blank?
    redirect_url = "#{redirect_url}?mobile_login=#{options[:mobile_login]}&scheme=#{options[:scheme]}" if options[:mobile_login]
    current_portal.build_entrypoint_url(redirect_url, options)
  end

  def redirect_to_mobile_success(user)
    query_params = { login: 'success', token: user.mobile_auth_token, email: user.email,
                     is_agent: user.agent?, requester_name: user.name, account_id: Account.current.id,
                     user_id: user.id }
    user_zone = TimeZone.find_time_zone
    query_params['isOccasionalAgent'], query_params['isDaypassConsumed'] = user.occasional_agent?, Time.use_zone(user_zone) { !!user.day_pass_granted_on }
    redirect_to Freshid::V2::UrlGenerator.mobile_login_url(Account.current.full_domain, query_params)
  end

  def redirect_to_mobile_failure
    redirect_to Freshid::V2::UrlGenerator.mobile_login_url(Account.current.full_domain, { login: 'failed' })
  end

  def freshid_v2_mobile_logout_url(account = Account.current)
    Freshid::V2::UrlGenerator.freshid_logout(freshid_logout_url(host: account.full_domain, redirect_uri: Freshid::V2::UrlGenerator.mobile_logout_url(account.full_domain, { logout: 'success' })), current_portal.get_cname_logout_hd, current_portal.check_post_logout_redirect_flag)
  end
end

module Freshid::ControllerMethods
  include Freshid::Authorization
  include Freshid::MobileControllerMethods

  AUTH_CALLBACK_HASH = { authorize_flow: 1, mobile_login_flow: 2, freshid_v2_login: 4 }.freeze
  SSO_AUTH_MODES = %w[SAML OAUTH OIDC].freeze
  def authenticate_with_freshid(sso = true, access_param = false)
    session[:flash_message] = flash[:notice]
    session[:freshid_auth_failure_return_to] = "#{request.original_fullpath}#{request.original_fullpath.include?('?') ? '&' : '?'}fl=#{AUTH_CALLBACK_HASH[:authorize_flow]}"
    redirect_uri = generate_authorize_callback_url([AUTH_CALLBACK_HASH[:authorize_flow]])
    redirect_to freshid_authorize(redirect_uri, freshid_logout_url, current_account.full_domain) and return unless freshid_org_v2_enabled?
    options = build_options_for_freshid_authorize(sso, access_param)
    if (target_portal = get_target_portal)
      options[:target_portal] = target_portal
    end
    session[:initiate_login] = true if sso
    sso = false if current_portal&.default_sso_url.present?
    redirect_to Freshid::V2::UrlGenerator.freshid_authorize(redirect_uri, options[:account_url], sso, options[:fid_account_id], current_portal&.slug, options) and return
  end

  def redirect_to_freshid_login(options = {})
    if freshid_enabled?
      redirect_to Freshid::Config.login_url(generate_authorize_callback_url, freshid_logout_url, options)
    elsif freshid_org_v2_enabled?
      options[:fid_account_id] = current_account.freshid_account_id
      options[:show_login] = true unless options[:show_login].present?
      if (target_portal = get_target_portal)
        options[:target_portal] = target_portal
      end
      if options[:skip_sso_redirection].blank? && current_portal&.default_sso_url.present?
        redirect_to generate_default_sso_url
      elsif current_portal.preferences.dig(:freshid_portal, :entrypoint, :id).blank?
        redirect_to Freshid::V2::UrlGenerator.login_url(generate_authorize_callback_url, options)
      else
        redirect_uri = generate_authorize_callback_url
        redirect_uri = "#{redirect_uri}?mobile_login=#{options[:mobile_login]}" if options[:mobile_login]
        redirect_to current_portal.build_entrypoint_url(redirect_uri, options)
      end
    end
  end

  def generate_default_sso_url
    redirect_uri = generate_authorize_callback_url
    query_params = {
        client_id:    FRESHID_V2_CLIENT_ID,
        redirect_uri: redirect_uri,
        account_id: current_account.freshid_account_id
    }
    if (target_portal = get_target_portal)
      query_params[:target_portal] = target_portal
    end
    default_sso_url = URI.parse(current_portal.default_sso_url)
    uri = URI::HTTPS.build(host: default_sso_url.host, path: default_sso_url.path, query: URI.encode_www_form(query_params))
    uri.to_s
  end

  def generate_authorize_callback_url(flags = nil, flag_from_url = nil, hd_param = request.host)
    if freshid_org_v2_enabled?
      protocol = ((Rails.env.development? || Rails.env.test?) ? 'http' : 'https')
      return freshid_authorize_callback_url(host: account.full_domain, params: {fl: flag_from_url, hd: hd_param}, protocol: protocol) if flag_from_url
      return freshid_authorize_callback_url(host: account.full_domain, params: {hd: hd_param}, protocol: protocol) if flags.blank?
      return freshid_authorize_callback_url(host: account.full_domain, params: {fl: (flags.sum | AUTH_CALLBACK_HASH[:freshid_v2_login]), hd: hd_param}, protocol: protocol)
    else
      return freshid_authorize_callback_url(params: {fl: flag_from_url}) if flag_from_url
      return (flags.blank? ? freshid_authorize_callback_url : freshid_authorize_callback_url(params: {fl: flags.sum}))
    end
  end

  def auth_flag_set?(flag_value_from_url, flag_name = '')
    AUTH_CALLBACK_HASH[flag_name.to_sym] == (AUTH_CALLBACK_HASH[flag_name.to_sym] & flag_value_from_url.to_i)
  end

  def find_freshid_user(user_email)
      current_account.freshid_org_v2_enabled? ? current_account.users.find_by(email: user_email) :
                                                current_account.technicians.find_by(email: user_email)
  end

  def freshid_integration_enabled_and_not_logged_in?
    !logged_in? && freshid_integration_enabled? && !auth_flag_set?(params[:fl], :authorize_flow) && !params[:view_portal_logout].present?
  end

  def freshid_agent?(email, account = nil)
    account ||= current_account
    email.present? && account.freshid_enabled? && account.technicians.find_by(email: email)
  end

  def freshid_integration_enabled?
    current_account.freshid_integration_enabled?
  end

  def freshid_enabled?
    current_account.freshid_enabled?
  end

  def freshid_org_v2_enabled?
    current_account.freshid_org_v2_enabled?
  end

  def update_show_omnibar_flag(user)
    return unless current_portal
    Freshid::V2::Models::User.new(id: user.freshid_uuid).update({}, current_account.organisation_domain, false, {account_identifier: current_account.freshid_account_id.to_s, show_in_omnibar: current_portal.main_portal})
  end

  def fetch_authconfig_from_org(portal)
    sso_configured = false
    entrypoint_id = portal&.entrypoint_id
    begin
      response = get_authentications_from_org(entrypoint_id)
      response.parsed_response['modules'].each do |authentication|
        if SSO_AUTH_MODES.include?(authentication['type']) && authentication['enabled']
          sso_configured = true
          next
        end
      end
    rescue => e
      Rails.logger.info "Error while fetch auth config - #{e.message}"
    end
    authconfig = {
      sso_configured: sso_configured,
      auth_details: response&.parsed_response,
      default_auth: entrypoint_id.blank?
    }
    if entrypoint_id
      authconfig.merge!({
        entrypoint_details: {
          id: entrypoint_id,
          name: portal&.entrypoint_name
        }
      })
    end
    authconfig
  end

  def freshid_v2_sso_migration?
    current_account.freshid_v2_sso_migration?
  end

  def login_with_alias?
    current_account.login_with_alias?
  end

  def logged_in_via_sso?(user_access_token)
    jwt_data = JWT.decode(user_access_token, "", false).first
    response = get_authentications_from_org(jwt_data['entrypoint_id'])
    return false if response.blank?
    response.parsed_response['modules'].each do |authentication|
      return true if jwt_data['module_id'].eql?(authentication['id']) && SSO_AUTH_MODES.include?(authentication['type']) && authentication['enabled']
    end
    false
  end

  def get_authentications_from_org(entrypoint_id = nil)
    org_domain = Account.current.organisation_domain
    return if org_domain.nil?
    credentials = Freshid::V2::Auth.refresh_client_access_token(org_domain).try(:credentials)
    token = credentials.access_token
    query_params = entrypoint_id ? {entrypoint_id: entrypoint_id.to_s} : {}
    HTTParty.get("https://#{org_domain}/api/v2/authentications", headers: { 'Authorization' => "Bearer #{token}" }, query: query_params)
  end

  def fetch_user_by_code_sso_migration(org_domain, code, redirect_uri)
    auth_response = Freshid::V2::Auth.get_user_token_from_auth_code(org_domain, code, redirect_uri)
    credentials = auth_response.credentials
    client_credentials = Freshid::V2::Auth.refresh_client_access_token(org_domain).try(:credentials)
    client_access_token = client_credentials.access_token
    api_response = HTTParty.get("https://#{org_domain}/api/v2/users/#{credentials.id}", headers: {'Authorization' => "Bearer #{client_access_token}"})
    user_email = api_response.parsed_response['user']['email']
    user = current_account.all_users.find_by(email: user_email)
    {
      user: user,
      access_token: credentials.access_token,
      refresh_token: credentials.refresh_token,
      access_token_expires_in: credentials.expires_in
    }
  end

  def get_slug_from_entry_point(entry_point_url)
    org_slug = ''
    if !entry_point_url.nil?
      array = entry_point_url.split("/")
      org_slug = array.last
    end
    return org_slug
  end

  def build_options_for_freshid_authorize(sso, access_param)
    options = { account_url: current_account.full_domain, show_login: sso, fid_account_id: current_account.freshid_account_id }
    if access_param
      options[:step_up_auth_type] = Freshid::V2::Constants::STEP_UP_AUTH_TYPE
      options[:more_sso_configured] = current_portal&.preferences&.fetch(:more_sso_configured, false)
    end
    options
  end

  def set_heimdall_cookie
    cookies[:heimdall] = true
  end

  def set_portal_authorization_cookie
    if ::Account.current.multiple_portals_itsm_enabled? && ::Portal.secondary_portal_exists?
      cookies[:portal_authorization] = true
    else
      cookies[:portal_authorization] = false if cookies[:portal_authorization].present?
    end
  end

  def get_target_portal
    account = respond_to?(:current_account, true) ? current_account : Account.current
    if account && BaseRedis.key_exists?(Redis::RedisKeys.key(:er_signup_complete_suppress_target_portal, account.id))
      return nil
    end
    WorkspaceStrategies::Helpers::Portal.fetch('target_portal', current_portal)
  end
end

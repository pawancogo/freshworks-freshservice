module GoogleOauth
  include Redis::OthersRedis

	def create_user(account, name, email)
    if msp_enabled?
      portal_host_url = Rails.env.development? ? requested_portal_url.split(':').first : requested_portal_url
      portal = Portal.find_by(portal_url: portal_host_url)
    end
    user = account.users.new(name: name, email: email, language: (portal ? portal.language : account.language))
    user.active = true
    user.save
    user
  end

  def create_auth(user, uid, account_id)
    if user.authorizations.where(provider: 'oauth').blank?
      auth_user = user.authorizations.new(provider: 'oauth', uid: uid)
      auth_user.account_id = account_id
      auth_user.save
    end
  end

  def set_redis_and_redirect(request_domain, email, domain_account, uid,type)
    set_redis_key_for_sso(request_domain, email, uid)
    redirect_url = construct_redirect_url(domain_account, request_domain, type, uid)
    Rails.logger.info "GoogleOauth redirect_url #{redirect_url}"
    redirect_to redirect_url
  end

  def set_redis_key_for_sso(domain, email, uid)
    redis_oauth_key = Redis::RedisKeys::GOOGLE_OAUTH_SSO % { :domain => domain , :uid => uid}
    set_others_redis_key(redis_oauth_key, email, 300) # key expires in 5*60 seconds (5 mins)
  end

  def construct_redirect_url(account, domain, type, uid)
    protocol = account.ssl_enabled? ? "https" : "http"
    if type == "openid"
      url = "https://www.google.com/accounts/o8/site-xrds?hd="+domain
      redirect_url = protocol+"://" + account.host + "/auth/open_id?openid_url="+url
    elsif type == "oauth"
      redirect_url = portal_login_from_domain(account, domain, protocol, uid)
    elsif type == "import"
      redirect_url = "#{protocol}://#{account.host}/import/google"
    end
    redirect_url
  end

  def portal_login_from_domain(account, domain, protocol, uid)
    if params[:state].present?
      redirect_url = protocol+"://"+requested_portal_url + "/sso/google_login?domain="+ domain + "&uid="+uid
      redirect_url = redirect_url + "&portal_url=" + requested_portal_url
    else
      redirect_url = protocol+"://"+account.host + "/sso/google_login?domain="+ domain + "&uid="+uid
    end
  end

  # be careful to not override constant set in accounts_controller
  # as the controllers this module is included in, extends accounts_controller

end
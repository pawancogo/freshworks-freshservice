module ControllerTestHelper

  def log_in(user)
    session = UserSession.create!(user) if user.present?
  end

  def login_admin()
    @agent = get_admin
    log_in(@agent)
  end

  def set_request_params
    @request.host = @account.full_domain
    @request.env['HTTP_REFERER'] = '/sessions/new'
    @request.user_agent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_7_5) AppleWebKit/537.36\
                                  (KHTML, like Gecko) Chrome/32.0.1700.107 Safari/537.36"
    @request.env['CONTENT_TYPE'] = 'application/json'
  end

  def set_request_auth_headers(user = nil)
    auth = ActionController::HttpAuthentication::Basic.encode_credentials((user || @agent).single_access_token, 'X')
    @request.env['HTTP_AUTHORIZATION'] = auth
  end

  def login_as(user)
    session = UserSession.create!(user) if user.present?
    session.save
    set_request_auth_headers user
  end
  
end

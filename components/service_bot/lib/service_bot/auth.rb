# frozen_string_literal: true

module ServiceBot::Auth
  def auth_check
    case auth_scheme
    when 'basic'
      basic_auth
    when 'token'
      jwt_auth
    else
      render_error_and_return(:unauthorized_error, 401)
    end
  end

  def auth_scheme
    @_auth_scheme ||= request.headers['Authorization'].split(' ')[0].downcase
  end

  def basic_auth
    authenticate_or_request_with_http_basic do |username, password|
      password_hash = Digest::SHA2.hexdigest(password) if password
      username == AppConfig[:freshchannel][:username] && password_hash == Digest::SHA2.hexdigest(AppConfig[:freshchannel][:password])
    end
  end

  # JWT
  def jwt_auth
    render_error_and_return(:unauthorized_error, 401) unless jwt_valid?
  end

  def jwt_valid?
    AuthHelper.validate_service_token(jwt_token)
  rescue
    false
  end

  def jwt_token
    AuthHelper.check_jwt_format(request.headers['Authorization'])
  end
  # JWT
end

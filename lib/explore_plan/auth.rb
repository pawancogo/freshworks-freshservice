# frozen_string_literal: true

module ExplorePlan::Auth
  private

  def valid_auth
    valid_auth_scheme? && valid_token? && valid_expiry?
  end

  def valid_auth_scheme?
    auth_header.split(' ')[0].casecmp('token').zero?
  end

  def valid_expiry?
    decoded_token[0]['exp'].to_i.between?(Time.current.to_i, 2.hours.from_now.to_i)
  end

  def valid_token?
    decoded_token
  rescue JWT::VerificationError, JWT::ExpiredSignature
    false
  end

  def decoded_token
    @_decoded_token ||= JWT.decode(token, EXPLORE_PLAN_CONFIG[:secret])
  end

  def token
    auth_header.split(' ')[1]
  end

  def auth_header
    @_auth_header ||= request.headers['Authorization']
  end
end

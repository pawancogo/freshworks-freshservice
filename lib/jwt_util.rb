module JwtUtil
  def decode_jwt_token(token, secret = Helpdesk::SECRET_2)
    begin
      JWT.decode(token, secret)
    rescue JWT::VerificationError
      jwt_hash = JWT.decode(token, Helpdesk::OLD_SECRET_2)
      Rails.logger.info("[OLD_SECRET_USED] Old Secret used for JWT decode in JwtUtil")
      jwt_hash
    rescue
      false
    end
  end

  def generate_jwt_token(payload)
    JWT.encode(payload, Helpdesk::SECRET_2)
  end
end
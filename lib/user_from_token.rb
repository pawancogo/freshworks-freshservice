# frozen_string_literal: true
module UserFromToken
  include JwtUtil
  def set_user_from_token(token)
    return if Account.current.nil?

    return @current_user if defined?(@current_user)

    begin
      payload = decode_jwt_token(token)
      return unless payload

      payload_hash = payload.first.symbolize_keys
      if Account.current.id == payload_hash[:account_id] && payload_hash[:user_id].present?
        user_id = payload_hash[:user_id].to_i
        user = Account.current.all_users_including_guest.find_by(id: user_id)
        @current_user = user.make_current if user && !user.deleted && !user.blocked
      end
      @current_user
    rescue JWT::DecodeError => e
      Rails.logger.error("JWT Decode Error: #{e.message}")
      nil
    end
  end
end

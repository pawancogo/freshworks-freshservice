# frozen_string_literal: true
module FreshopsAdminMethods
  def self.included(base)
    base.safe_send :before_action, :load_cookie_data
  end

  protected

  def load_cookie_data
    @admin_user_data = decrypt_cookie_data
  end

  def decrypt_cookie_data
    payload = cookies['freshops_session']
    return nil if payload.nil?
    allow_iframe_requests
    begin
      HashWithIndifferentAccess.new(Fdadmin::Authenticator.decode_jwt_token(payload))
    rescue
      return nil
    end
  end
end

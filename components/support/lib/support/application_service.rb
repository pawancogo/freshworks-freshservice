# frozen_string_literal: true

class Support::ApplicationService
  def self.call(...)
    new(...).call
  end

  def current_account
    @current_account ||= Account.current
  end

  def current_user
    @current_user ||= User.current
  end

  def current_portal
    @current_portal ||= Portal.current || current_account.main_portal_from_cache
  end
end

# frozen_string_literal: true
class ApplicationService
  def self.call(...)
    new(...).call
  end

  private

  def current_account
    Account.current
  end

  def current_user
    User.current
  end

  def private_api?
    Current.private_api?
  end

  def channel_api?
    Current.channel_api?
  end
end

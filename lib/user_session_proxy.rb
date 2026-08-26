# frozen_string_literal: true

class UserSessionProxy
  def initialize(account)
    @account = account
  end

  # authenticates_many is deprecated, so we need to use with_scope to scope the UserSession to the account's users
  [:create, :create!, :find, :new].each do |method|
    define_method(method) do |*args|
      UserSession.with_scope(find_options: account.users) { UserSession.send(method, *args) }
    end
  end

  alias_method :build, :new

  private

  attr_reader :account
end

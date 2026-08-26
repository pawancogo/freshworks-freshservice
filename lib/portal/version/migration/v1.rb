# frozen_string_literal: true

class Portal::Version::Migration::V1
  def initialize(portal:)
    @portal = portal
    @account = Account.current
    @current_user = User.current
  end

  def call
    @portal.versions.new(content: {}).draft!
  end
end

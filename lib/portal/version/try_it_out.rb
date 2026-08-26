# frozen_string_literal: true

class Portal::Version::TryItOut
  def initialize(portal:)
    @portal = portal
    @account = Account.current
    @current_user = User.current
  end

  def call
    return if invalid?
    migrate
    @portal.try_it_out!
  end

  private

  def invalid?
    @portal.allow_portal_designer?
  end

  def migrate
    return if @account.portal_versions.new(portal: @portal).draft_exists?
    Portal::Version::Migration.new(portal: @portal).call
  end
end

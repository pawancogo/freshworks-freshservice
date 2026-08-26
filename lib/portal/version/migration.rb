# frozen_string_literal: true

class Portal::Version::Migration
  MIGRATION_HANDLERS = {
    v1: Portal::Version::Migration::V1,
    v2: Portal::Version::Migration::V2
  }
  def initialize(portal:)
    @portal = portal
    @account = Account.current
    @current_user = User.current
  end

  def call
    MIGRATION_HANDLERS[account_type].new(portal: @portal).call
  end

  private

  def account_type
    v1? ? :v1 : :v2
  end

  def v1?
    !@account.support_v2?
  end
end

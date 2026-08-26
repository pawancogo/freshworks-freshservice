# frozen_string_literal: true
# rubocop:disable all
class MigrationService::Steps::Base
  def initialize(account)
    @account = account
    reload_account
  end

  def perform
    raise NotImplementedError
  end

  def verify
    true
  end

  def reconcile
  end

  def reload_account
    Account.fetch_by_id(@account.id).make_current
    @account = Account.current
  end
end
# rubocop:enable all

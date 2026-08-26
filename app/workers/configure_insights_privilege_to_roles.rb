# frozen_string_literal: true
class ConfigureInsightsPrivilegeToRoles < BaseWorker
  sidekiq_options queue: :role_update, retry: 1

  def perform(args = {})
    InsightsPrivilegeMigration.new.call
  end
end

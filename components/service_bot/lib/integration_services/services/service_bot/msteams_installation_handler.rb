# frozen_string_literal: true

class IntegrationServices::Services::ServiceBot::MsteamsInstallationHandler

  def initialize(installed_application:)
    @installed_application = installed_application
    @account = Account.current
  end

  def call
    update_configs
    msteams_registration.call
  end

  def error_message
    msteams_registration.error_messages
  end

  private

  def msteams_registration
    @_msteams_registration ||= ::ServiceBot::MsteamsAppRegistration.new(installed_app: @installed_application)
  end

  def update_configs
    inject_version
    @installed_application.configs[:inputs]["ml_suggestions"] = true
    @installed_application.save
  end

  def inject_version
    return unless msteams_v2_enabled?
    @installed_application.configs[:inputs]['version'] = ::ServiceBot.ms_teams_install_version
  end

  def msteams_v2_enabled?
    @account.freshid_org_v2_enabled? && @account.ms_teams_v2?
  end
end

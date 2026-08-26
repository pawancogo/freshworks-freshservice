# frozen_string_literal: true
module Integration::ConfigHelper
  def freshchat_linked?
    freshchat_account.present?
  end

  def freshchat_configs
    installed_application = freshchat_account
    installed_application.configs.with_indifferent_access[:inputs]
  end

  def freshchat_account
    return nil if EnvHelper.freshchat_integration_disabled?

    app = Integrations::Application.find_by(name: 'freshchat')
    Integrations::InstalledApplication.where(application_id: app.id, account_id: Account.current.id).first
  end

  def freshdesk_linked?
    freshdesk_account.present?
  end

  def freshdesk_account
    @fd_account ||= Account.current.installed_app_data(Integrations::Constants::HIDDEN_APPS[:freshdesk])
  end
end

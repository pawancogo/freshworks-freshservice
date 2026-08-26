# frozen_string_literal: true
class Integrations::SaasDiscoveryCallbackUtil
  def clear_cloud_service_accounts(installed_app)
    begin
      account = installed_app.account
      application = installed_app.application
      assoc_name = "#{application.name}_accounts"
      account.safe_send(assoc_name).all.destroy_all
    rescue => e
      Rails.logger.info "Failed to destroy #{assoc_name} : #{e.message}"
    end
  end
  alias_method :clear_okta_accounts, :clear_cloud_service_accounts
  alias_method :clear_azure_ad_accounts, :clear_cloud_service_accounts
  alias_method :clear_gsuite_accounts, :clear_cloud_service_accounts
end

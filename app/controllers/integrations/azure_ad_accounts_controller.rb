# frozen_string_literal: true
class Integrations::AzureAdAccountsController < Integrations::CloudServiceAccountsController
  private

  def app_name
    @app_name ||= Integrations::Constants::APP_NAMES[:azure_ad]
  end
end

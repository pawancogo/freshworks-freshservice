# frozen_string_literal: true
class Integrations::AzureAdAccount < Integrations::CloudService
  include Integrations::SaasDiscoveryModelMethods

  AZURE_AD_FIELDS = [:client_id, :secret_key, :active_directory_domain].freeze

  validates_presence_of *AZURE_AD_FIELDS

  default_scope { where(service_type: Integrations::CloudService::SERVICE_TYPE[:azure_ad]) }


  AZURE_AD_FIELDS.each do |azure_field|
    define_method(azure_field) do
      options[azure_field]
    end

    define_method("#{azure_field}=") do |azure_field_value|
      options[azure_field] = RailsFullSanitizer.sanitize(azure_field_value) # This can't be defined in xss_sanitize since we have overridden writer method here.
    end
  end

  private

  def app_context
    {
      action: app_action,
      account_id: account.id,
      app_id: id,
      app_name: type,
      fs_domain: account.full_domain,
      app_details: {
        name: name,
        active_directory_domain: active_directory_domain,
        client_id: client_id,
        key: secret_key
      }
    }
  end
end

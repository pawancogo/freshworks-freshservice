# frozen_string_literal: true
class Integrations::OktaAccount < Integrations::CloudService
  include Integrations::SaasDiscoveryModelMethods

  OKTA_FIELDS = [:org_url, :api_token].freeze

  validates_presence_of *OKTA_FIELDS

  default_scope { where(service_type: Integrations::CloudService::SERVICE_TYPE[:okta]) }


  OKTA_FIELDS.each do |okta_field|
    define_method(okta_field) do
      options[okta_field]
    end

    define_method("#{okta_field}=") do |okta_field_value|
      options[okta_field] = RailsFullSanitizer.sanitize(okta_field_value) # This can't be defined in xss_sanitize since we have overridden writer method here.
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
        organization_url: org_url,
        api_token: api_token
      }
    }
  end
end

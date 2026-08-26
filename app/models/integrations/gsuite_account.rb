# frozen_string_literal: true
class Integrations::GsuiteAccount < Integrations::CloudService
  include Integrations::SaasDiscoveryModelMethods

  GSUITE_FIELDS = [:private_key_identifier, :private_key, :client_email, :domain, :subject].freeze

  validates_presence_of *GSUITE_FIELDS

  default_scope { where(service_type: Integrations::CloudService::SERVICE_TYPE[:gsuite]) }


  GSUITE_FIELDS.each do |gsuite_field|
    define_method(gsuite_field) do
      options[gsuite_field]
    end

    define_method("#{gsuite_field}=") do |gsuite_field_value|
      options[gsuite_field] = RailsFullSanitizer.sanitize(gsuite_field_value) # This can't be defined in xss_sanitize since we have overridden writer method here.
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
        private_key_id: private_key_identifier,
        private_key: private_key,
        client_email: client_email,
        domain: domain,
        subject: subject
      }
    }
  end
end

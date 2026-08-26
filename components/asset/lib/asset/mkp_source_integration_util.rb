# frozen_string_literal: true
module Asset
  module MkpSourceIntegrationUtil
    include Itil::ServiceAuth
    include Marketplace::ApiHelper

    private

    def mkp_source_integration?
      return false if required_header.blank?
      app_name = validate_service_token
      mkp_authors = Cmdb::CmdbHelper::MKP_APP_AUTHORS
      if mkp_authors.value?(app_name)
        mkp_app_installed?(Cmdb::CmdbHelper::MKP_APP_DISPLAY_NAMES[mkp_authors.key(app_name)])
      else
        false
      end
    end

    def mkp_app_installed?(author)
      installed_apps = installed_mkp_apps(:integrations_list)
      installed_apps[:installed_mkp_apps]&.any? { |app| app[:extension_details]['display_name'] == author }
    end

    def mkp_app_name
      header_payload["iss"].downcase
    end

    def validate_service_token
      service_secret = User.current.single_access_token if Cmdb::CmdbHelper::MKP_APP_AUTHORS.value?(mkp_app_name) && header_payload["exp"].present?
      (service_secret.present? && JWT.decode(required_header, service_secret)) ? mkp_app_name : false
      rescue => e
        NewRelic::Agent.notice_error(e, { account_id: Account.current.id, message: "Error while authenticating #{mkp_app_name} token - #{e.message}"})
        Rails.logger.error("Error while authenticating #{mkp_app_name} token - #{e.message}")
        false
    end

    def header_payload
      RequestStore.store[:decoded_mkp_payload] ||= JSON.parse(jwt_decode64(required_header.split('.')[1]))
    end

    def required_header
      request.headers['FS-INTEGRATION-NAME']
    end
  end
end

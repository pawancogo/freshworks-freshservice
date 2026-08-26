# frozen_string_literal: true
module DocumentGenerator
  module EsignatureAnalyticsConcern
    include Portal::PortalUrl

    private

    def get_payload(user, identifier, options = {}, build_filters_map)
      epoch_now = Time.now.to_i
      filter_hash = {
        "resource": 'eSignature Usage',
        "requestResource": 'eSignature Usage',
        "filtersMap": build_filters_map,
        "equation": '(1A2)'
      }

      payload = {
        'firstName' => user.first_name,
        'lastName' => user.last_name,
        'email' => user.email,
        'timezone' => ActiveSupport::TimeZone::MAPPING[user.time_zone],
        'tenantId' => user.account_id,
        'userId' => user.id,
        'portalUrl' => fetch_portal_full_url(WorkspaceStrategies::Helpers::Portal.fetch('default_portal')),
        'sessionExpiration' => epoch_now + 10.hours, # CG session expiration
        'iat' => epoch_now, # issued at
        'exp ' => epoch_now + 1.minute, # token expires at
        "resourceIdentifier": identifier,
        "nestedFilter": filter_hash.to_json,
        "chartConfig": chart_config(options[:view_type]).to_json,
        "language": user.language
      }
      payload
    end

    # Returns payload for chart config for accessibility
    def chart_config(view_type)
      config = { showLegendTicks: true }
      config.merge!({ chartType: 'bar' })
      config
    end
  end
end

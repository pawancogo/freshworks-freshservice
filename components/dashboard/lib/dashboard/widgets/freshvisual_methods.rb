# frozen_string_literal: true

module Dashboard::Widgets
  module FreshvisualMethods
    include Portal::PortalUrl

    FRESHVISUAL_TABLE_VIEW = 'table'

    private

    def get_payload(user, identifier, group_or_agent, duration, widget_type, options = {})
      # if group_or_agent is -1 then agent view and if not it's a group view
      if group_or_agent.eql?('-1') # Agent
        agr_arr = ['Resolved Date', 'Agent', 'Emails', user.email]
      else
        # Group
        agr_arr = ['Resolved Date', 'Agent Group', 'Name', group_or_agent]
      end
      agr_arr[0] = 'Created Date' if widget_type.eql?('avg_first_response')
      epoch_now = Time.now.to_i

      filter_hash = {
        "resource": 'Tickets',
        "requestResource": 'Freshservice Dashboard',
        "filtersMap": build_filters_map(agr_arr, duration),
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
        'exp ' => epoch_now + 1.minutes, # token expires at
        "resourceIdentifier": identifier,
        "nestedFilter": filter_hash.to_json,
        "chartConfig": chart_config(options[:view_type]).to_json,
        "language": user.language
      }
      payload
    end

    def build_filters_map(agr_arr, duration)
      {
        "1": {
          "attribute": {
            "label": agr_arr[0]
          },
          "operator": 'IN_THE_LAST',
          "filterValue": {
            "type": 'TIMEDURATION',
            "value": duration,
            "unit": 'DAYS'
          }
        },
        "2": {
          "association": {
            "label": agr_arr[1]
          },
          "attribute": {
            "label": agr_arr[2]
          },
          "operator": 'IS',
          "filterValue": {
            "type": 'SINGLE',
            "value": agr_arr[3]
          }
        }
      }
    end

    # Returns payload for chart config for accessibility
    def chart_config(view_type)
      config = { showLegendTicks: true }
      config.merge!({ chartType: 'sheet_table' }) if FRESHVISUAL_TABLE_VIEW.eql?(view_type)
      config
    end
  end
end

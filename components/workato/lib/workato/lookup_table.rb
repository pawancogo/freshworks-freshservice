# frozen_string_literal: true

module Workato
  module LookupTable
    def fetch_alerts_from_lookup(options = {})
      http_parameter = construct_params_for_http(:fetch_lookup_table_row, { id: @current_tenant_id, lookup_id: @alert_lookup_table_id, app: options[:app]})
      alerts = process_request(http_parameter)
      alerts
    end

    def setup_alerts_in_lookup(users_info, options = {})
      http_parameter = construct_params_for_http(:fetch_lookup_table_row, { id: @current_tenant_id, lookup_id: @alert_lookup_table_id, app: options[:app]})
      lookup_data = process_request(http_parameter)
      users_info = process_users_info(users_info, lookup_data[:result].present?, options)
      http_parameter = lookup_data[:result].present? ? construct_params_for_http(:update_lookup_table_row, { id: @external_id, lookup_id: @alert_lookup_table_id, row_id: lookup_data[:result].first[:id], body: users_info }) : construct_params_for_http(:create_lookup_table_row, { id: @current_tenant_id, lookup_id: @alert_lookup_table_id, body: users_info})
      process_request(http_parameter)
    end

    def process_users_info(users_info, lookup_entry, options)
      users_info = { data: {
        AgentIDs: users_info['users'].join(','),
        AlertEnabled: users_info['pref'],
        AccountID: @external_id
      }}
      users_info[:data][:App] = options[:app] unless lookup_entry
      users_info
    end

    def fetch_alert_lookup_table_id
      http_parameter = construct_params_for_http(:fetch_lookup_tables, { id: @current_tenant_id})
      res_data = process_request(http_parameter)
      res_data[:result].each do |lookup|
        return lookup[:id] if lookup[:name] == Workato::Constants::LOOKUP_TABLES[:tenant_alert]
      end
    end
  end
end

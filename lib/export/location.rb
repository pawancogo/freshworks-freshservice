# frozen_string_literal: true

require 'csv'
module Export
  class Location
    include ExportCsvUtil
    include Export::Util

    def initialize(params, type)
      @csv_hash = params[:csv_hash]&.transform_values { |v| strip_formula_injection(v) } || {}
      @data_hash = params[:data_hash]
      @type = type
      @portal_url = params[:portal_url]
    end

    def export_data
      csv_string = ""
      csv_string = build_csv_string if @csv_hash.present?

      check_and_create_export(@type)
      build_file(csv_string, @type)

      DataExportMailer.location_export({
                                         user:   User.current,
                                         domain: @portal_url,
                                         url:    hash_url(@portal_url),
                                         type:   @type
                                       }).deliver_custom
    rescue => e
      NewRelic::Agent.notice_error(e)
      @data_export.failure!(e.message + "\n" + e.backtrace.join("\n"))
    end

    private

    def build_csv_string
      csv_headers = @csv_hash.keys
      csv_string = CSVBridge.generate do |csv|
        record_headers = csv_headers.collect { |header| header.ends_with?("_#{Account.current.id}") ? unescape_html(@csv_hash[header]) : @csv_hash[header] }
        csv << csv_headers
        map_csv(csv, record_headers)
      end
      csv_string
    end

    def map_csv(csv, record_headers)
      fetch_locations.find_each do |record|
        csv_data = process_record(record, record_headers)
        csv << csv_data if csv_data.any?
      end
    end

    def process_record(record, record_headers)
      record_headers.map do |val|
        if val == 'is_primary'
          data = primary_location?(record.workspace_id, record.id).to_s
        else
          data = record.read_attribute(val).to_s
        end
        escape_html(strip_formula_injection(data))
      end
    end

    def fetch_locations
      headers = @csv_hash.values
      query = base_query(headers)
      apply_select_fields(query, headers)
    end

    def base_query(headers)
      query = Account.current.cmdb_locations
      query = ExportHelper.update_query_for_workspace_scope(query, @data_hash, :workspace)
      query = query.left_joins(:address) if headers.include?('address')
      query
    end

    def apply_select_fields(query, headers)
      select_fields = ['cmdb_locations.*']
      select_fields << 'workspaces.name AS "workspace_name"' if headers.include?('workspace_name')
      select_fields << 'CONCAT(addresses.address1, " ", IFNULL(addresses.address2, " ")) AS "address"' if headers.include?('address')
      select_fields << 'addresses.country, addresses.state, addresses.city, addresses.zip'
      query.select(select_fields.join(', '))
    end

    def primary_location?(client_id, location_id)
      workspace = Account.current.workspaces_from_cache.find_by(display_id: client_id)
      prim_location_id = workspace&.workspace_strategy&.meta_data&.fetch('location_id', nil)
      # Return whether the passed location ID matches the primary location ID
      prim_location_id.to_s == location_id.to_s
    end
  end
end

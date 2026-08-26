# frozen_string_literal: true
require 'csv'
module Export
  class Workspace
    include ExportCsvUtil
    include Export::Util

    def initialize(params, type)
      @csv_hash = params[:csv_hash]&.transform_values { |v| strip_formula_injection(v) } || {}
      @data_hash = params[:data_hash]
      @headers = @csv_hash.keys
      @type = type
      @portal_url = params[:portal_url]
      @workspace_primary_workspace = {} # Hash to store client ID and primary workspace ID
    end

    def export_data
      csv_string = ""
      check_and_create_export(@type)
      csv_string = build_csv_string if @csv_hash.present?
      build_file(csv_string, WorkspaceService::Manager.get_service.label)

      DataExportMailer.workspace_export({
                                          user:   User.current,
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
      params = {
        page: 1,
        per_page: 100,
        data_hash: @data_hash
      }

      loop do
        response = fetch_workspaces(params)
        return csv unless response.present? && response["workspaces"].present?
        workspace_data_json = JSON.parse(response)
        workspace_data = workspace_data_json["workspaces"]
        workspace_data.each do |record|
          flat_data = flatten_workspace(record)
          csv_data = process_record(flat_data, record_headers)
          csv << csv_data if csv_data.any?
        end
        params[:page] += 1 # Increment the page parameter for the next iteration
      end
    end

    def process_record(record, record_headers)
      record_headers.map do |val|
        data = record[val]
        escape_html(strip_formula_injection(data))
      end
    end

    def fetch_workspaces(params)
      workspace_filter = Filter::WorkspaceEsFilter.new(params)
      workspace_data, _ = workspace_filter.filter
      return if workspace_data.blank?
      render_blueprint(workspace_data)
    end

    def render_blueprint(data)
      options = { view: WorkspaceService::Manager.get_service.fetch_view(export: true), root: 'workspaces' }
      WorkspaceBlueprint.render(data, options)
    end

    def flatten_workspace(workspace)
      metadata = workspace["metadata"] || {}
      primary_contact = metadata["primary_contact"] || {}
      custom_fields = metadata["custom_fields"] || {}
      support_portal = metadata["support_portal"] || {}

      flat = {
        "id" => workspace["id"],
        "name" => workspace["name"],
        "state" => workspace["state"],
        "description" => workspace["description"],
        "updated_at" => workspace["updated_at"],
        "primary_email_first_name" => primary_contact["first_name"],
        "primary_email_last_name" => primary_contact["last_name"],
        "primary_contact_email" => primary_contact["email"],
        "primary_contact_phone" => primary_contact["phone"],
        "email_domains" => metadata["email_domains"]&.join(", "),
        'portal_name' => support_portal['name'],
        'portal_url' => support_portal['portal_url']&.gsub('https://', '')&.gsub('http://', '')
      }

      # Flatten custom fields with a prefix
      custom_fields.each do |key, value|
        flat["cf_#{key}"] = value
      end

      flat
    end
  end
end

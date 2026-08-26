# frozen_string_literal: true
module Itil
  module PcrAdvancedExportHelper
    include Itil::AdminHelper
    include Itil::ReleaseHelper
    include Itil::ChangeHelper

    ADVANCED_FILTER_SUPPORTED_MODULES = %w(release change).freeze
    MODULE_STATE_FILTERS = {
      'change' => 'closed_at',
      'release' => 'completed_at'
    }.deep_freeze

    class Response
      attr_accessor :code, :body, :status

      def initialize(code = 200, body = {}, status = 200)
        @code = code
        @body = body
        @status = status
      end
    end

    def export_payload(format = 'csv', export_fields = { 'subject' => 'Subject' })
      {
        format: format, date_filter: 1, export_fields: export_fields, custom_fields: {},
        data_hash: [], state_filter: 'created_at', skip_fields_check: true,
        portal_url: Account.current.full_domain, current_user_id: User.current.id,
        start_date: Date.yesterday.to_time.beginning_of_day.to_s,
        end_date: Date.yesterday.to_time.end_of_day.to_s,
        wf_order: 'created_at', wf_order_type: 'asc'
      }
    end

    def advanced_export_payload(export_type = 'release')
      export_payload.merge(export_type: export_type)
    end

    def create_data_export(module_name = 'release')
      data_export = Account.current.data_exports.new(source: DataExport::EXPORT_TYPE[module_name.to_sym], user_id: User.current.try(:id), status: DataExport::EXPORT_STATUS[:started])
      data_export.save
      data_export
    end

    def stub_search_response(module_name = 'release', atr = {})
      item_ids = []
      (atr[:result_size] || 2).times do
        item = send("create_#{module_name}", (atr[:arg] || {}))
        (item_ids << item.id)
      end
      result_hash = { total: (atr[:count] || item_ids.count), results: item_ids }.to_json
      req_client = Response.new('')
      req_client.status = 200
      req_client.body = result_hash
      allow_any_instance_of(SearchClient::Client).to(receive(:get_listview).and_return(SearchClient::Response.new(req_client)))
    end
  end
end

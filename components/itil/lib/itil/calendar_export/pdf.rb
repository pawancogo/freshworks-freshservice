# frozen_string_literal: true
module Itil
  module CalendarExport
    class Pdf
      include Itil::CalendarExport::Helper

      attr_reader :export_params, :start_date, :end_date, :workspace_id, :es_filter_obj
      ES_MAX_PAGES = 10

      def initialize(export_params, start_date, end_date, workspace_id)
        @export_params = export_params
        @start_date = start_date
        @end_date = end_date
        @workspace_id = workspace_id
      end

      def fetch_es_items
        add_conditions_to_data_hash
        export_params.merge!(additional_params)
        items = fetch_es_item_data
        (es_filter_obj.count > ES_PER_PAGE) ? fetch_additional_items(items) : items
      end

      private

      def fetch_additional_items(items)
        total_pages = fetch_total_pages
        (total_pages - 1).times do
          export_params[:page] += 1
          items += fetch_es_item_data
        end
        items
      end

      def es_max_pages
        ES_MAX_PAGES
      end
    end
  end
end

# frozen_string_literal: true
module Itil
  module CalendarExport
    class Ics
      include Itil::CalendarExport::Helper
      ES_MAX_PAGES = 100

      attr_reader :export_params, :start_date, :end_date, :es_filter_obj

      def initialize(export_params, start_date, end_date)
        @export_params = export_params
        @start_date = start_date
        @end_date = end_date
      end

      def fetch_es_items
        add_conditions_to_data_hash
        export_params.merge!(additional_params)
        items = fetch_es_item_data
        convert_data_format((es_filter_obj.count > ES_PER_PAGE) ? fetch_additional_items(items) : items)
      end

      private

      def fetch_additional_items(items)
        total_pages = fetch_total_pages
        0...total_pages.times do
          export_params[:page] += 1
          items += fetch_es_item_data
        end
        items
      end

      def convert_data_format(items)
        es_data = []
        items.each do |item|
          es_data << itil_event(item)
        end
        es_data
      end

      def es_max_pages
        ES_MAX_PAGES
      end
    end
  end
end

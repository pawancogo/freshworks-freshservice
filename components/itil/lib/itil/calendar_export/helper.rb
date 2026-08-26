# frozen_string_literal: true
module Itil
  module CalendarExport
    module Helper
      ES_PER_PAGE = 100

      private

      def add_conditions_to_data_hash
        if export_params[:advanced_data_hash].present?
          add_conditions_to_advanced(fetch_module_conditions)
        elsif export_params[:data_hash].present?
          add_conditions_to_basic(fetch_module_conditions)
        else
          export_params[:data_hash] = fetch_module_conditions.to_json
        end
      end

      def add_conditions_to_advanced(module_conditions)
        parsed_hash = JSON.parse(export_params[:advanced_data_hash])
        parsed_hash['all'] = parsed_hash['all'].presence || []
        module_conditions.each { |cond| parsed_hash['all'] << cond }
        export_params[:advanced_data_hash] = parsed_hash.to_json
      end

      def add_conditions_to_basic(module_conditions)
        parsed_hash = JSON.parse(export_params[:data_hash])
        parsed_hash += module_conditions
        export_params[:data_hash] = parsed_hash.to_json
      end

      def fetch_es_item_data
        initialize_es_filter_obj
        es_filter_obj.filter(export_params[:advanced_data_hash].present?)
      end

      def initialize_es_filter_obj
        @es_filter_obj = Itil::ItilEsFilter.new(export_params)
      end

      def fetch_total_pages
        total_pages = (es_filter_obj.count / ES_PER_PAGE).to_i + (((es_filter_obj.count % ES_PER_PAGE) == 0) ? 0 : 1)
        total_pages = es_max_pages if total_pages > es_max_pages
        total_pages
      end

      def fetch_module_conditions
        []
      end
    end
  end
end

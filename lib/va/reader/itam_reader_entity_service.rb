# frozen_string_literal: true
module Va
  module Reader
    class ItamReaderEntityService < ApplicationService
      include Itam::Constants

      def initialize(entity_type:, filter_hash:, sort_by:, sort_order:)
        @entity_type = entity_type
        @ci_category = READER_ENTITY_TO_CI_CATEGORY[entity_type.to_sym]
        @filter_hash = filter_hash
        @sort_by = fetch_sort_by_column(sort_by)
        @sort_order = SORT_ORDER_OPTIONS.value?(sort_order.downcase) ? sort_order.downcase : SORT_ORDER_OPTION[:desc]
      end

      def call
        @data_from_inventory = nil
        begin
          parse_int_type_filter_values
          transform_filter_keys # transform filter key which d42 api supports
          transform_filter_values
          fetch_filtered_data
        rescue => e
          Rails.logger.error "Unable to fetch workflow reader data from inventory for the account: #{current_account.id}. Exception: #{e} - #{e.backtrace[0..10].join("\n")}"
        end
        @data_from_inventory
      end

      private

      attr_reader :filter_hash, :entity_type, :sort_by, :sort_order, :ci_category

      def fetch_sort_by_column(sort_by)
        SORT_BY_MAPPING[sort_by]
      end

      def parse_int_type_filter_values
        filter_hash.each do |filter_key, filter_value|
          filter_hash[filter_key] = filter_value.to_i if INTERNAL_FILTER_KEYS_WITH_INT_TYPE.include?(filter_key) && filter_value.respond_to?(:to_i)
        end
      end

      def fetch_filtered_data
        @data_from_inventory = read_data_from_inventory
        if @data_from_inventory.blank?
          @data_from_inventory = nil
          return
        end
        transform_response_keys
        enrich_data_with_placeholder_values
      end

      def read_data_from_inventory
        reader_class = READER_ENTITY_TYPE_TO_READER_CLASS[entity_type.to_sym]
        reader_class_obj = reader_class.constantize.new
        response_key = reader_class_obj.filter_response_root_key
        data = reader_class_obj.filter(filters: filter_hash, per_page: 1, include_cols: REQUIRED_RESPONSE_KEYS_FOR_WORKFLOW_READER[entity_type.to_sym].join(','), order_by: sort_by, order_type: sort_order)
        data.present? ? data[response_key][0] : []
      end

      def transform_response_keys
        @data_from_inventory.transform_keys!(RESPONSE_KEYS_TO_INTERNAL_FIELD_MAP[ci_category])
      end

      def enrich_data_with_placeholder_values
        placeholder_attributes = {}
        @data_from_inventory.each do |key, value|
          next unless READER_DATA_ENRICHER.key?(key)
          record = Account.current.send(READER_DATA_ENRICHER[key][:acc_association]).find_by(id: value)
          READER_DATA_ENRICHER[key][:columns].each do |placeholder_key, value|
            placeholder_attributes[placeholder_key] = record.try(value)
          end
        end
        @data_from_inventory.merge!(placeholder_attributes)
      end

      def transform_filter_keys
        @filter_hash.transform_keys!(INTERNAL_FILTER_KEY_TO_REMOTE_FILTER_MAPPING[ci_category])
      end

      def transform_filter_values
        return if @filter_hash['impact'].blank? || @filter_hash['impact'].is_a?(String)
        impact_value = @filter_hash['impact'].to_i
        @filter_hash['impact'] = IMPACT_CHOICES_BY_ENUM[impact_value]
      end
    end
  end
end

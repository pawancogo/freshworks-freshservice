# frozen_string_literal: true
module Va
  module Reader
    class ItamReaderPreviewService < ApplicationService
      include Itam::Constants

      def initialize(entity_type:, filter_hash:, sort_by:, sort_order:)
        @entity_type = entity_type
        @ci_category = READER_ENTITY_TO_CI_CATEGORY[entity_type.to_sym]
        @filter_hash = filter_hash
        @sort_by = validate_and_set_sort_by(sort_by)
        @sort_order = validate_and_set_sort_order(sort_order)
    end

      def call
        preview_result = {}
        begin
          preview_fields = Va::Reader::ItamFieldsUtil.nodes_data(ci_category)
          reader_data = Va::Reader::ItamReaderEntityService.call(entity_type: entity_type, filter_hash: filter_hash, sort_by: sort_by, sort_order: sort_order)
          preview_fields.each do |field|
            preview_result[field[:placeholder_value]] = reader_data[field[:placeholder_name].to_s]
          end if reader_data.present?
        rescue => e
          Rails.logger.error "Unable to preview result from inventory for the account: #{current_account.id}. Exception: #{e} - #{e.backtrace[0..10].join("\n")}"
        end
        preview_result
      end

      private

      attr_reader :ci_category, :entity_type, :filter_hash, :sort_by, :sort_order

      def validate_and_set_sort_by(sort_by)
        SORT_BY_MAPPING.key?(sort_by) ? sort_by : SORT_BY_MAPPING.keys.last
      end

      def validate_and_set_sort_order(sort_order)
        SORT_ORDER_OPTIONS.value?(sort_order.downcase) ? sort_order.downcase : SORT_ORDER_OPTIONS[:desc]
      end
    end
  end
end

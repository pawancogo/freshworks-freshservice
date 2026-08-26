# frozen_string_literal: true

module Users
  module CloudSync
    class Properties
      attr_accessor :success_count, :failure_count, :total_count, :errors, :log_string, :entity_type, :entity_provider
      attr_reader :metadata

      def initialize(metadata)
        @metadata = metadata
        initialize_counts
        initialize_entity_details
        initialize_log_string
        @errors = []
        validate_metadata
      end

      def validate_metadata
        required_properties.each do |property|
          value = metadata.send(property)
          add_error(property) if value.blank?
        end
      end

      def add_total_count(total_count)
        @log_string += ", total_count=#{total_count}"
      end

      private

      def initialize_counts
        @total_count = @success_count = @failure_count = 0
      end

      def initialize_entity_details
        @entity_type = metadata.payload_type
        @entity_provider = metadata.sub_category
      end

      def initialize_log_string
        @log_string = build_log_string
      end

      def build_log_string
        "transaction_id=#{metadata.transaction_id}, " \
        "account_id=#{Account.current.id}, " \
        "trace_id=#{metadata.trace_id}, " \
        "action=#{metadata.action}, " \
        "payload_type=#{metadata.payload_type}, " \
        "subcategory=#{metadata.sub_category}, " \
        "payload_id=#{metadata.payload_id}, " \
        "is_sync_status_enabled=#{metadata.is_sync_status_enabled}"
      end

      def required_properties
        %i[action trace_id sub_category payload_type page_index]
      end

      def add_error(property)
        @errors << {
          field: property,
          message: "#{property} is absent",
          code: 'required_property_absent'
        }
      end
    end
  end
end

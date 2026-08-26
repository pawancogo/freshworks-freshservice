# frozen_string_literal: true

module Users
  module CloudSync
    class Message
      attr_reader :metadata, :payload
      attr_accessor :log_string, :properties

      def initialize(message)
        message.deep_symbolize_keys!
        initialize_metadata(message[:metadata])
        initialize_payload(message[:payload])
        initialize_log_string
        initialize_properties
      end

      def dig(*keys)
        keys.reduce(self) do |result, key|
          break unless result.is_a?(Hash)
          result[key]
        end
      end

      private

      def initialize_metadata(metadata)
        @metadata = ::CloudSync::Metadata.new(metadata)
      end

      def initialize_payload(payload)
        @payload = Users::CloudSync::Payload.new(payload)
      end

      def initialize_log_string
        @log_string = build_log_string
      end

      def initialize_properties
        @properties = Users::CloudSync::Properties.new(@metadata)
        @properties.total_count = @payload.data_count
        @properties.log_string += ", total_count=#{@payload.data_count}"
      end

      def build_log_string
        "transaction_id=#{@metadata.transaction_id}, " \
        "account_id=#{Account.current.id}, " \
        "trace_id=#{@metadata.trace_id}, " \
        "action=#{@metadata.action}, " \
        "payload_type=#{@metadata.payload_type}, " \
        "subcategory=#{@metadata.sub_category}, " \
        "payload_id=#{@metadata.payload_id}"
      end
    end
  end
end

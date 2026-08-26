# frozen_string_literal: true
module Asset
  module MarketplaceAppsDiscovery
    class Message
      attr_reader :metadata, :payload

      def initialize(message)
        message.deep_symbolize_keys!
        @metadata = ::CloudSync::Metadata.new(message[:metadata])
        @payload = Payload.new(message[:payload])
      end

      def dig(*keys)
        result = self
        keys.each do |key|
          result = result[key] if result.is_a?(Hash)
          break if result.nil?
        end
        result
      end
    end

    class Payload
      include ActiveModel::Model
      attr_reader :data_count, :data

      def initialize(payload)
        @data_count = payload.count
        @data = payload
      end

      def valid?(params)
        payloadvalidator = Asset::MarketplaceAppsDiscovery::Validation::Payload.new(params)
        payloadvalidator.errors.errors unless payloadvalidator.valid?
      end
    end
  end
end

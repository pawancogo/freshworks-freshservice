# frozen_string_literal: true

module Users
  module CloudSync
    class Payload
      include ActiveModel::Model

      attr_reader :data_count, :data

      def initialize(payload)
        @data = payload
        @data_count = payload.count
      end

      def validate_with(params, validator_class, user = nil)
        validator = validator_class.new(params, user)
        validator.valid? ? true : validator.errors.full_messages
      end
    end
  end
end

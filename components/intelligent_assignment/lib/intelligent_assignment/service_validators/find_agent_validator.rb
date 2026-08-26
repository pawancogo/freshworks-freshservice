# frozen_string_literal: true

module IntelligentAssignment
  module ServiceValidators
    class FindAgentValidator
      include ActiveModel::Validations

      attr_reader :payload, :path, :error_options

      validates :payload, data_type: { rules: Hash }
      validates :path, data_type: { rules: String, required: true }

      def initialize(payload:, path:)
        @payload = payload
        @path = path
        @error_options = {}
      end
    end
  end
end

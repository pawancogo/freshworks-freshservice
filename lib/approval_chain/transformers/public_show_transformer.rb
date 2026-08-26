# frozen_string_literal: true

module ApprovalChain
  module Transformers
    class PublicShowTransformer < ApplicationService
      attr_accessor :response

      def initialize(response: {}, parent_obj:, options: {})
        @response = response.deep_symbolize_keys
        @options = options
      end

      def call
        response
      end
    end
  end
end

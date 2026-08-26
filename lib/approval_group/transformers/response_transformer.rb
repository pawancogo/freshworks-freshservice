# frozen_string_literal: true

module ApprovalGroup
  module Transformers
    class ResponseTransformer < ApplicationService
      attr_accessor :response, :parent_obj, :options

      VIEW_TYPE_VS_TRANSFORMER = {
        private_show: ApprovalChain::Transformers::PrivateShowTransformer,
        public_show: ApprovalGroup::Transformers::PublicShowTransformer
      }

      def initialize(response: {}, parent_obj:, options: {})
        @response = response
        @parent_obj = parent_obj
        @options = options
      end

      def call
        VIEW_TYPE_VS_TRANSFORMER[options[:view].to_sym].new(response: response, parent_obj: parent_obj, options: options).call
      end
    end
  end
end

# frozen_string_literal: true

module Approval
  module Transformers
    class ResponseTransformer < ApplicationService
      attr_accessor :response, :parent_obj, :options
      VIEW_TYPE_VS_TRANSFORMER = {
        private_index: Approval::Transformers::PrivateIndexTransformer,
        private_show: Approval::Transformers::PrivateShowTransformer,
        public_index: Approval::Transformers::PublicIndexTransformer,
        public_show: Approval::Transformers::PublicShowTransformer,
        support_v2_index: Approval::Transformers::SupportV2IndexTransformer,
        private_index_v2: ApprovalChain::Transformers::PrivateShowTransformer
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

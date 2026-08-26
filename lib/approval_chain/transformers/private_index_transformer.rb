# frozen_string_literal: true

module ApprovalChain
  module Transformers
    class PrivateIndexTransformer < ApprovalChain::Transformers::PrivateShowTransformer
      private

      def approval_chains
        Array(response[:approval_chains])
      end
    end
  end
end

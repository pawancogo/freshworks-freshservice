# frozen_string_literal: true

module Approval
  module Transformers
    class PrivateIndexTransformer < Approval::Transformers::PrivateShowTransformer
      private

      def load_approvals_from_response
        @approvals = Array(@response[:approvals])
      end
    end
  end
end

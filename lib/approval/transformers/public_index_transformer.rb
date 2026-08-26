# frozen_string_literal: true

module Approval
  module Transformers
    class PublicIndexTransformer < Approval::Transformers::PublicShowTransformer
      attr_accessor :response, :parent_obj, :options, :action, :approval_users

      private

      def load_approvals_from_response
        @approvals = @response[:approvals]
      end

      def construct_final_response(approvals_arr)
        {
          approvals: approvals_arr
        }
      end
    end
  end
end

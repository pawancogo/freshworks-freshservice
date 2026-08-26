# frozen_string_literal: true

module Approval
  module Transformers
    class SupportV2IndexTransformer < ApplicationService
      attr_accessor :response, :parent_obj, :options
      def initialize(response: {}, parent_obj:, options: {})
        @response = response
        @parent_obj = parent_obj
        @options = options
      end

      def call
        transform
      end

      private

      def transform
        approval_list = Approval::Record::List.call(response: @response[:approvals])
        Itil::ApprovalBlueprint.render_as_hash(approval_list, root: :approvals, view: :support, qualify_for_day_pass: options[:qualify_for_day_pass], mobile_request: options[:mobile_request], host: options[:host], meta: @response[:meta])
      end
    end
  end
end

# frozen_string_literal: true

module Approval
  module Handlers
    class SupportListApprovalsHandler < ApplicationService
      attr_accessor :params, :parent_obj, :options, :client
      def initialize(params:, parent_obj:, options: {}, client:)
        @params = params
        @parent_obj = parent_obj
        @options = options
        @client = client
      end

      def call
        client.support_approvals_list(request_params)
      end

      private

      def request_params
        body = {
          current_filter: params[:current_filter].to_s,
          paginate_params: {
            page: params[:paginate_params][:page].to_i,
            per_page: params[:paginate_params][:per_page].to_i
          },
          approvable_type: params[:approvable_type]
        }
        body[:workspace_ids] = params[:workspace_ids] if params[:workspace_ids].present?
        body
      end
    end
  end
end

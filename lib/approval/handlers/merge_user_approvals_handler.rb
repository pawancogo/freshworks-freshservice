# frozen_string_literal: true

module Approval
  module Handlers
    class MergeUserApprovalsHandler < ApplicationService
      attr_accessor :params, :client
      def initialize(params:, parent_obj: nil, options: {}, client:)
        @params = params
        @client = client
      end

      def call
        client.merge_user_approvals(request_params)
      end

      private

      def request_params
        {
          parent_user: params[:parent_user],
          child_users: params[:child_users],
          types: params[:types]
        }
      end
    end
  end
end

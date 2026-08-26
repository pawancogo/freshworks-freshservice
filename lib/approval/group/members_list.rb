# frozen_string_literal: true

module Approval
  module Group
    class MembersList < ApplicationService
      def initialize(approval_group_id: nil, page: 1, per_page: 8)
        @approval_group_id = approval_group_id
        @page = page
        @per_page = per_page
      end

      def call
        params = { scopes: approvals_in_group_scope, paginate_params: paginate_params }
        approvals_resp = handle_approval_request(params, :filter_multiple_approvals)
        approvals_resp.success? ? approvals_resp.response[:approvals]
                                                .select { |approval| approval[:approval_status] == Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:requested] }
                                                .map { |approval| approval[:member_id] } : []
      end

      private

      def handle_approval_request(params, action, options = {})
        ::Approval::ApprovalActionService.call(params: params, action: action, options: options)
      end

      def approvals_in_group_scope
        [
          { name: 'approvals_in_group', arguments: { approval_group_id: @approval_group_id } }
        ]
      end

      def paginate_params
        { page: @page, per_page: @per_page }
      end
    end
  end
end

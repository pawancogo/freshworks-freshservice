# frozen_string_literal: true

module ApprovalGroup
  module Transformers
    class PublicShowTransformer < ApplicationService
      attr_reader :response, :approvals, :approval_users

      def initialize(response: {}, parent_obj:, options: {})
        @response = response.deep_symbolize_keys
        @approvals = @response[:approval_group][:approvals]
        @approval_users = load_approval_users
      end

      def call
        transform_approvals
      end

      private

      def transform_approvals
        approvals.map! { |approval| transform_approval(approval) }
        response
      end

      def transform_approval(approval)
        {}.tap do |approval_resp|
          approval_resp[:id] = approval[:id]
          approval_resp[:created_at] = approval[:created_at]
          approval_resp[:updated_at] = approval[:updated_at]
          approval_resp[:approver_id] = approval[:member_id]
          approval_resp[:approver_name] = user_name([approval[:member_id]])
          approval_resp[:approval_type] = approval[:approval_type] if approval[:approval_type]
          approval_resp[:level] = approval[:level_id] if approval[:level_id]
          approval_resp[:user_id] = approval[:user_id]
          approval_resp[:user_name] = user_name([approval[:user_id]])
          approval_resp[:approval_status] = approval[:approval_status]
          approval[:delegatee] = delegatee_hash(approval[:delegatee_id]) if delegatee_present?(approval[:delegatee_id])
        end
      end

      def delegatee_hash(delegatee_id)
        { id: delegatee_id, name: user_name(delegatee_id) }
      end

      def user_name(user_id)
        approval_users[user_id]&.name
      end

      def delegatee_present?(delegatee_id)
        delegatee_id.present? && Account.current.features_included?(:delegate_approvals)
      end

      def load_approval_users
        user_ids = approvals.flat_map { |approval| [approval[:member_id], approval[:user_id], approval[:delegatee_id]] }.compact.uniq
        Account.current.all_users.where(id: user_ids).includes(:avatar).index_by(&:id)
      end
    end
  end
end

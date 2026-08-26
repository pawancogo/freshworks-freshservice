# frozen_string_literal: true

module Approval
  module Transformers
    class PublicShowTransformer < ApplicationService
      attr_accessor :response, :parent_obj, :options, :action, :approval_users
      def initialize(response: {}, parent_obj:, options: {}, action: nil)
        @response = response
        @parent_obj = parent_obj
        @options = options
        @action = action
      end

      def call
        transform
      end

      private

      def transform
        load_approvals_from_response
        load_users
        approvals_arr = fetch_approvals_arr
        construct_final_response(approvals_arr)
      end

      def load_approvals_from_response
        @approvals = [@response[:approval]]
      end

      def load_users
        user_ids = []
        @approvals.each do |approval|
          user_ids << approval[:member_id] << approval[:user_id] << approval[:delegatee_id]
        end
        user_ids = user_ids.uniq.compact
        @approval_users = Account.current.users.where(id: user_ids).index_by(&:id)
      end

      def fetch_approvals_arr
        approvals_arr = []
        @approvals.each do |approval|
          approvals_arr << approval_response(approval)
        end
        approvals_arr
      end

      def approval_response(approval)
        approval_resp = approval.slice(:id, :created_at, :updated_at, :approval_type, :user_id, :approval_status, :latest_remark, :email_content)
        approval_resp[:approver_id] = approval[:member_id]
        approval_resp[:approver_name] = @approval_users[approval[:member_id]]&.name
        approval_resp[:level] = approval[:level_id]
        approval_resp[:user_name] = @approval_users[approval[:user_id]]&.name
        approval_resp[:latest_remark] = approval[:latest_remark].presence || ''
        approval_resp[:approval_group] = approval[:approval_group] if Account.current.parallel_approvals?
        add_delegatee_information(approval_resp, approval) if approval[:delegatee_id].present? && Account.current.features_included?(:delegate_approvals)
        approval_resp
      end

      def add_delegatee_information(approval_resp, approval)
        approval_resp[:delegatee] = {id: approval[:delegatee_id], name: @approval_users[approval[:delegatee_id]]&.name}
      end

      def construct_final_response(approvals_arr)
        {
          approval: Hash(approvals_arr.first)
        }
      end
    end
  end
end

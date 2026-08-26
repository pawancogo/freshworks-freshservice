# frozen_string_literal: true

module ApprovalChain
  module Transformers
    class PrivateShowTransformer < ApplicationService
      attr_accessor :response, :options, :approval_chains, :parent_obj
      def initialize(response: {}, parent_obj:, options: {})
        @response = response.deep_symbolize_keys
        @options = options
        @parent_obj = parent_obj
        @approval_chains = approval_chains
      end

      def call
        transform
      end

      private

      def transform
        approval_chains.each do |approval_chain|
          approval_chain[:approval_groups].map { |approval_group| transform_approval_group(approval_group) }
        end
        response
      end

      def transform_approval_group(approval_group)
        user_hash = user_response(approval_group[:user_id], true)
        approval_group[:created_by] = {
          id: approval_group.delete(:user_id),
          name: user_hash[:name]
        }
        transform_approvals(approval_group[:approvals], user_hash)
      end

      def transform_approvals(approvals, user_hash)
        approvals.each do |approval|
          approvable_id = approval.delete(:approvable_id)
          approvable_type = approval.delete(:approvable_type)
          module_name = ApprovalsService::Constants::APPROVAL_SERVICE_SUPPORTED_MODULES_KEY_BY_TYPE[approvable_type]
          approval["#{module_name}_id"] = parent_obj&.display_id
          approval[:member] = user_response(approval[:member_id], true)
          approval[:user] = user_hash
          approval[:delegatee] = user_response(approval[:delegatee_id])
          approval.delete(:delegatee_id)
          approval[:remark] = modify_remark(approval[:remark])
        end
      end

      def user_response(user_id, avatar_url = false)
        user = approval_users[user_id]
        return unless user
        {}.tap do |user_hash|
          user_hash[:id] = user_id
          user_hash[:name] = user.name
          user_hash[:email] = user.email
          user_hash[:avatar_url] = user.avatar_url_with_expiry(:thumb, nil, 300) if avatar_url
        end
      end

      def approval_users
        @approval_users ||= Account.current.all_users.where(id: approval_user_ids).includes(:avatar).index_by(&:id)
      end

      def approval_user_ids
        user_ids = []
        approval_chains.each do |chain|
          chain[:approval_groups].each do |group|
            user_ids << group[:user_id]
            group[:approvals].each do |approval|
              user_ids.concat([approval[:member_id], approval[:user_id], approval[:delegatee_id]])
              approval[:remark].each do |rem|
                user_ids << rem[:delegate_id] if rem[:delegate_id].present?
              end
            end
          end
        end
        user_ids.compact.uniq
      end

      def approval_chains
        [response[:approval_chain]]
      end

      def modify_remark(remark)
        remark.each do |rem|
          add_delegatee_to_remark(rem) if rem[:delegate_id].present?
        end
      end

      def add_delegatee_to_remark(remark)
        delegate_id = remark[:delegate_id]
        user = approval_users[delegate_id]
        remark[:delegatee] = user.present? ? user.as_blueprint(view: :basic) : nil
        remark
      end
    end
  end
end

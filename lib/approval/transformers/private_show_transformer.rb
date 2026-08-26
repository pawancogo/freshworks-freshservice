# frozen_string_literal: true

module Approval
  module Transformers
    class PrivateShowTransformer < ApplicationService
      attr_accessor :response, :parent_obj, :options, :approval_users
      def initialize(response: {}, parent_obj:, options: {})
        @response = response.deep_symbolize_keys
        @parent_obj = parent_obj
        @options = options
      end

      def call
        transform
      end

      private

      def transform
        load_approvals_from_response
        load_users
        modify_response
      end

      def load_approvals_from_response
        @approvals = [@response[:approval]]
      end

      def load_users
        user_ids = []
        @approvals.each do |approval|
          user_ids << approval[:member_id] << approval[:user_id] << approval[:delegatee_id]
          approval[:remark].each do |rem|
            user_ids << rem[:delegate_id] if rem[:delegate_id].present?
          end
        end
        user_ids = user_ids.uniq.compact
        @approval_users = Account.current.all_users.where(id: user_ids).includes(:avatar).index_by(&:id)
      end

      def modify_response
        @approvals.each do |approval|
          modify_approvable(approval)
          modify_user_details(approval)
          modify_remark(approval)
        end
        @response
      end

      def modify_approvable(approval)
        if parent_obj.blank? && response.dig(:meta, :approvable_info)
          approvable_info = response[:meta].delete(:approvable_info)
          @parent_obj = approvable_info[:type].constantize.find_by(id: approvable_info[:id])
        end
        approvable_key = "#{parent_obj.class.to_s.demodulize.downcase}_id"
        approvable_id = parent_obj.display_id
        approval.merge!(approvable_key => approvable_id)
      end

      def modify_user_details(approval)
        modify_approval_user(approval)
        modify_approval_member(approval)
        modify_approval_delegatee(approval)
        modify_first_responder(approval)
      end

      def modify_approval_user(approval)
        approval.merge!(user: user_response(approval[:user_id]))
      end

      def modify_approval_member(approval)
        approval.merge!(member: user_response(approval[:member_id]))
      end

      def modify_approval_delegatee(approval)
        delegatee_id = approval.delete(:delegatee_id)
        approval.merge!(delegatee: user_response(delegatee_id)) if Account.current.features_included?(:delegate_approvals)
      end

      def modify_first_responder(approval)
        approval[:response_details][:first_responder] = nil
        user_details = user_response(approval[:response_details].delete(:first_responder_id))
        approval[:response_details][:first_responder] = user_details[:name] if user_details.present?
      end

      def user_response(user_id)
        user = @approval_users[user_id]
        return unless user
        {
          id: user_id,
          name: user.name,
          email: user.email,
          avatar_url: user.avatar_url_with_expiry(:thumb, nil, 300)
        }
      end

      def modify_remark(approval)
        approval[:remark].each do |rem|
          add_delegatee_to_remark(rem) if rem[:delegate_id].present?
        end
      end

      def add_delegatee_to_remark(remark)
        delegate_id = remark[:delegate_id] # We can remove delegate_id once mobile starts to consume delegatee object.
        user = @approval_users[delegate_id]
        remark[:delegatee] = user.present? ? user.as_blueprint(view: :basic) : nil
      end
    end
  end
end

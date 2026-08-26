# frozen_string_literal: true
module ServiceObjects
  module RoleAssignment
    class Base < BaseServiceObject
      attr_reader :account, :args, :user_role

      def initialize(args)
        @account = ::Account.current
        @args = args
      end

      def before_save_actions
        user_role.set_account_id   if user_role.account_id.nil?
        user_role.set_workspace_id if user_role.workspace_id.nil?
      end

      def after_commit_actions
      end

      def can_sync_role_to_freshid?
        account && account.er_rbac_platform_integration?
      end

      private

      def should_perform_validation
        args.dig(:options, :perform_validation) != false
      end

      def log_errors
        Rails.logger.error("Transaction rolled back due to user_role errors: #{user_role.errors.full_messages.to_sentence}") if user_role_has_errors?
      end

      def user_role_has_errors?
        user_role && user_role.errors.any?
      end
    end
  end
end

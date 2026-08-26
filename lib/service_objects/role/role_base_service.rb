# frozen_string_literal: true
module ServiceObjects
  module Role
    class RoleBaseService < BaseServiceObject
      attr_reader :account, :role, :args, :params
      def initialize(args)
        @account = ::Account.current
        @args = args
        @params = args[:role_params]&.deep_symbolize_keys
      end

      def validate_record
        return unless should_perform_validation
        role.valid?
        rollback_transaction if role.errors.any?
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

      def rollback_transaction
        log_errors
        raise ActiveRecord::Rollback
      end

      def log_errors
        Rails.logger.error("Transaction rolled back due to role errors: #{role.errors.full_messages.to_sentence}") if role_has_errors?
      end

      def role_has_errors?
        role && role.errors.any?
      end

      def revert_allow_save
        role.allow_save = false
      end

      def revert_allow_destroy
        role.allow_destroy = false
      end
    end
  end
end

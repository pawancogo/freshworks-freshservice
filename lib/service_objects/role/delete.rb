# frozen_string_literal: true
module ServiceObjects
  module Role
    class Delete < RoleBaseService
      def initialize(args)
        super
        @role = load_record
      end

      def call
        begin
          ActiveRecord::Base.transaction do
            before_destroy_actions
            rollback_transaction if !delete_role || role_has_errors?
          end
          return nil if role_has_errors?
          after_commit_actions
          Rails.logger.info 'Role successfully deleted via service object'
          return role
        rescue => e
          Rails.logger.error "Exception while deleting the role via service obj => #{e.message} => #{e.backtrace.join("\n\t")}"
          role.errors.add(:base, I18n.t('activerecord.errors.messages.error_from_freshid')) if role.errors.empty?
          log_errors
          return nil
        ensure
          revert_allow_destroy
        end
      end

      private

      def delete_role
        role.allow_destroy = true
        role.destroy
      end

      def load_record
        args[:role_obj] || account.roles.find(args[:role_id])
      end

      def before_destroy_actions
        role.destroy_user_privileges_and_scopes
      end

      def after_commit_actions
        role.invalidate_roles_cache
        role.delete_freshid_role if can_sync_role_to_freshid?
      end
    end
  end
end

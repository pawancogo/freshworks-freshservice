# frozen_string_literal: true
module ServiceObjects
  module Role
    class Update < RoleBaseService
      def initialize(args)
        super
        @role = load_record
      end

      def call
        begin
          ActiveRecord::Base.transaction do
            rollback_transaction if !update_role || role_has_errors?
          end
          return nil if role_has_errors?
          after_commit_actions
          Rails.logger.info 'Role successfully updated via service object'
          return role
        rescue => e
          Rails.logger.error "Exception while updating the role via service obj => #{e.message} => #{e.backtrace.join("\n\t")}"
          role.errors.add(:base, I18n.t('activerecord.errors.messages.error_from_freshid')) if role.errors.empty?
          log_errors
          return nil
        ensure
          revert_allow_save
        end
      end

      private

      def update_role
        role.allow_save = true
        params.present? ? role.update(params) : role.save!(validate: should_perform_validation)
      end

      def load_record
        args[:role_obj] || account.roles.find(args[:role_id])
      end

      def after_commit_actions
        role.invalidate_roles_cache
        role.update_freshid_role if can_sync_role_to_freshid?
      end
    end
  end
end

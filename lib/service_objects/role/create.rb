# frozen_string_literal: true
module ServiceObjects
  module Role
    class Create < RoleBaseService
      def initialize(args)
        super
        @role = load_or_build_role
      end

      def call
        begin
          ActiveRecord::Base.transaction do
            validate_record
            rollback_transaction if !create_role || role_has_errors?
          end
          return nil if role_has_errors?
          after_commit_actions
          Rails.logger.info 'Role successfully created via service object'
          return role
        rescue => e
          Rails.logger.error "Exception while creating the role via service obj => #{e.message} => #{e.backtrace.join("\n\t")}"
          role.errors.add(:base, I18n.t('activerecord.errors.messages.error_from_freshid')) if role.errors.empty?
          log_errors
          return nil
        ensure
          revert_allow_save
        end
      end

      private

      def load_or_build_role
        args[:role_obj] || @account.roles.build(params)
      end

      def create_role
        role.allow_save = true
        args[:role_obj] ? role.save!(validate: should_perform_validation) : role.save(validate: should_perform_validation)
      end

      def after_commit_actions
        role.invalidate_roles_cache
        role.create_freshid_role if can_sync_role_to_freshid?
      end
    end
  end
end

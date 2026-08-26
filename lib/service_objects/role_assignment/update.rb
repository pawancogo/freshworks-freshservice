# frozen_string_literal: true
module ServiceObjects
  module RoleAssignment
    class Update < RoleAssignment::Base
      attr_reader :user_role, :params

      def initialize(args)
        super
        @user_role = load_user_role
        @params = args[:user_role_params]
      end

      def call
        begin
          before_save_actions
          update_user_role
          log_errors and return nil if user_role_has_errors?
          after_commit_actions
          Rails.logger.info 'User role successfully updated via service object'
          return user_role
        rescue => e
          Rails.logger.error "Exception while updating the user role via service obj => #{e.message} => #{e.backtrace.join("\n\t")}"
        ensure
          revert_allow_save
        end
      end

      private

      def load_user_role
        args[:user_role_obj]
      end

      def update_user_role
        user_role.allow_save = true
        params.present? ? user_role.update(params) : user_role.save(validate: should_perform_validation)
      end

      def after_commit_actions
        user_role.update_freshid_user_role_mapping if can_sync_role_to_freshid?
      end

      def revert_allow_save
        user_role.allow_save = false
      end
    end
  end
end

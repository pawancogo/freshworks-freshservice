# frozen_string_literal: true
module ServiceObjects
  module RoleAssignment
    class Delete < RoleAssignment::Base
      attr_reader :user, :user_role

      def initialize(args)
        super
        @user = args[:user_obj]
        @user_role = args[:user_role_obj]
      end

      def call
        begin
          delete_user_role
          after_commit_actions
        rescue => e
          Rails.logger.error "Exception while deleting the user role via service obj => #{e.message} => #{e.backtrace.join("\n\t")}"
        ensure
          revert_allow_destroy
        end
      end

      private

      def delete_user_role
        user_role.allow_destroy = true
        user.user_roles.destroy(user_role)
      end

      def after_commit_actions
        user_role.decr_co_pilot_usage if user_role.update_co_pilot_usage?
        user_role.delete_freshid_user_role_mapping if can_sync_role_to_freshid? && !user.deactivated_agent?
      end

      def revert_allow_destroy
        user_role.allow_destroy = false
      end
    end
  end
end

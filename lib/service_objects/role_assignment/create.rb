# frozen_string_literal: true
module ServiceObjects
  module RoleAssignment
    class Create < RoleAssignment::Base
      attr_reader :user, :role_hash

      def initialize(args)
        super
        @user = args[:user_obj]
        @role_hash = args[:role_hash]
        @user_role = load_or_build_user_role
      end

      def call
        begin
          before_save_actions
          before_commit_actions
          create_user_role
          log_errors and return nil if user_role_has_errors?
          after_commit_actions
          Rails.logger.info 'User role successfully created via service object'
          return user_role
        rescue => e
          Rails.logger.error "Exception while creating the user role via service obj => #{e.message} => #{e.backtrace.join("\n\t")}"
        ensure
          revert_allow_save
        end
      end

      private

      def before_commit_actions
        user_role.incr_co_pilot_usage if user_role.update_co_pilot_usage?
      end

      def load_or_build_user_role
        args[:user_role_obj] || user.user_roles.build(role_hash)
      end

      def create_user_role
        user_role.allow_save = true
        user_role.save(validate: should_perform_validation)
      end

      def after_commit_actions
        user_role.create_freshid_user_role_mapping if can_sync_role_to_freshid?
      end

      def revert_allow_save
        user_role.allow_save = false
      end
    end
  end
end

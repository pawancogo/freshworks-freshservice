# frozen_string_literal: true
module ServiceObjects
  module User
    include Rails.application.routes.url_helpers

    class UserBaseService < BaseServiceObject
      include Freshid::V2::HelperMethods
      attr_reader :account, :user, :args, :params

      def initialize(args)
        @account = ::Account.current
        @args = args
        @params = args[:user_params]&.deep_symbolize_keys
      end

      def configure_field_params
        set_required_fields
        set_validatable_custom_fields
      end

      def validate_record
        return unless should_perform_validation
        user.valid?
        rollback_transaction if user.errors.any?
      end

      def before_save_actions
        user.set_time_zone
        user.set_time_format
        user.set_language unless user.created_from_email
        user.set_contact_name
        populate_requester_privileges if user.is_customer && generate_customer_privileges?
      end

      def before_commit_actions
        user.reset_business_calendar if user.can_reset_business_calendar?
        fr_before_commit_ops
      end

      def after_save_actions
        block_user if can_block_user?
        user.update_api_token
        user.update_fr_pm_license_user_list if user.is_customer
      end

      def after_commit_actions
        user.filter_req_gp_events
        user.clear_agent_groups_from_cache if can_clear_agent_groups_cache?
        user.revoke_roles_and_workspaces if user.deactivated_agent?
        user.notify_on_api_key_enablement
        user.decrease_in_process_add_request
        instance_mgmt_after_commit_ops
      end

      private

      def build_user_params
      end

      def rollback_transaction
        log_errors
        raise ActiveRecord::Rollback
      end

      def log_errors
        if check_user_errors
          Rails.logger.error "Transaction rolled back due to user errors: #{user.errors.full_messages.to_sentence}"
        elsif check_agent_errors
          Rails.logger.error "Transaction rolled back due to agent errors: #{user.agent.errors.full_messages.to_sentence}"
        end
      end

      def create_user_in_fid
        user.create_freshid_v2_user
      end

      def block_user
        SidekiqWorker.enqueue_in(1.minute, BlockUser, user_id: user.id)
      end

      def can_block_user?
        user.saved_change_to_email? && user.current_user_verified? && !user.forgotten?
      end

      def can_clear_agent_groups_cache?
        user.previous_changes[:work_schedule_id].present? && user.agent_or_pm_requester?
      end

      def instance_mgmt_after_commit_ops
        user.init_im_reverse_sync(:deactivate_user) if user.deactivating_user_transcation? && !user.forgotten? && !user.skip_reverse_sync
        user.init_im_reverse_sync(:forget_user) if user.forgotten?
        user.init_im_reverse_sync(:reactivate_user) if user.reactivating_user_transcation?
      end

      def fr_before_commit_ops
        user.reset_work_schedule if user.can_reset_work_schedule?
        user.validate_requester_pm_license_availability if user.is_customer
        user.populate_work_schedule if user.agent_or_pm_requester? && user.work_schedule_id.blank?
      end

      def populate_requester_privileges
        return if params.blank?
        user.generate_customer_privileges(params)
      end

      def agent_params
        args[:agent_params]&.deep_symbolize_keys
      end

      def should_perform_validation
        args.dig(:options, :perform_validation) != false
      end

      def options(key = nil)
        return if key.blank?
        args.dig(:options, key.to_sym)
      end

      def build_agent
        user.agent || user.build_agent
      end

      def create_agent
        agent = build_agent
        agent.assign_attributes(agent_params.except(:user_id)) if agent_params
        agent.save!
      end

      def save_wlm_agent_attributes(agent)
        agent.update(agent_params.slice(:business_calendar_id, :work_schedule_id))
      end

      def can_save_wlm_agent_attrs?
        account.workload_management_enabled? && user.agent.present? && agent_params
      end

      def set_required_fields
        return unless options(:required_fields)
        user.required_fields = { fields: options(:required_fields), error_label: :label }
      end

      def set_validatable_custom_fields
        return unless options(:validatable_custom_fields)
        user.validatable_custom_fields = { fields: options(:validatable_custom_fields), error_label: :label }
      end

      def revert_allow_save
        user.allow_save = false
      end

      def check_user_errors
        user.errors.any?
      end

      def check_agent_errors
        user.agent? && user.agent&.errors.present?
      end
    end
  end
end

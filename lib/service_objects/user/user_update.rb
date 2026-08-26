# frozen_string_literal: true
module ServiceObjects
  module User
    include Rails.application.routes.url_helpers

    class UserUpdate < UserBaseService
      def initialize(args)
        super
        @user = load_record
        build_user_params
      end

      def call
        begin
          ActiveRecord::Base.transaction do
            configure_field_params
            before_validate_actions
            validate_record
            before_save_actions
            before_commit_actions
            update_user
            after_save_actions
            raise ActiveRecord::Rollback if check_user_errors
          end
          log_errors and return if check_user_errors || check_agent_errors
          after_commit_actions
          result = ::PortalSelector.call(**@args[:portal_selection].merge(user: user)).portal if
            ::Account.current.multiple_portals_itsm_enabled? && @args[:portal_selection].present?
          user.send_activation_email(result&.portal) if user.email_updated? && !user.freshid_enabled_agent?
          Rails.logger.info 'User successfully updated via service object'
          return user.reload
        rescue Exception => e
          Rails.logger.error "Exception while update the user via service obj => #{e.message} => #{e.backtrace.join("\n\t")}"
          user.errors.add(:base, I18n.t('activerecord.errors.messages.error_from_freshid'))  if user.errors.empty?
          log_errors
          return nil
        ensure
          revert_allow_save
        end
      end

      def before_validate_actions
        user.update_user_email if user.email_changed?
        super
      end

      def before_commit_actions
        user.backup_user_changes
        clear_redis_for_agent
        user.remove_duplicate_emails
        user.make_role_change_flag_true if user.can_make_role_change_flag_true?
        update_user_priv
        create_default_work_load_configs
        create_user_in_fid  if user.create_fid_user_on_update?
        user.privileges_destroy if user.deactivated_user?
        user.destroy_freshid_user(user.email) if user.destroy_freshid_user?
        super
      end

      private

      def build_user_params
        return if args[:user_obj]
        user.skip_freshid = true if user.deleted?
        user.normalize_tags(params)
        skip_in_assignment = account.freshid_org_v2_enabled? ? (::User::FRESHID_USER_ATTRIBUTES_V2 - [:email]) : []
        @sec_emails = args[:sec_emails_param] if args[:sec_emails_param]
        @old_pri_email = user.email
        @old_sec_emails = user.secondary_emails.split(', ')&.map(&:downcase)
        modify_workload_configs_params if params[:workload_configs_attributes].present? && @account.route_iq_enabled?
        user.assign_attributes(params.except(:image_avatar_data, :preferences, :tag_names, :belongs_to_workspace_ids, *skip_in_assignment)) # Ignoring few params as it handled separately
        user.merge_preferences = params[:preferences] if params[:preferences]
        user.set_report_transfer_options(options(:report_transfer_params)) if options(:report_transfer_params)
      end

      def update_user
        user.allow_save = true
        if update_fid_fields?
          raise unless update_user_fid_and_non_fid_attributes(user, params)
        elsif params # TODO Remove this elseif after validating all specs
          user.update(params.except(:user_emails_attributes, :image_avatar_data, :time_zone, :language, :time_format, :belongs_to_workspace_ids)) # Skipping few params as they are already assigned and might cause duplicates
        else
          user.save!(validate: should_perform_validation)
        end
        create_agent if user.helpdesk_agent_updated? && user.helpdesk_agent
        # save_wlm_agent_attributes(user.agent) if can_save_wlm_agent_attrs?
      end

      def update_user_priv
        if user.update_user_privileges?
          user.clear_privilege_group_cache
          user.populate_privileges
        end
        WorkspaceStrategies::Helpers::User.fetch('update_workspace_privileges', user) if user.safe_send(:converted_to_agent?)
      end

      def after_commit_actions
        perform_user_updates
        handle_conditional_updates
        update_admin_email_domain
        send_freddy_insights_metrics
        update_user_portal_mappings if ::Account.current&.multiple_portals_itsm_enabled? && !user.deleted?
        super
      end

      def update_user_portal_mappings
        SidekiqWorker.enqueue_in(::User::PORTAL_ACCESS_SYNC_DELAY, UserPortalSyncWorker, { user_id: user.id })
      end

      def send_freddy_insights_metrics
        begin
          SidekiqWorker.enqueue(FreddyInsights::Handlers::UserStateChangeHandler, {
            user_id: user&.id,
            agent_change: user&.saved_change_to_helpdesk_agent,
            params: @params
          })
        rescue => e
          Rails.logger.error("Error enqueueing UserStateHandler: #{e.message}")
          NewRelic::Agent.notice_error(e)
        end
      end

      def clear_redis_for_agent
        return unless user.helpdesk_agent_changed? && !user.agent?
        user.agent_groups.each do |ag|
          group = ag.group
          group.remove_agent_from_round_robin(user.id) if group.round_robin_enabled?
        end
      end

      def load_record
        return args[:user_obj] if args[:user_obj]
        return @account.all_users_including_guest.find(args[:user_id]) if args[:user_id]
        return @account.user_emails.user_for_email(args[:user_email]) if args[:user_email]
      end

      def update_fid_fields?
        account.freshid_org_v2_enabled? && params.present? && can_update_freshid_fields? && !user.deleted? && !user.create_fid_user_on_update?
      end

      def can_update_freshid_fields?
        options(:can_update_freshid_fields).nil? ? true : options(:can_update_freshid_fields)
      end


      private

      def perform_user_updates
        user.collect_saved_changes
        user.update_agent_caches
        user.update_application_user if user.name_or_email_changed
      end

      def handle_conditional_updates
        update_freshid_and_quests
        handle_subscriptions_and_analytics
        handle_additional_updates
        handle_activation_and_indexes
      end

      # For an ITSM account, this callback does nothing
      # For an MSP account, this callback does the following:
      # When the user is an agent and is a play god admin, and the new email domain is different from the previous email domain,
      #     - The new email domain is added to the redis set of admin email domains
      #     - The old email domain is removed from the redis set of admin email domains
      def update_admin_email_domain
        WorkspaceStrategies::Helpers::User.fetch('update_admin_email_domain', user)
      end

      def update_freshid_and_quests
        user.update_freshid_user_type if user.can_update_freshid_user_type?
        user.clear_quest_cache if user.saved_change_to_language?
      end

      def handle_subscriptions_and_analytics
        user.subscribe_event_update if user.allow_api_webhook?
        user.handle_analytics_callbacks if user.helpdesk_agent_changed? || user.helpdesk_agent_updated?
      end

      def handle_activation_and_indexes
        if user.freshid_agent_not_org_account_admin? && user.converted_to_agent_or_email_updated?
          activation_portal = ::PortalSelector.resolve_accessible(user).portal if ::Account.current&.multiple_portals_itsm_enabled?
          user.enqueue_activation_email(nil, activation_portal)
        end
        user.destroy_es_index_on_user_forgot if user.forgotten?
      end

      def handle_additional_updates
        user.update_fm_lead if user.is_verified
        user.remove_fr_pm_license if user.can_remove_fr_license?
        user.update_ocs_user if user.ocs_in_sync?
        user.update_dept_head_priv_in_sandbox
      end

      def generate_customer_privileges?
        options(:generate_customer_privileges)
      end

      def create_default_work_load_configs
        return unless user.safe_send(:converted_to_agent?) && Users::WorkloadConfigUtility.seed_default_workload_config?
        Users::WorkloadConfigUtility.assign_default_load_configs(user: user)
      end

      def modify_workload_configs_params
        Users::WorkloadConfigUtility.modify_workload_configs_params(user: user, params: params)
      end
    end
  end
end

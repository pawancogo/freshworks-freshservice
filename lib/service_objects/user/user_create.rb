# frozen_string_literal: true
module ServiceObjects
  module User
    include Rails.application.routes.url_helpers

    class UserCreate < UserBaseService
      attr_reader :portal, :persistence_token_reset, :email_config, :portal_selection, :portal_access_error

      USER_FIELDS = [:first_name, :last_name, :helpdesk_agent, :department_head, :location_id, :extn, :reporting_manager_id, :work_schedule_id,
                    :name, :phone, :mobile, :external_id, :description, :job_title, :client_manager, :time_zone, :time_format, :import_id, :email, :language,
                    :address, :custom_field, :active, :deleted, :deleted_at, :blocked, :blocked_at, :created_from_email, :vip_user, :freshid, :through_im_sandbox,
                    :populate_config, :skip_user_activation_email, :support_sign_up, :user_role, :delta, :privileges_adv, :last_login_at, :current_login_at,
                    :last_login_ip, :current_login_ip, :login_count, :failed_login_count, :api_name, :ticket_workspace_head, :ticket_workspace_head_ids]

      def initialize(args)
        super
        @portal = args[:portal]
        @user = load_record
        @portal_selection = args[:portal_selection]
        build_user_params
      end

      def call
        begin
          ActiveRecord::Base.transaction do
            configure_field_params
            before_validate_actions
            validate_record
            validate_and_select_portal
            before_save_actions
            before_commit_actions
            rollback_transaction unless create_user
            after_save_actions
            rollback_transaction if check_user_errors
          end
          log_errors and return if check_user_errors || check_agent_errors
          after_commit_actions
          Rails.logger.info 'User successfully created via service object'
          return user
        rescue Exception => e
          Rails.logger.error "Exception while create the user via service obj => #{e.message} => #{e.backtrace.join("\n\t")}"
          user.errors.add(:base, I18n.t('activerecord.errors.messages.error_from_freshid'))  if user.errors.empty?
          log_errors
          return nil
        ensure
          revert_allow_save
        end
      end

      def before_commit_actions
        user.remove_duplicate_emails
        create_user_in_fid if user.freshid_v2_create_user?
        super
      end

      def after_commit_actions
        user.collect_saved_changes
        user.generate_portal_mapping!(portal) if ::Account.current&.multiple_portals_itsm_enabled?
        send_activation_email if !user.deleted? and user.email.present? && !user.skip_user_activation_email
        user.subscribe_event_create if user.allow_api_webhook?
        user.clear_agent_caches if user.agent?
        user.increase_user_counter
        super
      end

      private

      def validate_and_select_portal
        return portal if portal_selection.blank? || !::Account.current.multiple_portals_itsm_enabled?

        selection_args = portal_selection.merge(user: user).symbolize_keys
        selection_args[:workspace_id] ||= params&.dig(:workspace_users_attributes, :workspace_id)
        result = ::PortalSelector.call(**selection_args)

        if result.error
          user.errors.add(:base, result.error)
          @portal_access_error = result.error
          rollback_transaction
          return
        end

        @portal = result.portal if result.portal
        user.skip_user_activation_email = true if result.skip_email
      end

      def create_user
        return false unless save_record?
        return false if can_create_agent? && !create_agent
        true
      end

      def build_user_params
        return if args[:user_obj]
        assign_basic_attributes
        assign_workspace_users
        assign_department_and_roles
        assign_email_configuration
        assign_avatar_and_tags
        assign_authentication_tokens
        assign_load_configs
        handle_special_cases
        user.merge_preferences = params[:preferences] if params[:preferences]
        @persistence_token_reset = user.new_record?
      end

      private

      def assign_basic_attributes
        user.assign_attributes(params.slice(*USER_FIELDS))
        user.deleted = true if daemon_email?
        user.skip_freshid = true if user.deleted? || params[:skip_freshid]
        user.api_key_enabled = params[:api_key_enabled] if user.helpdesk_agent && params[:api_key_enabled]
        user.jit_user = params[:jit_user] if params.key?(:jit_user)
      end

      def assign_email_configuration
        @email_config = determine_email_config
      end

      def determine_email_config
        return params[:email_config] if params[:email_config]
        (!portal || portal.main_portal) ? account.primary_email_config : portal.primary_email_config
      end

      def assign_department_and_roles
        assign_department
        assign_roles_and_groups
      end

      def assign_department
        user.department_users.build(department_id: portal.department_id) if portal&.department_id
        user.department_users_attributes = params[:department_users_attributes] if params[:department_users_attributes]
      end

      def assign_workspace_users
        user.workspace_users_attributes = params[:workspace_users_attributes] if params[:workspace_users_attributes]
      end

      def assign_roles_and_groups
        user.user_roles_attributes = params[:user_roles_attributes] || []
        user.requester_group_ids = params[:requester_group_ids] if params[:requester_group_ids]
        user.ad_user_attributes = params[:ad_user_attributes] if params[:ad_user_attributes]
      end

      def assign_avatar_and_tags
        assign_avatar
        assign_tags
      end

      def assign_avatar
        user.avatar_data = params[:image_avatar_data].split(',')[1] if params.dig(:image_avatar_data)
        user.avatar_attributes = params[:avatar_attributes] unless params[:avatar_attributes].nil?
      end

      def assign_tags
        params[:tag_names] = params[:tags] unless params.include?(:tag_names)
        user.tag_names = params[:tag_names]
      end

      def assign_load_configs
        Users::WorkloadConfigUtility.assign_workload_configs(
          user: user,
          params: params
        )
      end

      def assign_authentication_tokens
        user.api_token = params[:api_token] if params[:through_im_sandbox] && params[:api_token]
        user.crypted_password = params[:crypted_password] if params[:crypted_password]
        user.password_salt = params[:password_salt] if params[:password_salt]
        user.persistence_token = params[:persistence_token] if params[:persistence_token]
        user.single_access_token = params[:single_access_token] if params[:single_access_token]
        user.perishable_token = params[:perishable_token] if params[:perishable_token]
      end

      def handle_special_cases
        user.user_emails_attributes = params[:user_emails_attributes] if params[:user_emails_attributes].present?
        build_fid_auth if params[:freshid_user_id]
      end

      def daemon_email?
        user.email.present? && user.email =~ /MAILER-DAEMON@(.+)/i
      end

      def send_activation_email
        return if user.primary_email.blank?

        user_portal = if ::Account.current&.multiple_portals_itsm_enabled?
          portal
        else
          WorkspaceStrategies::Helpers::Portal.fetch('user_portal', user, portal)
        end
        user.enqueue_activation_email(email_config, user_portal, { persistence_token_reset: persistence_token_reset })
      end

      def populate_ws_privileges
        return if user.customer_privileges_unchanged?
        global_workspace = account.workspaces.find_by(display_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        user.workspace_privileges.create({workspace_id: global_workspace.display_id}) if global_workspace && !user.workspace_privileges.exists?({workspace_id: global_workspace.display_id})
      end

      def load_record
        args[:user_obj] || @account.users.new
      end

      def save_record?
        user.allow_save = true
        args[:user_obj] ? user.save!(validate: should_perform_validation) : user.save_without_session_maintenance
      end

      def build_fid_auth
        user.build_freshid_authorization(uid: params[:freshid_user_id])
        user.freshid_user_id = params[:freshid_user_id]
        user.skip_freshid = true
      end

      def can_create_agent?
        user.helpdesk_agent && user.agent.blank? && args[:agent_obj].blank?
      end

      def generate_customer_privileges?
        true
      end
    end
  end
end

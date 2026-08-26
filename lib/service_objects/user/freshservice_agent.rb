# frozen_string_literal: true
require 'set'
module ServiceObjects
  module User
    class FreshserviceAgent
      SUPPORT_AGENT_LIMIT = 50
      ALLOWED_FS_SUPPORT_AGENT_EMAIL_DOMAIN = '@freshworks.com'
      def initialize(params)
        Thread.current[:is_freshservice_support_agent_create_flow] = true
        account_id = params["account_id"]
        raise ArgumentError, 'Account ID is missing in request.' if account_id.nil?
        account_id = account_id.to_i
        @email = params["email"]
        raise ArgumentError, 'Email is missing in request.' if @email.nil?
        @account = ::Account.fetch_by_id(account_id)
        @account.make_current
      end

      def call
        begin
          ActiveRecord::Base.transaction do
            validate_fw_agent_creation_checks
            create_fw_agent
            workspace_ids = create_user_roles
            Rails.logger.info "Workspace IDs: #{workspace_ids.inspect}"
            map_workspace(workspace_ids)
            send_notification
          end
          Rails.logger.info "User successfully created via service object with email: #{@user.email}"
          { status: 'success', message: "#{@email} Freshservice Support Agent Activated." }
        rescue Exception => e
          Rails.logger.error "Exception while creating freshservice support agent => #{e.message} => #{e.backtrace.join("\n\t")}"
          { status: 'error', message: "Exception while creating freshservice support agent.=> #{e.message}" }
        ensure
          ::Account.reset_current_account
          ::User.reset_current_user
          Thread.current[:is_freshservice_support_agent_create_flow] = nil
        end
      end

      private

      def validate_fw_agent_creation_checks
        begin
          check_feature_enable
          check_configuration_enable
          check_email_domain
          check_support_agent_limit
          check_if_existing_user
        rescue RuntimeError => e
          raise e
        end
      end

      def create_user_roles
        account_wide_role_ids = fetch_account_wide_role_ids
        workspace_ids = fetch_workspace_ids
        workspace_wide_role_ids = fetch_workspace_wide_role_ids

        @params ||= {}
        @params[:user_attributes] ||= {}
        @params[:user_attributes][:user_roles_attributes] = []
        Rails.logger.info "workspace_wide_role_ids from DB - #{workspace_wide_role_ids}"

        account_wide_workspaces_ids = create_account_wide_roles(account_wide_role_ids)
        create_workspace_wide_roles(workspace_ids, workspace_wide_role_ids)
        Rails.logger.info "Combined workspace IDs: #{(workspace_ids | account_wide_workspaces_ids).inspect}"
        workspace_ids | account_wide_workspaces_ids
      rescue => e
        Rails.logger.error "Error creating account wide roles: #{e.message}"
        raise e
      end

      def fetch_account_wide_role_ids
        @account.freshworks_support&.account_wide_role_ids || []
      end

      def fetch_workspace_ids
        @account.freshworks_support&.workspace_ids || []
      end

      def fetch_workspace_wide_role_ids
        @account.freshworks_support&.workspace_wide_role_ids || []
      end

      def create_account_wide_roles(account_wide_role_ids)
        workspace_ids_set = Set.new
        begin
          roles = @account.roles_from_cache.select { |role| account_wide_role_ids.include?(role.id) }
          roles.each do |role|
            workspace_id = role.admin_role? ? Workspace::GLOBAL_WORKSPACE_DISPLAY_ID : Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
            workspace_ids_set.add(workspace_id)
            role_attributes = { "role_id" => role.id, "scope" => 0, "group_id" => nil, "workspace_id" => workspace_id }
            @params ||= {}
            @params[:user_attributes] ||= {}
            @params[:user_attributes][:user_roles_attributes] ||= []
            @params[:user_attributes][:user_roles_attributes] << RoleAssignmentService::Create.new({role_hash: role_attributes, user_obj: @user}).call
          end
          Rails.logger.info "Workspace IDs Set: #{workspace_ids_set.inspect}, Workspace IDs Set to array - #{workspace_ids_set.to_a}"
          workspace_ids_set.to_a
        rescue => e
          Rails.logger.error "Error in create_account_wide_roles: #{e.message}"
          raise RuntimeError, "Failed to create account-wide roles: #{e.message}"
        end
      end

      def create_workspace_wide_roles(workspace_ids, workspace_wide_role_ids)
        begin
          workspace_ids.each do |workspace_id|
            workspace_wide_role_ids.each do |role_id|
              role_attributes = { "role_id" => role_id, "scope" => 0, "group_id" => nil, "workspace_id" => workspace_id }
              @params ||= {}
              @params[:user_attributes] ||= {}
              @params[:user_attributes][:user_roles_attributes] ||= []
              @params[:user_attributes][:user_roles_attributes] << RoleAssignmentService::Create.new({role_hash: role_attributes, user_obj: @user}).call
            end
          end
        rescue => e
          Rails.logger.error "Error in create_workspace_wide_roles: #{e.message}"
          raise RuntimeError, "Failed to create workspace-wide roles: #{e.message}"
        end
      end

      def check_feature_enable
        raise RuntimeError, 'Freshservice Agent feature is not enabled for this account.' unless @account.er_fw_support_mode?
        end

      def check_configuration_enable
        raise RuntimeError, 'Freshworks support configuration is not active for this account.' unless @account.freshworks_support&.active?
        end

      def check_email_domain
        raise RuntimeError, "Email must belong to the #{ALLOWED_FS_SUPPORT_AGENT_EMAIL_DOMAIN} domain." unless @email.end_with?(ALLOWED_FS_SUPPORT_AGENT_EMAIL_DOMAIN)
      end

      def check_support_agent_limit
        support_agent_count = @account.full_time_fs_support_agents.count
        raise RuntimeError, 'Cannot create more than 50 support agents for this account.' if support_agent_count >= SUPPORT_AGENT_LIMIT
      end

      def check_if_existing_user
        @user = fetch_user(@email)
        raise RuntimeError, "User with email #{@email} already exists." if @user.present?
      end

      def map_workspace(workspace_ids)
        Rails.logger.info "Mapping workspaces for user: #{@user.email} with workspace_ids: #{workspace_ids.inspect}"
        workspace_ids.each do |workspace_id|
          workspace_priv = WorkspacePrivilege.find_or_initialize_by(user_id: @user.id, workspace_id: workspace_id)
          if workspace_priv.save
            Rails.logger.info "WorkspacePrivilege created successfully for user_id: #{@user.id}, workspace_id: #{workspace_id}"
          else
            Rails.logger.error "Failed to create WorkspacePrivilege: #{workspace_priv.errors.full_messages.join(', ')}"
            raise RuntimeError, "Failed to create WorkspacePrivilege: #{workspace_priv.errors.full_messages.join(', ')}"
          end
        end
      end

      def fetch_user(email)
        user_email = @account.user_emails.find_by(email: email)
        @account.all_users.find_by(id: user_email.user_id) unless user_email.nil?
      end

      def create_fw_agent
        new_user = {
          email: @email,
          first_name: @email.split('@')[0].capitalize,
          skip_user_activation_email: true,
          active: true,
          helpdesk_agent: true
        }
        agent_params = {
          occasional: false,
          license_type:  :it_agent,
          agent_type: ::Agent.agent_types[:fs_support],
          skip_agent_create_admin_email: true
        }
        @user = UserCreateService.new({user_params: new_user, agent_params: agent_params}).call
        raise RuntimeError, 'User creation failed.' unless @user
      end

      def send_notification
        # to Admins
        @user.agent.support_agent_create_notification_to_admins(@user, build_params_for_email_notification)
        # to Agent
        @user.agent.support_agent_create_notification_to_agent(@user, build_params_for_email_notification)
      end

      def build_params_for_email_notification
        {
          agent_email: @email,
          access_till_date: @account.freshworks_support&.access_end_date&.strftime('%d-%m-%Y'),
          access_till_time: @account.freshworks_support&.access_end_date&.strftime('%H:%M'),
          agent_name: @email.split('@')[0].capitalize,
          agents_url: @account.full_domain_url + "/agents",
        }
      end
    end
  end
end

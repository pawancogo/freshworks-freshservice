# frozen_string_literal: true

# Helpers for +spec/integration/portal/portal_audit_log_central_push_spec.rb+ — FreshPipe payloads,
# portal API JSON bodies, and multi-admin setup for actor audit (TC-61812337).
module Integration
  module Portal
    module PortalAuditLogCentralPushHelper
      # Use +Integration::Portal::PortalAuditLogCentralPushHelper::…+ from +it+ blocks; +include+ does not put these in lexical const scope.
      TRUSTED_LOCALHOST_IP_RANGE = { start_ip: '127.0.0.1', end_ip: '127.0.0.1' }.freeze
      DEFAULT_CLIENT_IP = '127.0.0.1'

      def stub_turbo_assets_request_path!
        allow_any_instance_of(Middleware::TurboAssets).to receive(:call).and_wrap_original do |original, env|
          env['REQUEST_PATH'] ||= env['PATH_INFO'].to_s if env['REQUEST_PATH'].nil?
          original.call(env)
        end
      end

      def global_workspace_id
        Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      def primary_workspace_id
        Workspace::Constants::PRIMARY_WORKSPACE_DISPLAY_ID
      end

      def portal_all_workspaces_mapping
        {
          mapped_workspaces: ::Portal::Constants::MAPPED_WORKSPACES_ALL,
          workspace_display_ids: [global_workspace_id]
        }
      end

      # Default private API body: “all workspaces” mapping plus given +portal+ keys (e.g. +name+, +description+).
      def portal_patch_json(**portal_fields)
        { portal: portal_all_workspaces_mapping.merge(portal_fields) }
      end

      def fresh_pipe_env_params(env)
        env.deep_symbolize_keys[:params]
      end

      def fresh_pipe_model_changes(params)
        mc = params.dig(:central_changes, :model_changes)
        return {} if mc.nil?

        mc.respond_to?(:symbolize_keys) ? mc.symbolize_keys : mc
      end

      # @param payload_type [String, nil] when nil, do not filter by +payload_type+ (e.g. mapping-only Portal payloads).
      def find_fresh_pipe_portal_env(payloads, payload_type: 'portal_update')
        payloads.find do |env|
          params = fresh_pipe_env_params(env)
          next unless params[:class_name].to_s == 'Portal'
          next if !payload_type.nil? && params[:payload_type].to_s != payload_type.to_s

          mc = fresh_pipe_model_changes(params)
          yield(params, mc)
        end
      end

      def account_with_whitelisted_ips_enabled
        make_account_current do |acc|
          acc.features.whitelisted_ips.create unless acc.features_included?(:whitelisted_ips)
          acc.clear_account_features_cache
        end
      end

      def create_active_legal_workspace!(account, name:)
        account.workspaces.create!(
          name: name,
          account_id: account.id,
          state: Workspace::WORKSPACE_STATE[:active],
          template_type: Workspace::TEMPLATE_TYPE[:legal]
        )
      end

      # Second agent with Account Admin on every workspace (including global). See portal_audit_log_central_push_spec.
      def create_portal_audit_user_b!(account: Account.current)
        stub_portal_audit_user_b_api_flags!
        admin_role = account.roles.account_admin_role
        raise 'Account Admin role missing for portal audit User B setup' if admin_role.blank?

        user_b = create_portal_audit_user_b_user!(account)
        assign_account_admin_on_active_workspaces!(user_b, account, admin_role)
        user_b.clear_cache
        user_b
      end

      private

      def stub_portal_audit_user_b_api_flags!
        allow_any_instance_of(Account).to receive(:er_rbac_fid_read_api?).and_return(false)
        allow(WorkspaceStrategies::Helpers::Workspace).to receive(:fetch).with('can_manage_workspace?').and_return(true)
      end

      def create_portal_audit_user_b_user!(account)
        user_b = create(:user,
          account: account,
          name: 'Portal Audit User B',
          email: "portal-audit-b-#{SecureRandom.hex(4)}@example.com",
          helpdesk_agent: true,
          skip_user_activation_email: true)
        create(:agent, user: user_b) if user_b.agent.blank?
        user_b
      end

      def assign_account_admin_on_active_workspaces!(user_b, account, admin_role)
        privilege_actor = account.system_user_from_cache || User.find_by!(account_id: account.id, email: 'sample@freshservice.com')
        previous_user_current = User.current
        User.current = privilege_actor
        begin
          account.workspaces.each do |workspace|
            next if workspace.state == Workspace::ARCHIVED_STATE

            grant_account_admin_workspace_privileges!(user_b, workspace, admin_role)
          end
        ensure
          User.current = previous_user_current
        end
      end

      def grant_account_admin_workspace_privileges!(user_b, workspace, admin_role)
        user_b.user_roles.create!(
          role_id: admin_role.id,
          workspace_id: workspace.display_id,
          scope: User::SCOPE_MAPPING_BY_TOKEN['entire_helpdesk'],
          group_id: nil
        )
        ws_privilege = user_b.workspace_privileges.find_or_create_by!(workspace_id: workspace.display_id)
        ws_privilege.populate_privileges_and_scopes
        ws_privilege.assign_attributes(privileges_adv: ws_privilege.privileges_adv.deep_dup)
        ws_privilege.save!
      end
    end
  end
end

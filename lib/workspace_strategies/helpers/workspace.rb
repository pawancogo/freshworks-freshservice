# frozen_string_literal: true

module WorkspaceStrategies
  module Helpers
    module Workspace
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self
      include WorkspaceHelper

      private

      def allowed_keys
        @allowed_keys ||= %i[create_new_client_button show_client_icon? can_manage_workspace? additional_deletable_models send_ws_notification sync_ws_fid? workspace_type add_dependecy_check_signup? blocked_workspace? fetch_default_workspace default_admin_workspace es_search_supported? show_shared_fields? get_client].freeze
      end

      # Append the new client button to the header for MSP account
      # @param headers [Array] Header items, lists the buttons that needs to be shown in the header
      # @param item_html [String] HTML content for the new client button
      def msp_create_new_client_button(headers, item_html)
        headers << %(
          <li>
            <a href="/a/clients/new" title="#{I18n.t('clients.create_a_client')}">
                <div class="nav_new_icon_container">
                  <i class="i-create_client"></i>
                </div>
                #{item_html}
              </a>
          </li>
        )
      end

      # Does not append the new client button to the header for ITSM account
      # @param headers [Array] List of header items
      # @param item_html [String] HTML content for the new client button
      def itsm_create_new_client_button(_headers, _item_html)
        nil
      end

      # Show the client icon for MSP account
      # @return [Boolean] true if the client icon should be shown, false otherwise
      def msp_show_client_icon?
        ::User.current.user_workspaces(:view_workspace).present?
      end

      # Does not show the client icon for ITSM account
      # @return [Boolean] false
      def itsm_show_client_icon?
        false
      end

      def msp_can_manage_workspace?
        ::User.current.privilege?(:admin_tasks, nil, options: { account_level_access: true }) || ::User.current.privilege?(:manage_workspace)
      end

      def itsm_can_manage_workspace?
        ::User.current.privilege?(:admin_tasks, nil, options: { account_level_access: true })
      end

      # Sync workspaces to FreshID - MSP
      # @return [Boolean] true
      def msp_sync_ws_fid?
        true
      end

      # Sync workspaces to FreshID - ITSM
      # @return [Boolean] true if the ws to be syncd(controlled via Redis key) to FreshID, false otherwise
      def itsm_sync_ws_fid?
        BaseRedis.get_key(Redis::RedisKeys::AMS_ITSM_WS_SYNC_DISABLED) != 'true'
      end

      # Type of workspace - MSP
      def msp_workspace_type
        ::Workspace::MSP_WORKSPACE_TYPE
      end

      # Type of workspace - MSP
      def itsm_workspace_type
        ::Workspace::ESM_WORKSPACE_TYPE
      end

      def msp_additional_deletable_models
        @msp_additional_deletable_models ||= %w(Itil::Department Cmdb::Location Itil::RequesterGroup)
      end

      def itsm_additional_deletable_models
        @itsm_additional_deletable_models ||= []
      end

      def itsm_send_ws_notification(admin_users, workspace)
        admin_users.each { |user| deliver_ws_notification(:workspace_deleted, workspace, ::User.current, user, Account.current.workspaces_from_cache_by_display_ids[::Workspace.primary_workspace_display_id].primary_email_config) }
      end

      def msp_send_ws_notification(_admin_users, _workspace)
        nil
      end

      def itsm_es_search_supported?
        # Although recently created Workspaces are being indexed in cloud engineering, indexing of existing customer data isn't done yet.
        # So at the moment, it is kept as false. In future when the indexing is done for all existing accounts, this flag can be removed.
        false
      end

      def msp_es_search_supported?
        true
      end

      def msp_fetch_default_workspace(workspaces)
        if Account.current.msp_client_acl?
          workspaces.detect { |ws| ws.template_type.eql?(::Workspace::TEMPLATE_TYPE[:global]) } || workspaces.detect { |ws| !ws.primary.eql?(true) }
        else
          workspaces.detect { |ws| ws.template_type.eql?(::Workspace::TEMPLATE_TYPE[:global]) } || workspaces.first
        end
      end

      def itsm_fetch_default_workspace(workspaces)
        workspaces.detect { |ws| ws.primary.eql?(true) || ws.template_type.eql?(::Workspace::TEMPLATE_TYPE[:global]) } || workspaces.first
      end

      def msp_default_admin_workspace
        ::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      end

      # Returning nil here so we can call super from the callee method and
      # that will take care of setting admin_workspace based on permissions for esm
      def itsm_default_admin_workspace
        nil
      end

      def itsm_add_dependecy_check_signup?
        false
      end

      def msp_add_dependecy_check_signup?
        true
      end

      def itsm_blocked_workspace?(_module_name)
        nil
      end

      def msp_blocked_workspace?(_module_name)
        ::Workspace.current&.default_client?
      end

      # Shows shared section in form fields ITSM account
      # @return [Boolean] true
      def itsm_show_shared_fields?
        true
      end

      # Hides shared section in form fields MSP account
      # @return [Boolean] false
      def msp_show_shared_fields?
        false
      end

      def itsm_get_client(workspace)
        workspace
      end

      def msp_get_client(workspace)
        ::Client.find_by(display_id: workspace.display_id)
      end
    end
  end
end

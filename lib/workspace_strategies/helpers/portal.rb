# frozen_string_literal: true
module WorkspaceStrategies
  module Helpers
    module Portal
      extend FreshserviceSdk::WorkspaceStrategies::Helpers::Base
      extend self

      private

      def allowed_keys
        @allowed_keys ||= %i[url default_portal portal_workspace_mapping sync_portal_to_fid host target_portal user_portal cdn_logo_url cdn_favicon_url allow_to_login multiple_portals_flag_enabled multiple_portals_feature_check default_portal_attributes cleanup_existing_workspace_mappings portals_json add_default_ws_mapping add_default_login_config passed_workspaces_query add_user_mapping_type update_workspace_mapping_in_fid restrict_workspace_ids_to_portal portal_choices].freeze
      end

      def msp_url(portal = nil)
        msp_default_portal&.full_url
      end

      def itsm_url(portal = nil)
        portal&.full_url || itsm_default_portal.full_url
      end

      # Client.msp_client_portal can be cleaned up post member workspace mapping for agent is introduced
      def msp_default_portal
        (::User.current && ::User.current.member_workspaces.first&.portal) || Client.msp_client_portal
      end

      def itsm_default_portal
        ::Portal.current || Account.current.main_portal_from_cache
      end

      def itsm_portal_workspace_mapping(body, map_product_workspace_ids = [], unmap_product_workspace_ids = [])
        body
      end

      def msp_portal_workspace_mapping(body, map_product_workspace_ids = [], unmap_product_workspace_ids = [])
        body['map_product_workspace_ids'] = map_product_workspace_ids.map(&:to_s) if map_product_workspace_ids.present?
        body['unmap_product_workspace_ids'] = unmap_product_workspace_ids.map(&:to_s) if unmap_product_workspace_ids.present?
        body
      end

      def itsm_update_workspace_mapping_in_fid(portal) nil; end

      def msp_update_workspace_mapping_in_fid(portal)
        Rails.logger.info("msp_update_workspace_mapping_in_fid start")
        Rails.logger.info("portal.freshid_phase3_check? : #{portal.freshid_phase3_check?}")
        Rails.logger.info("portal.update_freshid_check?? : #{portal.update_freshid_check?}")
        portal.freshid_portal_api('update_workspace_mapping') if portal.freshid_phase3_check? && portal.update_freshid_check?
      end

      def itsm_sync_portal_to_fid(main_portal, account, skip_sync)
        return false if skip_sync

        msp_enabled = account.msp_enabled? || account.multi_account_msp_enabled?
        return true unless msp_enabled

        account.freshid_phase3_enabled?
      end

      def msp_sync_portal_to_fid(main_portal, account, skip_sync)
        !skip_sync
      end

      def itsm_target_portal(portal)
        if ::Account.current.multiple_portals_itsm_enabled?
          construct_portal_url(portal)
        else
          nil
        end
      end

      def construct_portal_url(portal)
        return nil unless portal && (portal.portal_url || portal.main_portal?)

        schema = (Rails.env.test? || Rails.env.development?) ? 'http://' : 'https://'
        url = portal.main_portal? ? portal.account.full_domain : portal.portal_url
        schema + url
      end

      def msp_target_portal(portal)
        construct_portal_url(portal)
      end

      def itsm_user_portal(user, portal)
        portal
      end

      def msp_user_portal(user , portal)
        user.member_workspaces.first&.portal || portal
      end

      def itsm_cdn_logo_url
        AssetHelper.cdn_url("logos/misc/logo.svg")
      end

      def msp_cdn_logo_url
        AssetHelper.cdn_url("logos/misc/logo-msp.svg")
      end

      def itsm_cdn_favicon_url
        AssetHelper.cdn_url("logos/misc/favicon.ico")
      end

      def msp_cdn_favicon_url
        AssetHelper.cdn_url("logos/misc/favicon-msp.ico")
      end

      def msp_host
        msp_default_portal&.host
      end

      def itsm_host
        nil
      end

      def msp_allow_to_login(portal, user)
        return false unless portal && user

        # We skip the portal check for MSP cloud type accounts for the signup users directly access the FS on signup,
        # Since workspace sync to FID will be done in BG.
        return true if BaseRedis.key_exists?(Redis::RedisKeys.key(:er_signup_complete_suppress_target_portal, Account.current.id))

        workspace_ids = fetch_workspace_ids(portal)
        return false unless workspace_ids

        result = workspace_member?(user, workspace_ids)
        workspace = find_workspace(user, workspace_ids)
        return false unless workspace

        result &&= workspace.active?
        result &&= email_domain_matches?(workspace, user)

        result
      end

      def msp_add_default_ws_mapping(**unused_kwargs) nil; end

      def itsm_add_default_ws_mapping(portal:)
        return if portal.workspace_shared_settings.any?
        portal.add_workspace(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
      end

      def msp_add_default_login_config(**unused_kwargs) nil; end

      def itsm_add_default_login_config(portal:)
        return if ::Portal::LoginConfig.exists?(portal_id: portal.id, account_id: portal.account_id)
        ::Portal::LoginConfig.create!(
          portal_id: portal.id,
          account_id: portal.account_id,
          login_type: ::Portal::LoginConfig::DEFAULT_LOGIN_TYPE
        )
      end

      def msp_portals_json(scoper:, options: {})
        portals_list = portals(scoper, options[:page], options[:per_page])
        PortalBlueprint.render_as_json(portals_list, view: :private_api_view_msp, root: :portals, meta: portals_meta(portals_list, options[:query]))
      end

      def itsm_portals_json(scoper:, options: {})
        msp_portals_json(scoper:, options:) if Account.current.msp_enabled?
        PortalBlueprint.render_as_json(portals_v2(scoper), view: :private_api_view_itsm, root: :portals)
      end

      def portals(scoper, page, per_page)
        scoper.includes(:logo, :department).order(main_portal: :desc, name: :asc).paginate(page: page, per_page: per_page)
      end

      def portals_v2(scoper)
        scoper.includes(:logo, :whitelisted_ip, :login_config).order(main_portal: :desc, name: :asc)
      end

      def unmapped_workspaces(query)
        Account.current.workspaces.left_joins(:workspace_shared_settings)
                       .where('LOWER(workspaces.name) LIKE ?', "%#{ActiveRecord::Base.sanitize_sql_like(query)}%")
                       .where('workspace_shared_settings.id IS NULL OR workspace_shared_settings.setting_type_id != ?', WorkspaceSharedSetting::SETTING_MODEL_MAP[Portal])
                       .where.not(display_id: ::Workspace::PRIMARY_WORKSPACE_DISPLAY_ID)
      end

      def unmapped_workspaces_meta(query)
        {
          unmapped_workspaces: unmapped_workspaces(query).size,
        }
      end
      def portals_meta(portals_list, query)
        return base_portals_meta(portals_list).merge(unmapped_workspaces_meta(query)) if query.present?
        base_portals_meta(portals_list)
      end

      def base_portals_meta(portals_list)
        PaginationBlueprint.api_search(collection: portals_list)
      end

      def fetch_workspace_ids(portal)
        portal.workspaces.pluck(:display_id).presence
      end

      def workspace_member?(user, workspace_ids)
        user.member_workspaces.where(display_id: workspace_ids).exists?
      end

      def find_workspace(user, workspace_ids)
        user.member_workspaces.find_by(display_id: workspace_ids)
      end

      def email_domain_matches?(workspace, user)
        workspace.email_domains.blank? || workspace.email_domains.include?(user.email.split('@').last)
      end

      def itsm_allow_to_login(portal, user)
        true
      end

      def itsm_multiple_portals_flag_enabled(account)
        account.esm_multiple_portals_itsm? && !Account.current.msp_enabled?
      end

      def msp_multiple_portals_flag_enabled(account)
        account.mee_multiple_portals_erm?
      end

      def msp_default_portal_attributes(account = nil, params = nil)
        ::Portal::DEFAULT_ATTRIBUTES
      end

      def itsm_request_for_change_enabled?(params)
        return true unless params.dig(:portal, :mapped_workspaces) == ::Portal::Constants::MAPPED_WORKSPACES_SPECIFIC
        params.dig(:portal, :workspace_display_ids).any? { |id| ::Account.current.workspaces_from_cache_by_display_ids[id.to_i]&.it_like_template? }
      end

      def itsm_default_portal_attributes(account, params)
        return {} if params.dig(:portal, :configs).present?

        ::Portal::DEFAULT_ITSM_PORTAL_CONFIG_ATTRIBUTES.deep_merge(
          configs: itsm_request_for_change_enabled?(params).then do |enabled|
            { request_for_change: enabled }.merge(enabled ? { change_request_group_ids: account.change_request_group_ids } : {})
          end
        )
      end

      # MSP: One workspace can only map to ONE portal (remove ALL mappings from other portals)
      def msp_cleanup_existing_workspace_mappings(portal, workspace_ids, _to_delete)
        return if workspace_ids.blank?
        portal.remove_existing_shared_settings(workspace_ids)
      end

      def itsm_cleanup_existing_workspace_mappings(portal, mapped_workspace_display_ids, unmapped_workspace_display_ids)
        return unless Account.current.esm_multiple_portals_itsm?
        return if unmapped_workspace_display_ids.blank?
        unmapped_workspace_display_ids = all_workspace_ids - mapped_workspace_display_ids if unmapped_workspace_display_ids.include?(::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
        folder_ids = portal.solution_folders.roots.where(workspace_id: unmapped_workspace_display_ids, portal_access_mode: :specific).distinct.ids
        return if folder_ids.blank?
        portal.folder_accesses.where(visible_id: folder_ids).destroy_all
        Current::SidekiqPayloadToS3.enable_sidekiq_payload_to_s3! if folder_ids.size > ::Portal::SIDEKIQ_PAYLOAD_FOLDER_ID_LIMIT
        SidekiqWorker.enqueue(::Solution::Folder::UnmapPortalWorker, { folder_ids: folder_ids })
      end

      def all_workspace_ids
        Account.current.workspaces_from_cache_by_display_ids.keys - [::Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
      end

      # ITSM: Use visible scope to exclude archived and global workspaces
      # visible scope excludes: global (template_type) and archived (state)
      # It includes: draft, active, and inactive workspaces
      def itsm_passed_workspaces_query(account, workspace_ids)
        account.workspaces.where(display_id: workspace_ids).visible
      end

      # MSP: No special filtering needed
      def msp_passed_workspaces_query(account, workspace_ids)
        account.workspaces.where(display_id: workspace_ids)
      end

      # ITSM: Restrict workspace ids to current portal's scopable workspace ids
      def itsm_restrict_workspace_ids_to_portal(workspace_ids)
        return workspace_ids unless Account.current.esm_multiple_portals_itsm?
        return workspace_ids if Account.current.msp_enabled?

        portal = ::Portal.current_or_main
        return workspace_ids if portal.all_workspaces_mapped?

        portal_workspace_ids = portal.workspace_display_ids
        return [-1] if portal_workspace_ids.nil?

        workspace_ids & portal_workspace_ids
      end

      # MSP: No portal-based restriction; return as-is
      def msp_restrict_workspace_ids_to_portal(workspace_ids)
        workspace_ids
      end

      def msp_add_user_mapping_type(body, login_config = nil)
        body
      end

      def itsm_add_user_mapping_type(body, login_config = nil)
        body['user_portal_mapping_type'] = ::Portal::LoginConfig::FRESHID_TYPE_MAP[login_config.login_type] if login_config.present?
      end

      def msp_portal_choices
        ::Account.current.portals.pluck(:id, :name).to_h.stringify_keys
      end

      def itsm_portal_choices
        ::Va::ItsmPortalChoicePairs.pluck_pairs.to_h.stringify_keys
      end
    end
  end
end

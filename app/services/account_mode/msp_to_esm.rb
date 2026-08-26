# frozen_string_literal: true

module AccountMode
  class MspToEsm < ApplicationService
    include AccountMode::PortalLoginConfigHelper
    include AccountMode::AccountModeHelper

    def initialize(account)
      @account = account
    end

    attr_reader :account

    def call
      account.make_current
      return unless account.multiple_portals_feature_enabled?
      extend_max_workspaces_limit!
      setup_esm_portal!
      SidekiqWorker.enqueue(CategoryFolderPortalVisibilityWorker, { account_id: account.id })
    end

    def precheck
      count = account.portals.count
      allowed = count <= Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX
      build_msp_to_esm_portal_limit_precheck(allowed: allowed, count: count)
    end

    private

    def extend_max_workspaces_limit!
      portal_count = account.portals.count
      return unless portal_count > Workspace::WORKSPACE_LIMIT && portal_count <= Workspace::MSP_TO_ITSM_PORTAL_HARD_MAX
      account.account_additional_settings.update_additional_settings({ max_workspaces_limit: Workspace::MSP_TO_ITSM_EXTENDED_WORKSPACE_LIMIT })
    end

    def setup_esm_portal!
      # Main portal whitelisted ip may be disabled and no entry in whitelisted ips table
      main_portal_whitelisted_ip = account.main_portal_from_cache&.whitelisted_ip
      account.portals.find_each do |portal|
        # Assign default workspace to portals
        portal.workspaces = [Workspace::GLOBAL_WORKSPACE_DISPLAY_ID]
        migrate_whitelisted_ip(portal, main_portal_whitelisted_ip) if main_portal_whitelisted_ip&.enabled?
        # login config for default portal who can access can be all or specific
        migrate_login_config(portal)
      end
    end

    def migrate_login_config(portal)
      company_id = portal.department_id
      # Default portal company id optional
      return if company_id.blank?
      new_login_configs = build_itsm_login_config(company_id)
      if portal.login_config.present?
        portal.login_config.update!(login_type: :specific, login_configs: new_login_configs)
      else
        portal.create_login_config!(account: account, login_type: :specific, login_configs: new_login_configs)
      end
    end

    def migrate_whitelisted_ip(portal, whitelisted_ip_source)
      return if portal.main_portal?
      attrs = { enabled: whitelisted_ip_source.enabled, ip_ranges: whitelisted_ip_source.ip_ranges, applies_only_to_agents: whitelisted_ip_source.applies_only_to_agents }
      wip = portal.build_whitelisted_ip(attrs)
      # enabled check is redundant here, Added for extra guardrail
      wip.load_ip_info(validation_ip_for_whitelisted_ip(whitelisted_ip_source)) if whitelisted_ip_source.enabled? && whitelisted_ip_source.ip_ranges.present?
      wip.save
    end

    # No request IP during migration; enabled WhitelistedIp validates current_ip_present_in_range? after load_ip_info.
    # Use an address inside the copied ranges (first start_ip) so save can succeed.
    def validation_ip_for_whitelisted_ip(whitelisted_ip_source)
      first_range = whitelisted_ip_source.ip_ranges.first
      first_range&.dig('start_ip') || first_range&.dig(:start_ip) || '127.0.0.1'
    end
  end
end

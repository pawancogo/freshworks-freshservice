module Freshid::V2::MspUtil
  include Freshid::ControllerMethods
  # Used to select the shard of the account_id given
  def fetch_fsaccount(account_id)
    begin
      Sharding.admin_select_shard_of(account_id) do
        account = Freshid.account_class.find(account_id).make_current
        yield (account)
      end
    rescue Exception => e
      log_error(e, account_id: account_id)
      NewRelic::Agent.notice_error(e, description: 'Error while selecting shard for freshid entrypoint event consumption')
    ensure
      Freshid.account_class.reset_current_account
    end
  end

  # Main and sub portal which are related to the account are updated
  def update_portals(params)
    portal_ids = []
    account_ids = get_accountids
    unless params[:entrypoint][:accounts].nil?
      params[:entrypoint][:accounts].each do |freshid_account|
        next unless freshid_account[:product_id].eql? FRESHID_V2_PRODUCT_ID
        portal_ids << update_portal_preferences(true, params, freshid_account[:id], freshid_account, account_ids)
      end
    end
    unless params[:entrypoint][:portals].nil?
      params[:entrypoint][:portals].each do |freshid_portal|
        portal_ids << update_portal_preferences(false, params, freshid_portal[:account_id], freshid_portal, account_ids)
      end
    end
    portal_ids
  end

  def update_default_sso_for_portals(params)
    auth_module = params.dig(:authentication_module)
    organisation = Organisation.find_by(org_uid: auth_module.dig(:organisation_id))
    msp_org_accounts = organisation.org_accounts
    msp_org_accounts.each do |msp_org_account|
      fetch_fsaccount(msp_org_account.account_id) do |msp_account|
        msp_account.portals.each do |portal|
          auth_module[:enable] = false
          update_default_sso(portal, auth_module) if portal.default_sso.present? && portal.default_sso&.dig('id').eql?(auth_module&.dig(:id))
          configs = fetch_authconfig_from_org(portal)
          if configs.present?
            more_sso_configured = portal.check_more_sso_configured_for_portal(configs)
            portal.update_sso_configured_details(more_sso_configured)
          end
        end if msp_account.freshid_org_v2_enabled?
      end
    end
  end

  def update_mig_status_for_default_entrypoint(params)
    auth_module = params.dig(:authentication_module)
    organisation = Organisation.find_by(org_uid: auth_module.dig(:organisation_id))
    msp_org_accounts = organisation.org_accounts
    msp_org_accounts.each do |msp_org_account|
      fetch_fsaccount(msp_org_account.account_id) do |msp_account|
        msp_account.portals.each do |portal|
          Rails.logger.warn "checking condition - #{portal.default_sso.present? && portal.default_sso&.dig('id').eql?(auth_module&.dig(:id))}"
          update_default_sso(portal, auth_module) if portal.default_sso.present? && portal.default_sso&.dig('id').eql?(auth_module&.dig(:id))
          # For password enabled portals update mig status for all auth methods. For SSO enabled portals update mig status only for SSO auth method
          update_portal_migration_status(msp_account, portal) if msp_account.freshid_v2_sso_migration? && portal.entrypoint_id.nil? && (!portal.sso_enabled? || (portal.sso_enabled? && !%w[PASSWORD GOOGLE MAGICLINK].include?(auth_module&.dig(:type))))
          configs = fetch_authconfig_from_org(portal)
          if configs.present?
            more_sso_configured = portal.check_more_sso_configured_for_portal(configs)
            portal.update_sso_configured_details(more_sso_configured)
          end
        end if msp_account.freshid_org_v2_enabled?
      end
    end
  end

  def update_default_sso(portal, auth_module)
    preferences = portal.preferences || {}
    if auth_module[:enable]
      preferences['sso_redirect'] = { id: auth_module[:id], display_name: auth_module.dig(:config, :display_name) || auth_module.dig(:config, :sso_title), uri: auth_module.dig(:config, :ui_redirect_uri) }.transform_keys(&:to_s)
    else
      configs = fetch_authconfig_from_org(portal)
      auth_module = portal.get_module_data(configs)
      if !configs[:sso_configured] || auth_module.blank?
        portal.preferences.delete('sso_redirect')
        preferences = portal.preferences
      elsif !auth_module_matches(portal.default_sso&.dig('id'), auth_module)
        auth_module = auth_module.last
        preferences['sso_redirect'] = { id: auth_module[:id], display_name: auth_module[:display_name], uri: auth_module[:uri] }.transform_keys(&:to_s)
      end
    end
    portal.update_column(:preferences, preferences)
    portal.clear_portal_specific_cache(portal.main_portal, portal.account, portal.portal_url)
  end

  def auth_module_matches(sso_id, auth_modules)
    auth_modules.each { |auth_module| return true if auth_module[:id].eql?(sso_id) }
    false
  end

  # This method is used to update the entrypoints in preferences column in portal table
  def update_portal_preferences(main_portal, params, freshid_account_id, freshid_portal, account_ids)
    portal_ids = []
    account_ids.each do |account_id|
      begin
        fetch_fsaccount(account_id) do |account|
          if account.freshid_account_id.eql?(freshid_account_id) || account.get_freshid_v2_account_id.eql?(freshid_account_id) || account.freshid_v2_sso_migration_details[:freshid_account_id].eql?(freshid_account_id)
            portal = account.main_portal_from_cache if main_portal
            portal ||= find_portal(account, freshid_portal[:id], freshid_portal[:name], URI.parse(freshid_portal[:url]).host)
            portal_ids << update_portal_call(account, portal, params) if portal
          end
        end
      rescue Exception => e
        Rails.logger.error "Updating portal preferences failed -> \n#{e.message}\n#{e.backtrace.join("\n\t")}"
        NewRelic::Agent.notice_error(e, description: 'Error while updating entrypoint details in portals')
      end
    end
    portal_ids
  end

  def find_portal(account, portal_id, name, url)
    return account.main_portal_from_cache if account.main_portal_from_cache.freshid_portal_id == portal_id

    account.portals.find_by(portal_url: url, name: name)
  end

  def update_portal_id(params, event = :portal_updated)
    freshid_portal = params[:portal]
    portal_url = URI.parse(freshid_portal[:url]).host
    domain = DomainMapping.find_by(domain: portal_url)
    return if domain.nil?
    fetch_fsaccount(domain.account_id) do |account|
      portal = account.portals.find_by(portal_url: portal_url, name: freshid_portal[:name])
      portal.check_and_update_more_sso_configured if event == :portal_created
      portal.update_portal_details(freshid_portal[:id]) if portal && !(portal.preferences.dig(:freshid_portal, :portal_id).eql?(freshid_portal[:id]))
    end
  end

  def clear_entry_point_info(account)
    account.portals.each do |portal|
      portal.clear_entrypoint_details
    end
  end

  def update_portal_call(account, portal, params)
    if params[:event_type].eql? 'ENTRYPOINT_DELETED'
      portal.clear_entrypoint_details
    else
      portal.clear_entrypoint_details unless portal.entrypoint_id.to_s.eql?(params[:entrypoint][:entrypoint_id])
      portal.update_entrypoint_details(params[:entrypoint][:entrypoint_id], params[:entrypoint][:title], params[:entrypoint][:entrypoint_url])
    end
    update_portal_migration_status(account, portal) if account.freshid_v2_sso_migration?
    count = 0
    other_auth_module_configured = false
    more_sso_configured = false
    Rails.logger.debug "STEP_UP_AUTH_TYPE_CHECK * event_type = #{params[:event_type]} && params = #{params.dig(:entrypoint, :modules)}"
    params.dig(:entrypoint, :modules).each do |auth_module|
      update_default_sso(portal, auth_module) if portal.default_sso.present? && auth_module[:id].eql?(portal.default_sso&.dig('id'))
      if auth_module[:enabled]
        if %w[PASSWORD GOOGLE MAGICLINK].include?(auth_module[:type])
          other_auth_module_configured = true
        elsif SSO_AUTH_MODES.include?(auth_module[:type])
          count += 1
        end
      end
    end
    more_sso_configured = true if(other_auth_module_configured || count > 1)
    portal.update_sso_configured_details(more_sso_configured)
    portal.id
  end

  def update_portal_migration_status(account, portal)
    portal_or_entrypoint_has_sso_enabled = (portal.sso_enabled? || portal.get_auth_modes_for_entrypoint.include?(:sso))
    if portal.main_portal?
      portal_or_entrypoint_has_sso_enabled ? account.add_freshid_v2_sso_migration_details(:test_completed, false) : account.add_freshid_v2_sso_migration_details(:test_completed, true)
    else
      if portal_or_entrypoint_has_sso_enabled
        portal_migration_status = portal.sso_enabled? ? Portal::MIGRATION_STATUS_MAP[:not_verified] : Portal::MIGRATION_STATUS_MAP[:not_matched]
        data = {migration_status: {status: portal_migration_status, test_completed: false}}
      else
        data = {migration_status: {status: Portal::MIGRATION_STATUS_MAP[:matched], test_completed: true}}
      end
      portal.update_column(:preferences, portal.preferences.merge(data))
      portal.clear_portal_specific_cache(portal.main_portal, portal.account, portal.portal_url)
    end
    config_matched = account.get_config_mismatch_count_for_portals.eql?(0)
    BaseRedis.set_key(Redis::RedisKeys.key(:freshid_v2_test_completed, account.organisation.domain), config_matched)
  end

  def update_entrypoint_cleanup(exclude_portal, params)
    account_ids = get_accountids
    account_ids.each do |account_id|
      fetch_fsaccount(account_id) do |account|
        unless exclude_portal.blank?
          portals = account.portals.where(['id NOT IN (?)', exclude_portal])
        else
          portals = account.portals
        end
        portals.each do |portal|
          portal.clear_entrypoint_details if valid_portal_to_update?(portal, params)
        end
      end
    end
  end

  def valid_portal_to_update?(portal, params)
    portal.preferences.dig(:freshid_portal, :entrypoint, :id).to_s.eql?(params.dig(:entrypoint, :entrypoint_id).to_s)
  end

  def get_accountids
    @organisation.try(:account_ids) || []
  end
end

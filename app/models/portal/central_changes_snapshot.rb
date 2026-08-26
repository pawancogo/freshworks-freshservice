# frozen_string_literal: true

class Portal
  class CentralChangesSnapshot
    ATTACHMENT_CONTENT_TRACKER_KEYS = %w[content_file_name content_file_size content_content_type content_updated_at].freeze

    def initialize(portal)
      @portal = portal
      return unless @portal.persisted?

      @old_portal = Account.current.portals.find_by(id: portal.id)
      return if @old_portal.nil?

      @old_login_config = portal_login_config_for_snapshot(@old_portal)
      @old_whitelisted_ip = portal_whitelisted_ip_for_snapshot(@old_portal)
      @old_logo = portal_logo_for_snapshot(@old_portal)
      @old_fav_icon = portal_fav_icon_for_snapshot(@old_portal)
    end

    def changes
      [:whitelisted_ip_ranges, :whitelisted_ip_enabled, :whitelisted_ip_applies_to_agents,
       :login_config, :preferences, :configs, :logo, :fav_icon].index_with { |association| send("#{association}_changes") }.compact
    end

    private

    def old_portal_whitelisted_ip
      @_old_portal_whitelisted_ip ||= whitelisted_ip_field_values(@old_whitelisted_ip)
    end

    def new_portal_whitelisted_ip
      @_new_portal_whitelisted_ip ||= whitelisted_ip_field_values(portal_whitelisted_ip_for_snapshot(@portal))
    end

    def whitelisted_ip_ranges_changes
      old_w = old_portal_whitelisted_ip
      new_w = new_portal_whitelisted_ip
      [old_w[:ip_ranges], new_w[:ip_ranges]] if old_w[:ip_ranges] != new_w[:ip_ranges]
    end

    def whitelisted_ip_enabled_changes
      old_w = old_portal_whitelisted_ip
      new_w = new_portal_whitelisted_ip
      [old_w[:enabled], new_w[:enabled]] if old_w[:enabled] != new_w[:enabled]
    end

    def whitelisted_ip_applies_to_agents_changes
      old_w = old_portal_whitelisted_ip
      new_w = new_portal_whitelisted_ip
      [old_w[:applies_only_to_agents], new_w[:applies_only_to_agents]] if old_w[:applies_only_to_agents] != new_w[:applies_only_to_agents]
    end

    def login_config_changes
      old_lc = login_config_field_values(@old_login_config)
      new_lc = login_config_field_values(portal_login_config_for_snapshot(@portal))
      [old_lc, new_lc] if old_lc != new_lc
    end

    def preferences_changes
      old_prefs = (@old_portal&.preferences || {}).with_indifferent_access
      new_prefs = (@portal.preferences || {}).with_indifferent_access
      [old_prefs, new_prefs] if old_prefs != new_prefs
    end

    def configs_changes
      [@old_portal&.configs, @portal.configs] if @old_portal&.configs != @portal.configs
    end

    def logo_changes
      current = portal_logo_for_snapshot(@portal)
      return true if attachment_file_changed?(current) || @old_logo != current || branding_logo_reset_requested?
    end

    def fav_icon_changes
      current = portal_fav_icon_for_snapshot(@portal)
      return true if attachment_file_changed?(current) || @old_fav_icon != current || branding_fav_icon_reset_requested?
    end

    def attachment_file_changed?(att)
      return false unless att.is_a?(Helpdesk::Attachment)
      return false if att.saved_changes.blank?
      (att.saved_changes.keys.map(&:to_s) & ATTACHMENT_CONTENT_TRACKER_KEYS).any?
    end

    def whitelisted_ip_field_values(whitelisted_ip)
      return { ip_ranges: [], enabled: false, applies_only_to_agents: false } if whitelisted_ip.nil?
      {
        ip_ranges: whitelisted_ip.ip_ranges || [],
        enabled: whitelisted_ip.enabled,
        applies_only_to_agents: whitelisted_ip.applies_only_to_agents
      }
    end

    def login_config_field_values(login_config)
      return {} unless login_config
      { login_type: login_config.login_type, login_configs: login_config.login_configs }
    end

    def branding_logo_reset_requested?
      return false if @old_logo.blank?
      portal_branding_delete_flag?(:@logo_delete, :logo_delete)
    end

    def branding_fav_icon_reset_requested?
      return false if @old_fav_icon.blank?
      portal_branding_delete_flag?(:@fav_icon_delete, :fav_icon_delete)
    end

    def portal_branding_delete_flag?(ivar, method_name)
      raw = @portal.respond_to?(method_name, true) ? @portal.send(method_name) : @portal.instance_variable_get(ivar)
      ActiveModel::Type::Boolean.new.cast(raw)
    end

    # CI requires account_id in WHERE for tenant tables. has_one readers often emit portal_id-only SQL.
    def portal_whitelisted_ip_for_snapshot(portal)
      return portal.whitelisted_ip if portal.association(:whitelisted_ip).loaded?
      return nil unless portal.persisted?

      ::WhitelistedIp.unscoped.find_by(account_id: portal.account_id, portal_id: portal.id)
    end

    def portal_login_config_for_snapshot(portal)
      return portal.login_config if portal.association(:login_config).loaded?
      return nil unless portal.persisted?

      ::Portal::LoginConfig.unscoped.find_by(account_id: portal.account_id, portal_id: portal.id)
    end

    def portal_logo_for_snapshot(portal)
      return portal.logo if portal.association(:logo).loaded?
      return nil unless portal.persisted?

      ::Helpdesk::Attachment.unscoped.find_by(
        account_id: portal.account_id,
        attachable_id: portal.id,
        attachable_type: 'Portal',
        description: 'logo'
      )
    end

    def portal_fav_icon_for_snapshot(portal)
      return portal.fav_icon if portal.association(:fav_icon).loaded?
      return nil unless portal.persisted?

      ::Helpdesk::Attachment.unscoped.find_by(
        account_id: portal.account_id,
        attachable_id: portal.id,
        attachable_type: 'Portal',
        description: 'fav_icon'
      )
    end
  end
end

# frozen_string_literal: true
module Users
  class PortalMapper
    def self.portal_accessible_for?(user:, login_config:, portal: nil)
      return false if portal.blank? || login_config.blank?

      portal_condition = login_config.login_configs
      return true if login_config.login_type_all? || portal_condition.blank?
      return true if portal&.main_portal? && user&.play_god_admin?

      portal_login_conditions = portal_condition.is_a?(String) ? JSON.parse(portal_condition) : portal_condition
      portal_login_conditions = portal_login_conditions.deep_symbolize_keys
      condition_key = portal_login_conditions.key?(:any) ? :any : :all
      condition_block = portal_login_conditions[condition_key]
      Va::HashBasedNestedConditionEvaluator.new(user, condition_key).process_block(condition_block)
    rescue JSON::ParserError => e
      Rails.logger.error(
        "Users::PortalMapper: Invalid JSON in login_configs: #{e.message} " \
        "(portal_id: #{portal&.id || login_config&.portal_id}, login_config_id: #{login_config&.id}, user_id: #{user&.id})"
      )
      false
    end
  end
end

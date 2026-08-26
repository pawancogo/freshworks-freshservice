# frozen_string_literal: true

module AccountMode
  module PortalLoginConfigHelper
    ITSM_LOGIN_KEY_ANY = 'any'.freeze
    ITSM_LOGIN_KEY_ALL = 'all'.freeze
    ITSM_LOGIN_KEY_NAME = 'name'.freeze
    ITSM_LOGIN_KEY_VALUE = 'value'.freeze
    ITSM_LOGIN_KEY_OPERATOR = 'operator'.freeze
    ITSM_LOGIN_KEY_EVALUATE_ON = 'evaluate_on'.freeze
    ITSM_LOGIN_KEY_GROUP_META = 'group_meta'.freeze
    ITSM_LOGIN_KEY_RESTRICT_EDIT = 'restrict_edit'.freeze
    ITSM_LOGIN_KEY_DISABLE_REMOVE_GROUP = 'disable_remove_group'.freeze
    ITSM_LOGIN_HELPDESK_AGENT_RULE_NAME = 'helpdesk_agent'.freeze
    ITSM_LOGIN_AGENT_ENABLED_VALUE = 'true'.freeze
    ITSM_LOGIN_OPERATOR_IS = 'is'.freeze
    ITSM_LOGIN_EVALUATE_ON_USER = 'user'.freeze
    ITSM_TO_MSP_DEPARTMENT_RULE_NAME = 'department_ids'.freeze
    ITSM_TO_MSP_DEPARTMENT_INCLUDES_OPERATOR = 'includes'.freeze

    private

    def build_itsm_login_config(department_id)
      ids = Array(department_id).map(&:to_i)
      {
        ITSM_LOGIN_KEY_ANY => [
          {
            ITSM_LOGIN_KEY_ANY => [
              {
                ITSM_LOGIN_KEY_NAME => ITSM_LOGIN_HELPDESK_AGENT_RULE_NAME,
                ITSM_LOGIN_KEY_VALUE => ITSM_LOGIN_AGENT_ENABLED_VALUE,
                ITSM_LOGIN_KEY_OPERATOR => ITSM_LOGIN_OPERATOR_IS,
                ITSM_LOGIN_KEY_EVALUATE_ON => ITSM_LOGIN_EVALUATE_ON_USER
              }
            ],
            ITSM_LOGIN_KEY_GROUP_META => {
              ITSM_LOGIN_KEY_RESTRICT_EDIT => true,
              ITSM_LOGIN_KEY_DISABLE_REMOVE_GROUP => true
            }
          },
          { ITSM_LOGIN_KEY_ALL => [
            {
              ITSM_LOGIN_KEY_NAME => ITSM_TO_MSP_DEPARTMENT_RULE_NAME,
              ITSM_LOGIN_KEY_OPERATOR => ITSM_TO_MSP_DEPARTMENT_INCLUDES_OPERATOR,
              ITSM_LOGIN_KEY_VALUE => ids,
              ITSM_LOGIN_KEY_EVALUATE_ON => ITSM_LOGIN_EVALUATE_ON_USER
            }
          ] }
        ]
      }
    end

    def get_department_from_login_configs(config)
      return nil if config.blank?
      return nil unless config.is_a?(Hash)
      value = config.dig(ITSM_LOGIN_KEY_ANY, 1, ITSM_LOGIN_KEY_ALL, 0, ITSM_LOGIN_KEY_VALUE) ||
              config.dig(ITSM_LOGIN_KEY_ANY, 1, ITSM_LOGIN_KEY_ANY, 0, ITSM_LOGIN_KEY_VALUE)
      return nil if value.nil?
      id = value.first
      return nil if id.nil?
      id.to_i
    rescue TypeError => e
      Rails.logger.info("get_department_from_login_configs: #{e.class}: #{e.message}")
      nil
    end

    def valid_itsm_portal_login_config?(login_config)
      return false if login_config.blank? || login_config.login_type_all?
      config = login_config.login_configs || {}
      return false unless config.is_a?(Hash)
      return false unless config.key?(ITSM_LOGIN_KEY_ANY) && config[ITSM_LOGIN_KEY_ANY].is_a?(Array)
      return false unless config[ITSM_LOGIN_KEY_ANY].size == 2
      group1 = config[ITSM_LOGIN_KEY_ANY][0]
      group2 = config[ITSM_LOGIN_KEY_ANY][1]
      valid_itsm_portal_login_config_group1?(group1) && valid_itsm_portal_login_config_group2?(group2)
    end

    def valid_itsm_portal_login_config_group1?(group1)
      return false unless group1.is_a?(Hash) && valid_itsm_group1_any_branch_shape?(group1)
      return false unless valid_itsm_helpdesk_agent_rule?(group1[ITSM_LOGIN_KEY_ANY][0])
      return false unless group1.key?(ITSM_LOGIN_KEY_GROUP_META) && group1[ITSM_LOGIN_KEY_GROUP_META].is_a?(Hash)
      meta = group1[ITSM_LOGIN_KEY_GROUP_META]
      valid_itsm_group1_meta_keys?(meta)
    end

    def valid_itsm_group1_any_branch_shape?(group1)
      group1.key?(ITSM_LOGIN_KEY_ANY) && group1[ITSM_LOGIN_KEY_ANY].is_a?(Array) && group1[ITSM_LOGIN_KEY_ANY].size == 1
    end

    def valid_itsm_helpdesk_agent_rule?(cond1)
      cond1.is_a?(Hash) &&
        cond1[ITSM_LOGIN_KEY_NAME] == ITSM_LOGIN_HELPDESK_AGENT_RULE_NAME &&
        cond1[ITSM_LOGIN_KEY_VALUE] == ITSM_LOGIN_AGENT_ENABLED_VALUE &&
        cond1[ITSM_LOGIN_KEY_OPERATOR] == ITSM_LOGIN_OPERATOR_IS &&
        cond1[ITSM_LOGIN_KEY_EVALUATE_ON] == ITSM_LOGIN_EVALUATE_ON_USER
    end

    def valid_itsm_group1_meta_keys?(meta)
      meta.key?(ITSM_LOGIN_KEY_RESTRICT_EDIT) && meta.key?(ITSM_LOGIN_KEY_DISABLE_REMOVE_GROUP)
    end

    def valid_itsm_portal_login_config_group2?(group2)
      return false unless group2.is_a?(Hash)
      key = group2[ITSM_LOGIN_KEY_ALL] ? ITSM_LOGIN_KEY_ALL : ITSM_LOGIN_KEY_ANY
      branch = group2[key]
      department_rule = branch[0] if branch.is_a?(Array) && branch.size == 1
      valid_itsm_department_rule?(department_rule)
    end

    def valid_itsm_department_rule?(department_rule)
      return false unless department_rule.is_a?(Hash)
      return false unless department_rule[ITSM_LOGIN_KEY_NAME] == ITSM_TO_MSP_DEPARTMENT_RULE_NAME
      return false unless department_rule[ITSM_LOGIN_KEY_OPERATOR] == ITSM_TO_MSP_DEPARTMENT_INCLUDES_OPERATOR
      return false unless department_rule[ITSM_LOGIN_KEY_EVALUATE_ON] == ITSM_LOGIN_EVALUATE_ON_USER
      value = department_rule[ITSM_LOGIN_KEY_VALUE]
      return false unless department_rule.key?(ITSM_LOGIN_KEY_VALUE) && value.is_a?(Array)
      return false unless value.size == 1 && value.all? { |v| v.is_a?(Integer) }
      true
    end
  end
end

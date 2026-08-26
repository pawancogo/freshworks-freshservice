# frozen_string_literal: true

module RiskProfiles
  module Public
    module Constants
      MODULE_TYPE = {
        change: 1
        # Future: problem: 2, release: 3
      }.freeze

      MODULE_TYPES = MODULE_TYPE.keys.map(&:to_s).freeze

      RISK_PROFILE_STATUS = {
        active: 'active',
        draft: 'draft'
      }.freeze

      CONFIG_TYPE = {
        manual_weights: 1,
        equal_weights: 2
      }.freeze

      CONFIG_TYPES = CONFIG_TYPE.stringify_keys.keys.freeze

      SERIALIZED_JSON_FIELDS = %i[config score_conditions].freeze

      def self.manual_weights?(config_type)
        config_type == CONFIG_TYPE[:manual_weights]
      end

      def self.equal_weights?(config_type)
        config_type == CONFIG_TYPE[:equal_weights]
      end

      MAX_CONDITION_GROUPS_PER_FIELD = 50
      MAX_FIELDS = 100
      MAX_RISK_PROFILES_PER_WORKSPACE = 100

      ACCESSIBLE_FIELDS = [
        :workspace_id, :module_type, :name,
        :description, :api_name,
        { config: [:type, { weightage_distribution: {} }] },
        { score_conditions: [{ field_conditions: {} }] }
      ].freeze
    end
  end
end

# frozen_string_literal: true

module RiskProfiles
  class RiskProfile < ApplicationRecord
    include InstanceConfiguration::Publisher
    include ::UtilityConcerns::CentralService
    include ::RiskProfiles::RiskProfile::CentralMethods
    self.table_name = :risk_profiles
    self.primary_key = :id

    attr_accessor :associated_policy_count, :sandbox_data

    # Associations
    belongs_to_account
    belongs_to :workspace, class_name: '::Workspace', primary_key: :display_id
    belongs_to :published_risk_profile, class_name: 'RiskProfiles::RiskProfile', optional: true, inverse_of: :draft_risk_profile
    has_one :draft_risk_profile, -> { where(status: :draft) }, class_name: 'RiskProfiles::RiskProfile',
            foreign_key: :published_risk_profile_id, inverse_of: :published_risk_profile, dependent: :nullify

    # Enums
    enum module_type: {
      change: 1
      # Future modules: problem: 2, release: 3, etc.
    }
    enum status: {
      active: 1,
      draft: 2
    }

    validates :name, presence: true
    validates :module_type, presence: true

    # Scopes
    scope :by_workspace, ->(workspace_id) { where(workspace_id: workspace_id) }
    scope :published, -> { where(status: :active) }

    imc_populate_api_name
    central_publishable central_target: :risk_profile, blueprint: ::RiskProfiles::RiskProfileBlueprint

    alias_attribute :title, :name

    publish_instance_config

    def config
      return {}.with_indifferent_access if self[:config].blank?
      # data = self[:config].is_a?(String) ? JSON.parse(self[:config]) : self[:config]
      data = JSON.parse(self[:config])
      data.with_indifferent_access
    end

    def config=(value)
      self[:config] = value.is_a?(String) ? value : value.to_json
    end

    def score_conditions
      return {} if self[:score_conditions].blank?
      # data = self[:score_conditions].is_a?(String) ? JSON.parse(self[:score_conditions]) : self[:score_conditions]
      data = JSON.parse(self[:score_conditions])
      data
    end

    def score_conditions=(value)
      self[:score_conditions] = value.is_a?(String) ? value : value.to_json
    end

    # Instance Methods

    def config_module_type
      'ChangeRiskProfileConfiguration'
    end

    def imc_configuration_name
      config_module_type
    end

    def imc_api_name_base_column
      name
    end

    def config_type
      parsed_config['type'] || ::RiskProfiles::Public::Constants::CONFIG_TYPE[:manual_weights]
    end

    def weightage_distribution
      parsed_config['weightage_distribution'] || {}
    end

    def field_conditions
      parsed_score_conditions['field_conditions'] || {}
    end

    def parsed_config
      @parsed_config ||= config&.with_indifferent_access || {}
    end

    def parsed_score_conditions
      @parsed_score_conditions ||= score_conditions || {}
    end

    def get_field_condition(field_name)
      field_conditions[field_name]
    end

    def manual_weights?
      ::RiskProfiles::Public::Constants.manual_weights?(config_type)
    end

    def equal_weights?
      ::RiskProfiles::Public::Constants.equal_weights?(config_type)
    end

    def get_field_weight(field_name)
      weightage_distribution[field_name.to_s]&.to_i
    end

    def get_max_score_for_field(field_name)
      field_condition = get_field_condition(field_name)
      return 0 unless field_condition

      condition_groups = field_condition['condition_groups'] || []
      return 0 if condition_groups.empty?

      condition_groups.map { |group| group['score'].to_i }.max || 0
    end

    def check_model_changes?
      true
    end

    def push_to_central_v2?
      destroyed? || @central_changes.present? || transaction_include_any_action?([:create])
    end

  end
end

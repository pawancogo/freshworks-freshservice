# frozen_string_literal: true

module RiskProfiles
  class RiskProfileValidation < ::ApiValidation
    attr_reader :module_type, :workspace_id, :config, :score_conditions, :name, :description, :status, :published_risk_profile_id

    MANDATORY_FIELDS = %i[name module_type status config score_conditions].freeze

    def initialize(request_params, item = nil, allow_string_param = false)
      self.skip_hash_params_for_parameters = %w[config score_conditions]
      super(request_params, item, allow_string_param)
    end

    validate :mandatory_fields_present, on: [:create, :update, :save_draft, :activate_profile]

    validates :module_type,
      required: true,
      custom_inclusion: { in: ::RiskProfiles::Public::Constants::MODULE_TYPES },
      on: [:create, :update, :save_draft, :activate_profile]

    validates :name,
      required: true,
      data_type: { rules: String },
      custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING },
      on: [:create, :update, :save_draft, :activate_profile]

    validates :description,
      data_type: { rules: String, allow_nil: true },
      custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT },
      on: [:create, :update, :save_draft, :activate_profile]

    validates :status,
      required: true,
      custom_inclusion: { in: ::RiskProfiles::Public::Constants::RISK_PROFILE_STATUS.values },
      on: [:create, :update, :save_draft, :activate_profile]

    validates :config,
      data_type: { rules: Hash },
      required: true,
      on: [:create, :update, :save_draft, :activate_profile]

    validates :score_conditions,
      data_type: { rules: Hash },
      required: true,
      on: [:create, :update, :save_draft, :activate_profile]

    validate :config_structure, on: [:create, :update, :activate_profile], unless: :draft_profile?
    validate :score_conditions_structure, on: [:create, :update, :activate_profile], unless: :draft_profile?
    validate :weightage_distribution_sum, on: [:create, :update, :activate_profile], unless: :draft_profile?
    validate :active_risk_profile_must_not_have_parent, on: [:create]

    private

    def draft_profile?
      status.to_s == ::RiskProfiles::Public::Constants::RISK_PROFILE_STATUS[:draft]
    end

    def mandatory_fields_present
      MANDATORY_FIELDS.each do |attr|
        value = send(attr)
        errors.add(attr, :blank, code: :invalid_value) if value.blank?
      end
    end

    def active_risk_profile_must_not_have_parent
      errors.add(:published_risk_profile_id, :invalid, code: :invalid_value) if status == 'active' && published_risk_profile_id.present?
    end

    def config_structure
      return unless config

      validate_config_type
      validate_weightage_distribution
    end

    def validate_config_type
      config_type = config['type']
      errors.add(:config, :inclusion, code: :invalid_value) unless [1, 2].include?(config_type.to_i)
    end

    def validate_weightage_distribution
      weightage_distribution = config['weightage_distribution'] || {}
      errors.add(:config, :blank, code: :invalid_value) if weightage_distribution.empty?
      validate_weightage_values(weightage_distribution)
      return unless weightage_distribution.keys.length != weightage_distribution.keys.uniq.length

      errors.add(:config, :duplicate_value, code: :invalid_value)
    end

    def validate_weightage_values(weightage_distribution)
      errors.add(:config, :not_a_number, code: :invalid_value) unless weightage_distribution.values.all? { |v| v.is_a?(Integer) }
      errors.add(:config, :min_max_exceeded, min_value: 1, max_value: 100, code: :invalid_value) unless weightage_distribution.values.all? { |v| v.to_i > 0 && v.to_i <= 100 }
    end

    def weightage_distribution_sum
      return unless config
      return if config['type'].to_i == 2

      weightage_distribution = config['weightage_distribution'] || {}
      return if weightage_distribution.empty?

      total_weight = weightage_distribution.values.sum(&:to_i)

      return unless total_weight != 100

      errors.add(:config, :invalid, code: :invalid_value)
    end

    def score_conditions_structure
      return unless score_conditions && config

      field_conditions = score_conditions['field_conditions'] || {}

      if field_conditions.empty?
        errors.add(:score_conditions, :blank, code: :invalid_value)
        return
      end

      validate_field_conditions_keys(field_conditions)

      field_conditions.each do |field_name, field_data|
        validate_field_condition(field_name, field_data)
      end
    end

    def validate_field_conditions_keys(field_conditions)
      errors.add(:score_conditions, :duplicate_value, code: :invalid_value) if field_conditions.keys.length != field_conditions.keys.uniq.length

      weightage_distribution = config['weightage_distribution'] || {}
      return unless weightage_distribution.keys.uniq.sort != field_conditions.keys.uniq.sort

      errors.add(:score_conditions, :invalid, code: :invalid_value)
    end

    def validate_field_condition(field_name, field_data)
      condition_groups = field_data['condition_groups'] || []

      if condition_groups.empty?
        errors.add(:score_conditions, :blank, code: :invalid_value)
        return
      end

      condition_groups.each do |group|
        validate_condition_group(field_name, group)
      end
    end

    def validate_condition_group(field_name, group)
      unless ParamsHelper.hash_like?(group)
        errors.add(:score_conditions, :invalid, code: :invalid_value)
        return
      end

      validate_group_fields(group)

      conditions = group['conditions'] || []
      errors.add(:score_conditions, :blank, code: :invalid_value) if conditions.empty?

      conditions.each do |condition|
        validate_condition(condition)
      end
    end

    def validate_group_fields(group)
      score = group['score']
      errors.add(:score_conditions, :not_included, list: 'any, all', code: :invalid_value) unless %w[any all].include?(group['match_type'])
      errors.add(:score_conditions, :not_a_number, code: :invalid_value) unless score.is_a?(Integer) || score.is_a?(String)
      errors.add(:score_conditions, :min_max_exceeded, min_value: 0, max_value: 10, code: :invalid_value) unless score.to_i >= 0 && score.to_i <= 10
    end

    def validate_condition(condition)
      unless ParamsHelper.hash_like?(condition)
        errors.add(:score_conditions, :invalid, code: :invalid_value)
        return
      end

      required_keys = %w[name operator]
      condition_keys = condition.respond_to?(:keys) ? condition.keys.map(&:to_s) : []
      missing_keys = required_keys - condition_keys
      return unless missing_keys.any?

      errors.add(:score_conditions, :missing_field, code: :invalid_value)
    end
  end
end

# frozen_string_literal: true

class FeatureRecommendationValidator < ApiValidation
  attr_accessor :type, :feature_name, :goal, :action
  VALID_TYPES = %w(skipped check_later).freeze

  validates :type, :feature_name, data_type: {rules: String}, required: { allow_nil: false, message: :missing_field}, custom_length: { maximum: ApiConstants::TAG_MAX_LENGTH_STRING, minimum: 1, message: :too_long_too_short }, presence: true, on: :not_interested
  validate :validate_type, :validate_feature_name, on: :not_interested
  validates :goal, data_type: { rules: String, required: false }, custom_inclusion: { in: ExplorePlan::GOALS.keys.map { |goal| goal.to_s } }, on: :recommended_features

  def validate_type
    return if  errors[:type].any?
    errors.add(:type, I18n.t('js_translations.feature_recommendation.errors.not_supported_type')) unless VALID_TYPES.include?(type)
  end

  def validate_feature_name
    return if errors[:feature_name].any?
    errors.add(:feature_name, I18n.t('js_translations.feature_recommendation.errors.not_supported_feature')) unless ExplorePlan::FEATURE_NAMES.include?(feature_name)
  end
end

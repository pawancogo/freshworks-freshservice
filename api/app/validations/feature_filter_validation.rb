# frozen_string_literal: true
class FeatureFilterValidation < FilterValidation
  attr_accessor :name

  validates :name, data_type: { rules: String, required: true }
  validate :validate_names_max_limit, if: -> { name }

  private

  def validate_names_max_limit
    feature_names = name.split(',')
    return if feature_names.size <= FeatureConstants::MAX_FEATURES_ALLOWED
    errors.add(:name, :bulk_api_limit_exceed, resource: 'feature name', current: feature_names.size, max: FeatureConstants::MAX_FEATURES_ALLOWED)
  end
end

# frozen_string_literal: true
class Software::ApplicationInsightFilterValidation < FilterValidation
  attr_accessor :type, :usage_type, :reviewed

  validates :type, required: true, data_type: { rules: String }, custom_inclusion: { in: Software::ApplicationInsightConstants::INSIGHT_TYPES.values }, if: -> { @action == 'index' }
  validates :usage_type, :reviewed, required: true, if: -> { @action.eql?('update') }
  validates :usage_type, data_type: { rules: String }, custom_inclusion: { in: Software::ApplicationInsightConcern::USAGE_INSIGHT_TYPES.keys.map(&:to_s) }
  validates :reviewed, data_type: { rules: 'Boolean', ignore_string: :allow_string_param }
end

# frozen_string_literal: true
class AgentGroupValidation < ApiValidation
  include Gamification::GamificationUtil
  attr_accessor :member_of, :observer_of, :id, :workspace_id

  CHECK_PARAMS_SET_FIELDS = %w(observer_of).freeze

  validates :workspace_id, data_type: { rules: Integer }
  validates :observer_of, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field,  message_options: { attribute: 'observer_of', feature: :agent_assignability } }, unless: :agent_assignability_enabled?
  validates :member_of, data_type: { rules: Array , allow_nil: true}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
  validates :observer_of, data_type: { rules: Array , allow_nil: true}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
  validate :check_member_observer_presence

  def initialize(request_params, item = nil, allow_string_param = false)
    user = item.user if item
    super(request_params, user, allow_string_param)
  end

  def agent_assignability_enabled?
    Account.current.features_included?(:agent_assignability)
  end

  def check_member_observer_presence
    return unless member_of.nil? && observer_of.nil?
    errors.add(:member_or_observer, message: :blank, code: :missing_field)
  end
end

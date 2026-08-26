# frozen_string_literal: true

class ApiGroupValidation < ApiValidation
  attr_accessor :name, :escalate_to, :assign_time, :ticket_assign_type, :agent_ids, :members, :observers, :error_options, :description, :business_calendar_id, :restricted, :leaders, :approval_required, :workspace_id
  CHECK_PARAMS_SET_FIELDS = %w(assign_time ticket_assign_type observers restricted leaders approval_required).freeze
  validates :name, data_type: { rules: String, required: true }
  validates :name, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :escalate_to, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true }
  validates :assign_time, custom_inclusion: { in: GroupConstants::UNASSIGNED_FOR_ACCEPTED_VALUES }, allow_nil: true, if: -> { @assign_time_set }
  validates :ticket_assign_type, data_type: { rules: 'Boolean' }, if: -> { @ticket_assign_type_set }
  validates :agent_ids, data_type: { rules: Array , allow_nil: true}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
  validates :observers, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field,  message_options: { attribute: 'observers', feature: :agent_assignability } }, unless: :agent_assignability_enabled?
  validates :members, data_type: { rules: Array , allow_nil: true}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
  validates :observers, data_type: { rules: Array , allow_nil: true}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
  validates :description, data_type: { rules: String, allow_nil: true }
  validates :business_calendar_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true }
  validates :restricted, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field,  message_options: { attribute: 'restricted', feature: :'Access Controls Pro' } }, unless: :secret_groups_enabled?
  validates :restricted, data_type: {rules: 'Boolean'}, if: -> { @restricted_set }
  validates :leaders, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field,  message_options: { attribute: 'leaders', feature: :'Access Controls Pro' } }, unless: :secret_groups_enabled?
  validates :leaders, data_type: { rules: Array , allow_nil: true}, array: { custom_numericality: { only_integer: true, greater_than: 0 } }
  validates :approval_required, data_type: {rules: 'Boolean'}, if: -> { @approval_required_set }
  validates :approval_required, custom_absence: { message: :require_feature_for_attribute, code: :inaccessible_field,  message_options: { attribute: 'approval_required', feature: :'Access Controls Pro' } }, unless: :secret_groups_enabled?
  validates :workspace_id, custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true }

  def attributes_to_be_stripped
    GroupConstants::ATTRIBUTES_TO_BE_STRIPPED
  end

  def agent_assignability_enabled?
    Account.current.features_included?(:agent_assignability)
  end

  def secret_groups_enabled?
    Account.current.features_included?(:secret_groups)
  end
end

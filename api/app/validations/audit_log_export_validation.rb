# frozen_string_literal: true
class AuditLogExportValidation < ApiValidation
  attr_accessor :since, :before, :filters, :workspace_display_id, :filter_type

  PLANNING_AND_BILLING = 'plans & billing'
  SUPPORTED_FILTER_TYPES = %w(account agent user actor group change_field change_lifecycle sandbox_job sla_policy ola_policy workflow workspace contact_field user_field_group document_template).push(PLANNING_AND_BILLING).freeze

  validates :since, :before, data_type: {rules: String}, required: { allow_nil: false, message: :missing_field}
  validates :filters, data_type: { rules: Hash, allow_blank: true }
  validates :workspace_display_id, data_type: { rules: Integer }
  validate :date_time_format_validation, :valid_date_time_duration, if: -> { errors[:since].blank? && errors[:before].blank? }
  validate :filter_type_validation, if: -> { filters.present? && errors.blank? }
  validate :validate_agent_id, if: -> { filters.present? && errors.blank? }
  validate :validate_user_id, if: -> { filters.present? && errors.blank? }
  validate :validate_change_lifecycle_id, if: -> { filters.present? && errors.blank? }
  validate :validate_workflow_id, if: -> { filters.present? && errors.blank? }
  validate :validate_actor_id, if: -> { filters.present? && errors.blank? }
  validate :validate_group_id, if: -> { filters.present? && errors.blank? }
  validate :validate_sla_policy_id, :validate_ola_policy_id, if: -> { filters.present? && errors.blank? }

  def date_time_format_validation
    errors.add(:since, :invalid_date_time_format) unless ( @since = Time.parse(since) rescue false)
    errors.add(:before, :invalid_date_time_format) unless ( @before = Time.parse(before) rescue false)
    errors.add(:since, :since_gt_before) if before <= since if !errors.include?(:since)
  end

  def filter_type_validation
    errors.add(:filter_type, :filter_type_not_supported) unless (filters[:type] - SUPPORTED_FILTER_TYPES).empty? if filters[:type].present?
  end

  def valid_date_time_duration
    errors.add(:since, :limit_exceeded_six_months) if (Time.now.utc - since) >= 180.days
    errors.add(:before, :limit_exceeded_three_months) if !errors.include?(:since) && (before - since >= 90.days || before > Time.now.utc)
  end

  def validate_agent_id
    errors.add(:agent, :invalid_type) unless filters[:agent_id].is_a?(Integer) && filters[:agent_id] > 0 if filters[:agent_id].present?
  end

  def validate_user_id
    errors.add(:requester, :invalid_type) unless filters[:user_id].is_a?(Integer) && filters[:user_id] > 0 if filters[:user_id].present?
  end

  def validate_change_lifecycle_id
    errors.add(:change_lifecycle, :invalid_type) unless filters[:change_lifecycle_id].is_a?(Integer) && filters[:change_lifecycle_id] > 0 if filters[:change_lifecycle_id].present?
  end

  def validate_workflow_id
    errors.add(:workflow, :invalid_type) unless filters[:workflow_id].is_a?(Integer) && filters[:workflow_id] > 0 if filters[:workflow_id].present?
  end

  def validate_actor_id
    errors.add(:actor, :invalid_type) unless filters[:actor].is_a?(Integer) && filters[:actor] > 0 if filters[:actor].present?
  end

  def validate_group_id
    errors.add(:group, :invalid_type) unless filters[:group_id].is_a?(Integer) && filters[:group_id] > 0 if filters[:group_id].present?
  end

  def validate_sla_policy_id
    errors.add(:sla_policy, :invalid_type) unless filters[:sla_policy_id].is_a?(Integer) && filters[:sla_policy_id] > 0 if filters[:sla_policy_id].present?
  end

  def validate_ola_policy_id
    errors.add(:ola_policy, :invalid_type) unless filters[:ola_policy_id].is_a?(Integer) && filters[:ola_policy_id] > 0 if filters[:ola_policy_id].present?
  end
end

# frozen_string_literal: true

class PostIncidentReportsConfigValidation < ApiValidation
  include PostIncidentReportsConfigConstants

  attr_accessor :workspace_id, :config, :approvals, :mandatory, :action_context

  def initialize(request_params, action_context = nil)
    @action_context = action_context
    @original_top_level_params = request_params.dup
    super(request_params, nil, false)
  end

  # Workspace ID validation
  validates :workspace_id, numericality: { only_integer: true, message: VALIDATION_MESSAGES[:workspace_invalid_format] }, allow_nil: true
  validate :validate_workspace_id_param, if: -> { workspace_id.present? }

  def validate_workspace_id_param
    workspace = Account.current.workspaces.visible.find_by(display_id: workspace_id.to_i)
    unless workspace
      errors.add(:workspace_id, VALIDATION_MESSAGES[:workspace_not_found])
      return
    end

    # Check IT workspace requirement
    return if workspace.non_global_it_like_template?
    errors.add(:workspace_id, VALIDATION_MESSAGES[:workspace_not_it])
  end

  # Top-level parameter validation
  validate :validate_allowed_top_level_params

  # Config validation (only for update action)
  validates :config, data_type: { rules: Hash }, required: true, if: -> { update_action? }

  # Approvals validation (only for update action)
  validates :approvals, presence: true, if: -> { update_action? && config.present? }
  validates :approvals, data_type: { rules: Hash }, if: -> { update_action? && config.present? && approvals.present? }
  validates :mandatory, inclusion: { in: [true, false] }, if: -> { update_action? && approvals.present? }
  validate :validate_config_and_approvals, if: -> { update_action? && config.present? }

  private

  def update_action?
    action_context == :update
  end

  def validate_allowed_top_level_params
    unexpected_keys = @original_top_level_params.keys.map(&:to_sym) - ALLOWED_TOP_LEVEL_KEYS
    return if unexpected_keys.empty?

    errors.add(:base, "Unexpected parameters: #{unexpected_keys.join(', ')}")
  end

  def validate_config_and_approvals
    return unless ParamsHelper.hash_like?(config)

    validate_config_structure
    validate_approvals_structure if ParamsHelper.hash_like?(approvals)
  end

  def validate_config_structure
    unexpected_keys = find_unexpected_keys(config, [APPROVALS_KEY])
    return if unexpected_keys.empty?

    errors.add(CONFIG_KEY, "Unexpected fields: #{unexpected_keys.join(', ')}")
  end

  def validate_approvals_structure
    unexpected_keys = find_unexpected_keys(approvals, ALLOWED_APPROVAL_KEYS)
    return if unexpected_keys.empty?

    errors.add(ERROR_FIELDS[:approvals], "Unexpected fields: #{unexpected_keys.join(', ')}")
  end

  def find_unexpected_keys(hash_param, allowed_keys)
    hash_param.keys.map(&:to_sym) - allowed_keys
  end
end

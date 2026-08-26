# frozen_string_literal: true

class Solution::CategoryValidation < ApiValidation
  CHECK_PARAMS_SET_FIELDS = %w(visible_in_portals)
  attr_accessor :name, :description, :visible_in_portals, :translations, :workspace_id
  validates :name, required: true, on: :create
  validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING }
  validates :description, data_type: { rules: String, allow_nil: true }

  validates :visible_in_portals, custom_absence: { message: :multiple_portals_required }, unless: :has_multiple_portals?
  validates :visible_in_portals, data_type: { rules: Array }, array: { custom_numericality: { only_integer: true, greater_than: 0, allow_nil: true } }

  validates_with Solution::SupportedLanguageValidator, if: -> { Account.current.kbase_multilingual_enabled? }
  validate :validate_workspace_access_for_user, on: [:create, :update]

  def initialize(request_params, category = nil, allow_string_param = false)
    self.skip_hash_params_for_parameters = ['translations']
    super(request_params, category, allow_string_param)
  end

  def attributes_to_be_stripped
    ["name"]
  end

  private

  def has_multiple_portals?
    Account.current.msp_enabled?
  end

  def validate_workspace_access_for_user
    return if user_accessible_workspace?
    errors.add(:workspace_id, 'Invalid workspace Id')
  end

  def user_accessible_workspace?
    User.current
      .user_workspaces_exclude_global(:manage_solutions)
      .find_by(display_id: workspace_id_with_fallback)
      .present?
  end

  def workspace_id_with_fallback
    workspace_id || Workspace::PRIMARY_WORKSPACE_DISPLAY_ID
  end
end

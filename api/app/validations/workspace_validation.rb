# frozen_string_literal: true

class WorkspaceValidation < ApiValidation
  attr_accessor :name, :description, :primary, :state, :display_id, :preferences, :template_type, :restricted, :email_domains
  DOMAIN_REGEX = /^(?!-)[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]{2,})*(\.[a-zA-Z]{2,6})$/

  validate  :check_workspace_limit
  validates :name, required: true, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }
  validates :description, data_type: { rules: String, allow_nil: true }, custom_length: { maximum: 2000, message: :too_long }
  validates :state, required: true, data_type: { rules: Integer }, custom_inclusion: { in: Workspace::allowed_states }
  validates :template_type, required: true, data_type: { rules: Integer }, custom_inclusion: { in: Workspace::TEMPLATE_TYPE_BY_ID.keys }
  validates :primary, required: true, data_type: { rules: 'Boolean', allow_nil: false}
  validates :email_domains, data_type: { rules: Array, allow_nil: true }, array: { custom_format: { with: DOMAIN_REGEX, accepted: :'valid email domain' } }

  def initialize(request_params, action, item = nil, allow_string_param = false)
    @action = action
    super(request_params, item, allow_string_param)
  end

  private

  def check_workspace_limit
    errors.add(:workspace, I18n.t('js_translations.workspace.validation.max_limit')) if @action.eql?('create') && EntityCreationRaceConditionHandler.creation_allowed?(Account.current.max_workspaces_limit, Account.current.workspaces.visible.count, :workspace_addition_in_process_count)
  end
end

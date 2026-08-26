# frozen_string_literal: true

class PostIncidentReportsConfigController < ApiApplicationController
  include PostIncidentReportsConfigConstants

  skip_before_action :load_object
  before_action :validate_request_params, only: [:update, :show]
  before_action :load_config_object, only: [:show, :update]

  def show
    config_data = @item.config || {}
    render_data({
                  CONFIG_KEY => {
                    APPROVALS_KEY => config_data.dig(APPROVALS_KEY) || DEFAULT_APPROVAL_CONFIG
                  }
                })
  end

  def update
    current_config = @item.config || {}

    # Extract the nested approvals config from config.approvals
    approvals_config = permitted_params.dig(APPROVALS_KEY) || {}

    # Update or create the approvals section
    updated_config = current_config.deep_merge({
                                                 APPROVALS_KEY => approvals_config.symbolize_keys
                                               })

    @item.config = updated_config

    if @item.save
      render_data({
                    CONFIG_KEY => {
                      APPROVALS_KEY => @item.config.dig(APPROVALS_KEY)
                    }
                  })
    else
      render_custom_errors(@item)
    end
  end

  private

  def validate_request_params
    action_context = action_name.to_sym
    validation_params = params.dup

    validator = PostIncidentReportsConfigValidation.new(validation_params, action_context)

    return true if validator.valid?

    render_custom_errors(validator)
    false
  end

  def admin_module
    true  # Enable ESM authorization like PIR templates
  end

  def resource
    :configs  # Map to component privilege configuration (manage_pir_templates includes configs)
  end

  def load_config_object
    workspace = get_target_workspace

    @item = ::Config.find_by(
      config_type: ::Config::TYPES[:post_incident_reports],
      workspace_id: workspace.display_id
    ) || ::Config.new(
      config_type: ::Config::TYPES[:post_incident_reports],
      workspace_id: workspace.display_id,
      account_id: Account.current.id,
      config: DEFAULT_CONFIG
    )
  end

  def get_target_workspace
    # Parent controller sets @current_workspace for admin modules if workspace_id param is provided
    # If not set, default to workspace 2
    @current_workspace || Account.current.workspaces.visible.find_by(display_id: 2)
  end

  def permitted_params
    params.require(CONFIG_KEY).permit(APPROVALS_KEY => ALLOWED_APPROVAL_KEYS)
  end
end

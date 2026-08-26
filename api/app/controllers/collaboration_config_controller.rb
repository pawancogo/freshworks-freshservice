# frozen_string_literal: true
class CollaborationConfigController < ApiApplicationController
  skip_before_action :load_object, :load_objects, raise: false
  before_action :check_collaboration_config_object_present, only: [:index]

  COLLABORATION_EXPECTED_BODY_PARAMS = [{ ms_teams: [:enabled], zoom: [:enabled], slack: [:enabled] }]
  COLLABORATION_EXPECTED_BODY_PARAMS_WITH_CHANNEL_CREATION = [{ ms_teams: [:enabled, :allow_channel_creation], zoom: [:enabled], slack: [:enabled] }]

  private_constant :COLLABORATION_EXPECTED_BODY_PARAMS, :COLLABORATION_EXPECTED_BODY_PARAMS_WITH_CHANNEL_CREATION

  def index
    render_collaboration_config_json
  end

  def update
    collaboration_config_object.config.deep_merge!(params[cname].deep_symbolize_keys)
    if !collaboration_config_object.changed? || collaboration_config_object.save
      render_collaboration_config_json
    else
      render_custom_errors(collaboration_config_object)
    end
  end

  private

  def render_collaboration_config_json
    view_options = { view: :summary }
    render_view(CollaborationConfigBlueprint, collaboration_config_object, 200, view_options)
  end

  def validate_params
    expected_params = COLLABORATION_EXPECTED_BODY_PARAMS_WITH_CHANNEL_CREATION
    params.permit(*expected_params, *ApiConstants::DEFAULT_INDEX_FIELDS, {"#{nscname}": {}})
    collaboration_config_validator = ApiCollaborationConfigValidation.new(params)
    render_errors(collaboration_config_validator.errors, collaboration_config_validator.error_options) unless collaboration_config_validator.valid?
  end

  def collaboration_config_object
    @item ||= ::Config.collaboration
  end

  # checks and return not found if collaboration config is not present for the current account
  def check_collaboration_config_object_present
    render_request_error( 'Collaboration config not found', 404) if collaboration_config_object.nil?
  end
end
